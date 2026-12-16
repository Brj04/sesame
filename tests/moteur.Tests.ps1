# =============================================================================
#  Tests automatiques du moteur Windows de Sésame (Pester 5).
#  Lancer :  Invoke-Pester ./tests
#  Rien n'est modifié sur le PC : les commandes de disque sont simulées.
# =============================================================================

Describe 'Scripts PowerShell' {
  It '<_> ne contient aucune erreur de syntaxe' -ForEach @('moteur.ps1', 'sesame.ps1', 'Sesame-GUI.ps1') {
    $erreurs = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot "..\windows\$_"), [ref]$null, [ref]$erreurs)
    $erreurs | Should -BeNullOrEmpty
  }
  It '<_> commence par un BOM UTF-8 (accents corrects sous Windows PowerShell 5.1)' -ForEach @('moteur.ps1', 'sesame.ps1', 'Sesame-GUI.ps1') {
    $octets = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "..\windows\$_"))
    $octets[0..2] | Should -Be @(0xEF, 0xBB, 0xBF)
  }
}

Describe 'Moteur' {
  BeforeAll {
    . (Join-Path $PSScriptRoot '..\windows\moteur.ps1')
    $Sync = $null
    # Sur certains Windows (serveurs d'intégration continue), BitLocker n'est pas installé.
    if (-not (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue)) { function global:Get-BitLockerVolume { throw 'BitLocker absent' } }
    function Ecrire([string]$Chemin, [string]$Texte) {
      New-Item -ItemType Directory -Force -Path (Split-Path $Chemin) | Out-Null
      [IO.File]::WriteAllText($Chemin, $Texte)
    }
  }

  Context 'Catalogue' {
    It 'trouve la dernière image Ubuntu et son SHA-256' {
      Mock Get-TexteWeb { "$('a' * 64) *ubuntu-26.04.1-desktop-amd64.iso`n$('b' * 64) *ubuntu-26.04.1-live-server-amd64.iso`n" }
      $r = Resolve-IsoCatalogue $Catalogue[0]
      $r.Fichier | Should -Be 'ubuntu-26.04.1-desktop-amd64.iso'
      $r.Hash | Should -Be ('a' * 64)
      $r.Url | Should -Be 'https://releases.ubuntu.com/26.04/ubuntu-26.04.1-desktop-amd64.iso'
    }
    It 'ignore le lien générique d''Arch Linux' {
      Mock Get-TexteWeb { "$('c' * 64)  archlinux-2026.12.01-x86_64.iso`n$('d' * 64)  archlinux-x86_64.iso`n" }
      (Resolve-IsoCatalogue ($Catalogue | Where-Object Id -eq 'arch')).Fichier | Should -Be 'archlinux-2026.12.01-x86_64.iso'
    }
    It 'lit le format de Fedora (SHA256 (fichier) = empreinte)' {
      Mock Get-TexteWeb { "-----BEGIN PGP SIGNED MESSAGE-----`nHash: SHA256`n`n# Fedora-Workstation-Live-45-1.4.x86_64.iso: 2899102720 bytes`nSHA256 (Fedora-Workstation-Live-45-1.4.x86_64.iso) = $('ab' * 32)`n" }
      $r = Resolve-IsoCatalogue ($Catalogue | Where-Object Id -eq 'fedora')
      $r.Fichier | Should -Be 'Fedora-Workstation-Live-45-1.4.x86_64.iso'
      $r.Hash | Should -Be ('ab' * 32)
    }
    It 'choisit la version la plus récente (22.10 après 22.9)' {
      Mock Get-TexteWeb { "$('b' * 64) *linuxmint-22.10-cinnamon-64bit.iso`n$('a' * 64) *linuxmint-22.9-cinnamon-64bit.iso`n" }
      (Resolve-IsoCatalogue ($Catalogue | Where-Object Id -eq 'mint')).Fichier | Should -Be 'linuxmint-22.10-cinnamon-64bit.iso'
    }
    It 'Parrot : garde l''empreinte SHA-256 parmi MD5 et SHA-512' {
      Mock Get-TexteWeb { "Parrot OS 7.4`nmd5`n$('c' * 32) Parrot-home-7.4_amd64.iso`nsha256`n$('a' * 64) Parrot-home-7.4_amd64.iso`nsha512`n$('b' * 128) Parrot-home-7.4_amd64.iso`n" }
      (Resolve-IsoCatalogue ($Catalogue | Where-Object Id -eq 'parrot')).Hash | Should -Be ('a' * 64)
    }
    It 'Windows 11 et 10 sont des entrées guidées vers microsoft.com' {
      foreach ($id in 'windows11', 'windows10') {
        $e = $Catalogue | Where-Object Id -eq $id
        $e.Guide | Should -BeTrue
        $e.Base | Should -Match '^https://www\.microsoft\.com/'
      }
    }
    It 'catalogue identique sous Windows et sous Linux' {
      $linux = Get-Content (Join-Path $PSScriptRoot '..\sesame.sh') -Raw
      foreach ($e in $Catalogue) { $linux | Should -Match ([regex]::Escape($e.Base)) }
      $Catalogue.Count | Should -Be ([regex]::Matches($linux, '(?m)^  "[^"]+\|https://').Count)
    }
    It 'explique clairement une coupure réseau' {
      Mock Get-TexteWeb { throw 'hors ligne' }
      { Resolve-IsoCatalogue $Catalogue[0] } | Should -Throw '*connexion Internet*'
    }
  }

  Context 'Adaptation des menus de démarrage' {
    It 'Ubuntu : ajoute « nopersistent » une seule fois' {
      $f = Join-Path $TestDrive 'u\boot\grub\grub.cfg'
      Ecrire $f "menuentry 'Try' {`n`tlinux`t/casper/vmlinuz  --- quiet splash`n}`nmenuentry 'Safe' {`n`tlinux /casper/vmlinuz nopersistent nomodeset ---`n}`n"
      Adapter-Configs (Join-Path $TestDrive 'u') 'casper'
      $t = Get-Content $f -Raw
      ([regex]::Matches($t, 'nopersistent')).Count | Should -Be 2
      $t | Should -Match '/casper/vmlinuz nopersistent'
    }
    It 'Fedora : étiquette SESAME et correctif de l''installateur' {
      $f = Join-Path $TestDrive 'f\boot\grub2\grub.cfg'
      Ecrire $f "search --no-floppy --set=root -l 'Fedora-WS-Live-44'`nlinux /images/pxeboot/vmlinuz root=live:CDLABEL=Fedora-WS-Live-44 rd.live.image rd.live.check quiet`n"
      Adapter-Configs (Join-Path $TestDrive 'f') 'fedora'
      $t = Get-Content $f -Raw
      $t | Should -Match 'root=live:LABEL=SESAME'
      $t | Should -Match 'search --no-floppy --label --set=root SESAME'
      $t | Should -Match 'systemd\.run=/usr/bin/umount -l /run/initramfs/live'
      $t | Should -Not -Match 'rd\.live\.check'
    }
    It 'Arch : recherche par étiquette' {
      $f = Join-Path $TestDrive 'a\loader\entries\01.conf'
      Ecrire $f 'options archisobasedir=arch archisosearchuuid=2026-12-01-10-00'
      Adapter-Configs (Join-Path $TestDrive 'a') 'arch'
      Get-Content $f -Raw | Should -Be 'options archisobasedir=arch archisolabel=SESAME'
    }
    It 'Red Hat / Rocky (DVD) : étiquette SESAME' {
      $f = Join-Path $TestDrive 'r\EFI\BOOT\grub.cfg'
      Ecrire $f "search --no-floppy --set=root -l 'Rocky-10-1-x86_64-dvd'`nlinuxefi /images/pxeboot/vmlinuz inst.stage2=hd:LABEL=Rocky-10-1-x86_64-dvd rd.live.check quiet`n"
      Adapter-Configs (Join-Path $TestDrive 'r') 'rhel'
      $t = Get-Content $f -Raw
      $t | Should -Match 'inst\.stage2=hd:LABEL=SESAME quiet'
      $t | Should -Match 'search --no-floppy --label --set=root SESAME'
    }
    It 'Windows : ne touche à rien' {
      $f = Join-Path $TestDrive 'w\boot\grub\grub.cfg'
      Ecrire $f 'linux /casper/vmlinuz quiet'
      Adapter-Configs (Join-Path $TestDrive 'w') 'windows'
      Get-Content $f -Raw | Should -Be 'linux /casper/vmlinuz quiet'
    }
  }

  Context 'Chargeur sur la partition EFI' {
    It 'cherche la partition SESAME dans boot/grub (Ubuntu, Debian)' {
      (Get-GrubEsp 'casper') -join "`n" | Should -Be "search --no-floppy --label --set=root SESAME`nset prefix=(`$root)/boot/grub`nconfigfile `$prefix/grub.cfg"
    }
    It 'utilise EFI/BOOT pour Red Hat (DVD)' {
      (Get-GrubEsp 'rhel')[1] | Should -Be 'set prefix=($root)/EFI/BOOT'
    }
    It 'utilise boot/grub2 pour Fedora' {
      (Get-GrubEsp 'fedora')[1] | Should -Be 'set prefix=($root)/boot/grub2'
    }
  }

  Context 'Choix de l''emplacement' {
    BeforeAll {
      $script:Analyse = [pscustomobject]@{ Taille = 6GB }
      function Partition($Lettre, $Numero, $Taille) { [pscustomobject]@{ DriveLetter = [char]$Lettre; PartitionNumber = $Numero; Size = $Taille } }
    }
    BeforeEach {
      Mock Get-BitLockerVolume { throw 'absent' }
      Mock Get-Disk { [pscustomobject]@{ Number = 0; PartitionStyle = 'GPT'; IsReadOnly = $false; IsOffline = $false; BusType = 'NVMe'
                                         FriendlyName = 'SSD test'; Size = 500GB; LargestFreeExtent = 0 } }
      Mock Get-Partition { @((Partition 'C' 3 200GB), (Partition 'D' 4 290GB)) } -ParameterFilter { $DiskNumber -contains 0 }
      Mock Get-Volume { if ($Partition.DriveLetter -eq 'C') { [pscustomobject]@{ FileSystem = 'NTFS'; SizeRemaining = 40GB; FileSystemLabel = '' } }
                        else { [pscustomobject]@{ FileSystem = 'NTFS'; SizeRemaining = 200GB; FileSystemLabel = 'Données' } } } -RemoveParameterType Partition
      Mock Get-PartitionSupportedSize { if ($PartitionNumber -eq 3) { [pscustomobject]@{ SizeMin = 160GB } } else { [pscustomobject]@{ SizeMin = 90GB } } }
    }
    It 'recommande la partition de données plutôt que C:' {
      $e = @(Get-Emplacements $script:Analyse)
      ($e | Where-Object Recommande).Id | Should -Be 'reduire:D'
      ($e | Where-Object Id -eq 'reduire:C').Possible | Should -BeTrue
    }
    It 'recommande l''espace libre quand il y en a assez' {
      Mock Get-Disk { [pscustomobject]@{ Number = 0; PartitionStyle = 'GPT'; IsReadOnly = $false; IsOffline = $false; BusType = 'NVMe'
                                         FriendlyName = 'SSD test'; Size = 500GB; LargestFreeExtent = 10GB } }
      (@(Get-Emplacements $script:Analyse) | Where-Object Recommande).Id | Should -Be 'libre:0'
    }
    It 'ignore les disques USB' {
      Mock Get-Disk { [pscustomobject]@{ Number = 0; PartitionStyle = 'GPT'; IsReadOnly = $false; IsOffline = $false; BusType = 'USB'
                                         FriendlyName = 'Clé'; Size = 64GB; LargestFreeExtent = 30GB } }
      @(Get-Emplacements $script:Analyse).Count | Should -Be 0
    }
    It 'marque impossible une partition trop pleine et explique pourquoi' {
      Mock Get-PartitionSupportedSize { [pscustomobject]@{ SizeMin = 199GB } } -ParameterFilter { $PartitionNumber -eq 3 }
      $c = @(Get-Emplacements $script:Analyse) | Where-Object Id -eq 'reduire:C'
      $c.Possible | Should -BeFalse
      $c.Raison | Should -Match 'ne peut libérer que'
    }
    It 'Get-Plan donne une explication quand rien ne convient' {
      Mock Get-Partition { @() } -ParameterFilter { $DiskNumber -contains 0 }
      $p = Get-Plan $script:Analyse
      $p.Emplacement | Should -BeNullOrEmpty
      $p.Probleme | Should -Match 'powercfg /h off'
    }
    It 'Get-Plan respecte le choix de l''utilisateur' {
      (Get-Plan $script:Analyse 'reduire:C').Lettre | Should -Be 'C'
    }
  }

  Context 'Divers' {
    It 'calcule la place nécessaire (image + 400 Mo)' { Get-Besoin ([pscustomobject]@{ Taille = 1GB }) | Should -Be (1GB + 400MB) }
    It 'donne des conseils adaptés à Windows' { (Get-Conseils 'windows') -join ' ' | Should -Match 'Personnalisé' }
  }
}
