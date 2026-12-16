# =============================================================================
#  Sésame — moteur Windows (aucune interface ici)
#  Utilisé par sesame.ps1 (terminal) et Sesame-GUI.ps1 (fenêtre).
#
#  Plusieurs idées viennent de hop (licence MIT, © 2026 Arjun Ingole) :
#  https://github.com/Arjun-Ingole/hop — chargeur copié sur la partition EFI,
#  « nopersistent » pour casper, correctif Fedora, démarrage rapide désactivé.
#
#  Progression : si une table $Sync existe (fenêtre), elle est mise à jour ;
#  sinon les messages s'affichent dans le terminal.
# =============================================================================

$Version     = '0.6.0'
$Etiquette   = 'SESAME'
$DossierEtat = Join-Path $env:ProgramData 'Sesame'
$FichierEtat = Join-Path $DossierEtat 'etat.json'
$DossierEsp  = 'EFI\sesame'
$TypeEsp     = '{c12a7328-f81f-11d2-ba4b-00a0c93ec93b}'
$ClePuissance = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'
$LettreC     = $env:SystemDrive.TrimEnd(':')

$Catalogue = @(   # même ordre que dans sesame.sh
  [pscustomobject]@{ Id = 'ubuntu'; Nom = 'Ubuntu 26.04 LTS'; Description = 'Le plus populaire, idéal pour débuter'
    Base = 'https://releases.ubuntu.com/26.04/'; Sommes = 'SHA256SUMS'; Motif = '^ubuntu-[0-9.]+-desktop-amd64\.iso$'; SecureBoot = $true }
  [pscustomobject]@{ Id = 'mint'; Nom = 'Linux Mint (Cinnamon)'; Description = 'Ressemble à Windows : parfait pour changer en douceur'
    Base = 'https://mirrors.kernel.org/linuxmint/stable/22.3/'; Sommes = 'sha256sum.txt'; Motif = '^linuxmint-[0-9.]+-cinnamon-64bit\.iso$'; SecureBoot = $true }
  [pscustomobject]@{ Id = 'kubuntu'; Nom = 'Kubuntu 26.04 LTS (KDE Plasma)'; Description = 'Ubuntu avec le bureau KDE Plasma, très personnalisable'
    Base = 'https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/'; Sommes = 'SHA256SUMS'; Motif = '^kubuntu-[0-9.]+-desktop-amd64\.iso$'; SecureBoot = $true }
  [pscustomobject]@{ Id = 'xubuntu'; Nom = 'Xubuntu 26.04 LTS (léger)'; Description = 'Léger, pour les PC anciens ou modestes'
    Base = 'https://cdimage.ubuntu.com/xubuntu/releases/26.04/release/'; Sommes = 'SHA256SUMS'; Motif = '^xubuntu-[0-9.]+-desktop-amd64\.iso$'; SecureBoot = $true }
  [pscustomobject]@{ Id = 'fedora'; Nom = 'Fedora Workstation 45'; Description = 'Logiciels très récents, apprécié des développeurs'
    Base = 'https://download.fedoraproject.org/pub/fedora/linux/releases/45/Workstation/x86_64/iso/'; Sommes = 'Fedora-Workstation-45-1.4-x86_64-CHECKSUM'
    Motif = '^Fedora-Workstation-Live-[0-9]+-[0-9.]+\.x86_64\.iso$'; SecureBoot = $true }
  [pscustomobject]@{ Id = 'debian'; Nom = 'Debian Live (GNOME)'; Description = 'Très stable, la base de nombreuses distributions'
    Base = 'https://cdimage.debian.org/debian-cd/current-live/amd64/iso-hybrid/'; Sommes = 'SHA256SUMS'; Motif = '^debian-live-[0-9.]+-amd64-gnome\.iso$'; SecureBoot = $true }
  [pscustomobject]@{ Id = 'debian-kde'; Nom = 'Debian Live (KDE Plasma)'; Description = 'Debian avec le bureau KDE Plasma'
    Base = 'https://cdimage.debian.org/debian-cd/current-live/amd64/iso-hybrid/'; Sommes = 'SHA256SUMS'; Motif = '^debian-live-[0-9.]+-amd64-kde\.iso$'; SecureBoot = $true }
  [pscustomobject]@{ Id = 'rocky'; Nom = 'Rocky Linux 10 (compatible Red Hat)'; Description = 'Gratuit et compatible Red Hat (bureau GNOME)  ·  PC de 2013 ou plus récent'
    Base = 'https://download.rockylinux.org/pub/rocky/10/live/x86_64/'; Sommes = 'CHECKSUM'; Motif = '^Rocky-10\.[0-9]+-Workstation-x86_64-[0-9.]+\.iso$'; SecureBoot = $true }
  [pscustomobject]@{ Id = 'alma'; Nom = 'AlmaLinux 10 (compatible Red Hat)'; Description = 'Gratuit et compatible Red Hat (bureau GNOME)  ·  PC de 2013 ou plus récent'
    Base = 'https://repo.almalinux.org/almalinux/10/live/x86_64/'; Sommes = 'CHECKSUM'; Motif = '^AlmaLinux-10\.[0-9]+-x86_64-Live-GNOME\.iso$'; SecureBoot = $true }
  [pscustomobject]@{ Id = 'kali'; Nom = 'Kali Linux (Live)'; Description = 'Pour la cybersécurité et les tests d''intrusion'
    Base = 'https://cdimage.kali.org/current/'; Sommes = 'SHA256SUMS'; Motif = '^kali-linux-[0-9a-z.]+-live-amd64\.iso$'; SecureBoot = $false }
  [pscustomobject]@{ Id = 'parrot'; Nom = 'Parrot OS (Home)'; Description = 'Cybersécurité et vie privée'
    Base = 'https://deb.parrot.sh/parrot/iso/7.4/'; Sommes = 'signed-hashes.txt'; Motif = '^Parrot-home-[0-9.]+_amd64\.iso$'; SecureBoot = $false }
  [pscustomobject]@{ Id = 'arch'; Nom = 'Arch Linux'; Description = 'Pour utilisateurs avancés (installation manuelle)'
    Base = 'https://geo.mirror.pkgbuild.com/iso/latest/'; Sommes = 'sha256sums.txt'; Motif = '^archlinux-[0-9.]+-x86_64\.iso$'; SecureBoot = $false }
  # Microsoft crée des liens temporaires : Sésame ouvre la page officielle, puis on choisit le fichier téléchargé.
  [pscustomobject]@{ Id = 'windows11'; Nom = 'Windows 11'; Description = 'Ouvre la page officielle de Microsoft, puis vous choisissez le fichier'
    Base = 'https://www.microsoft.com/fr-fr/software-download/windows11'; Sommes = 'guide'; Motif = ''; SecureBoot = $true; Guide = $true }
  [pscustomobject]@{ Id = 'windows10'; Nom = 'Windows 10'; Description = 'Plus de mises à jour de sécurité  ·  ouvre la page officielle de Microsoft'
    Base = 'https://www.microsoft.com/fr-fr/software-download/windows10'; Sommes = 'guide'; Motif = ''; SecureBoot = $true; Guide = $true }
)

# Fedora : son installateur protège le disque où se trouve /run/initramfs/live et refuse d'y installer.
# systemd démonte ce point au démarrage, uniquement par arguments du noyau (repris de hop).
$LiberationFedora = '"systemd.run=/usr/bin/umount -l /run/initramfs/live" systemd.run_success_action=none systemd.run_failure_action=none systemd.unit=graphical.target systemd.wants=kernel-command-line.service'

# ------------------------------------------------------------ utilitaires --
function Journal([string]$m) {
  try {
    New-Item -ItemType Directory -Force -Path $DossierEtat | Out-Null
    Add-Content -Path (Join-Path $DossierEtat 'journal.txt') -Value "$(Get-Date -Format s) $m" -Encoding UTF8
  } catch { }
}
function Etape([string]$Message, [int]$Pourcent = -1) {
  Journal $Message
  if ($Sync) { $Sync.Message = $Message; $Sync.Detail = ''; if ($Pourcent -ge 0) { $Sync.Pourcent = $Pourcent } }
  else { Write-Host "==> $Message" -ForegroundColor Green }
}
function Progression([int]$Pourcent, [string]$Detail = '') {
  $p = [math]::Max(0, [math]::Min(100, $Pourcent))
  if ($Sync) { $Sync.Pourcent = $p; $Sync.Detail = $Detail }
  else { Write-Progress -Activity 'Sésame' -Status $Detail -PercentComplete $p }
}
function Go([int64]$Octets) { [math]::Round($Octets / 1GB, 1) }
function Est-Lettre($l) { ([string]$l) -match '^[A-Za-z]$' }

# Lance un programme ; sous 'Stop', PowerShell 5.1 transformerait sa sortie d'erreur en exception.
function Executer([string]$Exe, [string[]]$Arguments, [int[]]$CodesOk = @(0)) {
  $avant = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  try { $sortie = & $Exe @Arguments 2>&1 | Out-String } finally { $ErrorActionPreference = $avant }
  if ($CodesOk -notcontains $LASTEXITCODE) { throw "$Exe a échoué (code $LASTEXITCODE) : $($sortie.Trim())" }
  $sortie
}

function Lire-Etat { if (Test-Path $FichierEtat) { Get-Content $FichierEtat -Raw | ConvertFrom-Json } else { $null } }
function Sauver-Etat($Etat) {
  New-Item -ItemType Directory -Force -Path $DossierEtat | Out-Null
  $Etat | ConvertTo-Json | Set-Content -Path $FichierEtat -Encoding UTF8
}

# -------------------------------------------------------- vérifications PC --
function Get-Blocages {
  $b = @()
  $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  if (-not $admin) { $b += 'Sésame doit être lancé en administrateur.' }
  if ($env:firmware_type -and $env:firmware_type -ne 'UEFI') { $b += 'Ce PC démarre en mode BIOS (ancien). Sésame a besoin d''un démarrage UEFI.' }
  try {
    $disque = Get-Disk -Number (Get-Partition -DriveLetter $LettreC).DiskNumber
    if ($disque.PartitionStyle -ne 'GPT') { $b += 'Le disque de Windows n''est pas au format GPT : non pris en charge.' }
  } catch { $b += "Impossible de lire le disque de Windows : $($_.Exception.Message)" }
  $b
}

# --------------------------------------------------------- téléchargement --
function Get-TexteWeb([string]$Url) {
  $c = (Invoke-WebRequest -UseBasicParsing -Uri $Url -TimeoutSec 30).Content
  if ($c -is [byte[]]) { $c = [Text.Encoding]::ASCII.GetString($c) }
  $c
}

function Resolve-IsoCatalogue($Entree) {
  try { $liste = Get-TexteWeb ($Entree.Base + $Entree.Sommes) }
  catch { throw "Impossible de joindre $(([uri]$Entree.Base).Host). Vérifiez votre connexion Internet." }
  # Deux formats : « empreinte  fichier » (GNU) et « SHA256 (fichier) = empreinte » (BSD, Fedora).
  # Plusieurs versions possibles : on garde la plus récente.
  $trouves = @()
  foreach ($ligne in ($liste -split "`n")) {
    $l = $ligne.Trim()
    if ($l -match '^SHA256 \((.+)\) = ([0-9a-fA-F]{64})$') { $f = $Matches[1]; $h = $Matches[2] }
    else {
      $p = $l -split '\s+', 2
      if ($p.Count -lt 2) { continue }
      $f = $p[1].TrimStart('*'); $h = $p[0]
    }
    # Seules les empreintes SHA-256 (64 caractères) comptent : certains fichiers mêlent MD5 et SHA-512 (Parrot).
    if ($h -notmatch '^[0-9a-fA-F]{64}$') { continue }
    if ($f -match $Entree.Motif) { $trouves += [pscustomobject]@{ Url = $Entree.Base + $f; Fichier = $f; Hash = $h.ToLower() } }
  }
  # Tri « naturel » : 26.04.1 passe après 26.04, et 22.10 après 22.9.
  $trouve = $trouves | Sort-Object { [regex]::Replace($_.Fichier, '\d+', { $args[0].Value.PadLeft(8, '0') }) } | Select-Object -Last 1
  if (-not $trouve) { throw "Image de $($Entree.Nom) introuvable sur $(([uri]$Entree.Base).Host)." }
  $trouve
}

function Test-Hash([string]$Chemin, [string]$Hash) {
  Etape 'Vérification de l''intégrité (SHA-256)...'
  (Get-FileHash -LiteralPath $Chemin -Algorithm SHA256).Hash.ToLower() -eq $Hash
}

# Téléchargement qui reprend où il s'est arrêté, avec progression.
function Save-Fichier([string]$Url, [string]$Chemin) {
  $deja = 0
  if (Test-Path -LiteralPath $Chemin) { $deja = (Get-Item -LiteralPath $Chemin).Length }
  $req = [Net.HttpWebRequest]::Create($Url)
  $req.UserAgent = "Sesame/$Version"; $req.Timeout = 30000; $req.ReadWriteTimeout = 60000
  if ($deja -gt 0) { $req.AddRange([int64]$deja) }
  try { $rep = $req.GetResponse() }
  catch [Net.WebException] {
    $r = $_.Exception.Response
    if ($r -and [int]$r.StatusCode -eq 416) { return }   # déjà entièrement téléchargé
    throw "Téléchargement impossible : $($_.Exception.Message)"
  }
  if ($deja -gt 0 -and [int]$rep.StatusCode -ne 206) { $deja = 0 }   # le serveur ne sait pas reprendre
  $total = $deja + $rep.ContentLength
  $mode = if ($deja -gt 0) { [IO.FileMode]::Append } else { [IO.FileMode]::Create }
  $flux = $rep.GetResponseStream()
  $fichier = [IO.File]::Open($Chemin, $mode, [IO.FileAccess]::Write)
  try {
    $tampon = New-Object byte[] 1048576
    $recu = [int64]$deja; $dernier = [DateTime]::MinValue
    while (($n = $flux.Read($tampon, 0, $tampon.Length)) -gt 0) {
      $fichier.Write($tampon, 0, $n); $recu += $n
      if (([DateTime]::Now - $dernier).TotalMilliseconds -ge 500) {
        $dernier = [DateTime]::Now
        $pct = if ($total -gt 0) { [int](100 * $recu / $total) } else { 0 }
        Progression $pct ('{0:N0} Mo sur {1:N0} Mo' -f ($recu / 1MB), ($total / 1MB))
      }
    }
  } finally { $fichier.Close(); $flux.Close(); $rep.Close() }
}

function Get-IsoCatalogue($Entree) {
  Etape "Recherche de la dernière version de $($Entree.Nom)..." 0
  $info = Resolve-IsoCatalogue $Entree
  New-Item -ItemType Directory -Force -Path $DossierEtat | Out-Null
  $chemin = Join-Path $DossierEtat $info.Fichier
  if ((Test-Path -LiteralPath $chemin) -and (Test-Hash $chemin $info.Hash)) {
    Etape 'Image déjà téléchargée et vérifiée.' 100
  } else {
    Etape "Téléchargement de $($info.Fichier)..." 0
    Save-Fichier $info.Url $chemin
    if (-not (Test-Hash $chemin $info.Hash)) {
      Remove-Item -LiteralPath $chemin -Force
      throw 'Le fichier téléchargé est corrompu. Relancez Sésame pour le télécharger à nouveau.'
    }
  }
  [pscustomobject]@{ Chemin = $chemin; Nom = $Entree.Nom }
}

# ---------------------------------------------------------------- analyse --
function Open-Iso([string]$Chemin) {
  $img = Get-DiskImage -ImagePath $Chemin
  if (-not $img.Attached) { $img = Mount-DiskImage -ImagePath $Chemin -PassThru }
  for ($i = 0; $i -lt 20; $i++) {
    $l = ($img | Get-Volume -ErrorAction SilentlyContinue).DriveLetter
    if (Est-Lettre $l) { return "$($l):\" }
    Start-Sleep -Milliseconds 500
  }
  throw 'Impossible d''ouvrir l''image ISO.'
}
function Close-Iso([string]$Chemin) { Dismount-DiskImage -ImagePath $Chemin -ErrorAction SilentlyContinue | Out-Null }

function Get-AnalyseIso([string]$Chemin, [string]$Nom) {
  Etape 'Analyse de l''image...'
  $r = Open-Iso $Chemin
  try {
    $famille = if (Test-Path (Join-Path $r 'sources\install.*')) { 'windows' }
      elseif (Test-Path (Join-Path $r 'casper')) { 'casper' }
      elseif (Test-Path (Join-Path $r 'live')) { 'live' }
      elseif (Test-Path (Join-Path $r 'arch')) { 'arch' }
      elseif ((Test-Path (Join-Path $r 'images\pxeboot')) -and (Test-Path (Join-Path $r 'LiveOS\squashfs.img'))) { 'fedora' }   # Fedora, Rocky, AlmaLinux (live)
      elseif (Test-Path (Join-Path $r 'images\pxeboot')) { 'rhel' }   # Red Hat, Rocky, AlmaLinux (DVD, installateur Anaconda)
      else { 'inconnue' }
    $wim = Get-Item (Join-Path $r 'sources\install.wim') -ErrorAction SilentlyContinue
    $gros = @(Get-ChildItem $r -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 4GB -and $_.Name -ne 'install.wim' })
    $info = ''
    $fi = Join-Path $r '.disk\info'
    if (Test-Path $fi) { $info = (Get-Content $fi -Raw -ErrorAction SilentlyContinue) }

    $probleme = $null; $avert = $null
    if (-not (Test-Path (Join-Path $r 'efi\boot\bootx64.efi'))) { $probleme = 'Cette image ne peut pas démarrer sur un PC UEFI 64 bits.' }
    elseif ($gros) { $probleme = "Le fichier $($gros[0].Name) dépasse 4 Go (limite du format FAT32) : cette image n'est pas prise en charge." }
    if ($info -match 'Mint|Zorin') {
      $avert = 'L''installateur de ce système refuse parfois de créer des partitions sur le disque d''où il démarre. Choisissez « Autre chose » et utilisez l''espace libre.'
    }
    [pscustomobject]@{
      Chemin      = $Chemin
      Nom         = $Nom
      Taille      = (Get-Item -LiteralPath $Chemin).Length
      Famille     = $famille
      DecouperWim = [bool]($wim -and $wim.Length -ge 4GB)
      # Chargeur signé (shim + GRUB) : on le copie sur la partition EFI de Windows, que tout firmware démarre.
      ViaEsp      = ((Test-Path (Join-Path $r 'efi\boot\grubx64.efi')) -and ($famille -in @('casper', 'live', 'fedora', 'rhel')))
      Probleme    = $probleme
      Avertissement = $avert
    }
  } finally { Close-Iso $Chemin }
}

# ------------------------------------------------- emplacements possibles --
# Où créer la partition SESAME : dans un espace libre, ou en réduisant une partition NTFS.
# Chaque emplacement porte une note (score), une explication et, s'il est impossible, la raison.
$MargePartition = 64MB    # marge pour l'alignement des partitions

function Get-Besoin($Analyse) { [int64]([math]::Ceiling(($Analyse.Taille + 400MB) / 1MB)) * 1MB }

function Get-Emplacements($Analyse) {
  $besoin = Get-Besoin $Analyse
  $total = $besoin + $MargePartition
  $liste = @()
  # Disques internes uniquement : une clé ou un disque USB peut être débranché pendant l'installation.
  $disques = @(Get-Disk | Where-Object { $_.PartitionStyle -eq 'GPT' -and -not $_.IsReadOnly -and -not $_.IsOffline -and
                                         $_.BusType -notin @('USB', 'SD', 'MMC', 'File Backed Virtual') })
  foreach ($d in $disques) {
    $nomDisque = "disque $($d.Number) : $($d.FriendlyName), $(Go $d.Size) Go"
    $libre = [int64]$d.LargestFreeExtent
    if ($libre -ge 1GB) {
      $ok = $libre -ge $total
      $liste += [pscustomobject]@{
        Id = "libre:$($d.Number)"; Type = 'libre'; DisqueNumero = $d.Number; Lettre = $null; Systeme = $false
        Titre = "Espace libre du disque $($d.Number)"
        Detail = "$(Go $libre) Go non utilisés  ·  $nomDisque"
        Disponible = $libre; Cible = $null; Besoin = $besoin; Possible = $ok
        Raison = if ($ok) { 'Aucune partition existante n''est modifiée : c''est le plus sûr.' } else { "Trop petit : il faut $(Go $total) Go." }
        Score = if ($ok) { 300 } else { 0 }; Recommande = $false
      }
    }
    foreach ($p in @(Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Where-Object { Est-Lettre $_.DriveLetter })) {
      $v = Get-Volume -Partition $p -ErrorAction SilentlyContinue
      if (-not $v -or $v.FileSystem -ne 'NTFS') { continue }
      $l = [string]$p.DriveLetter
      $systeme = ($l -eq $LettreC)
      try { $t = Get-PartitionSupportedSize -DiskNumber $d.Number -PartitionNumber $p.PartitionNumber } catch { continue }
      $reductible = [int64]($p.Size - $t.SizeMin)
      $ok = $reductible -ge $total
      # Confort : après réduction, il doit rester au moins 10 Go (ou 10 %) de libre sur la partition.
      $libreApres = [int64]$v.SizeRemaining - $total
      $confort = $libreApres -ge [math]::Max([double]10GB, [double]$p.Size * 0.10)
      $etiquette = if ($v.FileSystemLabel) { " ($($v.FileSystemLabel))" } elseif ($systeme) { ' (Windows)' } else { '' }
      $raison = if (-not $ok) { "Windows ne peut libérer que $(Go $reductible) Go ici, il en faut $(Go $total)." }
                elseif (-not $confort) { "Possible, mais il ne resterait que $(Go $libreApres) Go de libre sur $($l):." }
                elseif ($systeme) { 'Réduit la partition de Windows. Sans danger, mais elle aura un peu moins de place.' }
                else { 'Partition de données avec beaucoup de place : la partition de Windows n''est pas touchée.' }
      $liste += [pscustomobject]@{
        Id = "reduire:$l"; Type = 'reduire'; DisqueNumero = $d.Number; Lettre = $l; Systeme = $systeme
        Titre = "Réduire $($l):$etiquette"
        Detail = "$(Go $v.SizeRemaining) Go libres sur $(Go $p.Size) Go  ·  $nomDisque"
        Disponible = $reductible; Cible = [int64]($p.Size - $total); Besoin = $besoin; Possible = $ok
        Raison = $raison; Score = if (-not $ok) { 0 } elseif (-not $confort) { 50 } elseif ($systeme) { 150 } else { 200 }
        Recommande = $false
      }
    }
  }
  $liste = @($liste | Sort-Object @{ Expression = 'Score'; Descending = $true }, @{ Expression = 'Disponible'; Descending = $true })
  $meilleur = $liste | Where-Object { $_.Possible } | Select-Object -First 1
  if ($meilleur) { $meilleur.Recommande = $true }
  $liste
}

# ------------------------------------------------------------------- plan --
# Sans $IdEmplacement : l'emplacement recommandé.
function Get-Plan($Analyse, [string]$IdEmplacement) {
  $besoin = Get-Besoin $Analyse
  $emps = @(Get-Emplacements $Analyse)
  $e = if ($IdEmplacement) { $emps | Where-Object { $_.Id -eq $IdEmplacement } | Select-Object -First 1 }
       else { $emps | Where-Object { $_.Recommande } | Select-Object -First 1 }
  $probleme = $null
  if (-not $e) {
    $probleme = if ($IdEmplacement) { 'L''emplacement choisi n''est plus disponible. Relancez Sésame.' }
      else { "Aucun emplacement n'a assez de place : il faut $(Go ($besoin + $MargePartition)) Go. " +
             'Libérez de la place (fichiers, corbeille), ou désactivez l''hibernation avec « powercfg /h off », puis réessayez.' }
  } elseif (-not $e.Possible) { $probleme = $e.Raison }
  $bl = $false
  try { $bl = ((Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop).ProtectionStatus -eq 'On') } catch { }
  [pscustomobject]@{
    Besoin = $besoin; Emplacement = $e; Emplacements = $emps
    Reduire = [bool]($e -and $e.Type -eq 'reduire'); Lettre = $(if ($e) { $e.Lettre }); Cible = $(if ($e) { $e.Cible })
    DisqueNumero = $(if ($e) { $e.DisqueNumero }); BitLocker = $bl; Probleme = $probleme
  }
}

# ------------------------------------------------------- partition EFI ----
function Monter-Esp {
  $script:EspParNous = $false
  $esp = Get-Partition | Where-Object { $_.GptType -eq $TypeEsp -and $_.IsSystem } | Select-Object -First 1
  if (-not $esp) { return $null }
  if (Est-Lettre $esp.DriveLetter) { return [string]$esp.DriveLetter }
  $prises = @([IO.DriveInfo]::GetDrives() | ForEach-Object { $_.Name[0] })
  $l = [char[]](90..68) | Where-Object { $_ -notin $prises -and -not (Test-Path "$($_):\") } | Select-Object -First 1
  if (-not $l) { return $null }
  & mountvol.exe "$($l):" /s 2>$null | Out-Null
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path "$($l):\EFI")) { & mountvol.exe "$($l):" /d 2>$null | Out-Null; return $null }
  $script:EspParNous = $true
  [string]$l
}
function Demonter-Esp([string]$l) { if ($script:EspParNous -and $l) { & mountvol.exe "$($l):" /d 2>$null | Out-Null } }

function Get-GrubEsp([string]$Famille) {
  $dossier = switch ($Famille) { 'fedora' { 'boot/grub2' } 'rhel' { 'EFI/BOOT' } default { 'boot/grub' } }
  @("search --no-floppy --label --set=root $Etiquette", "set prefix=(`$root)/$dossier", 'configfile $prefix/grub.cfg')
}

# ---------------------------------------------------------- installation --
function Copier-Iso($Analyse, [string]$Dst) {
  $src = Open-Iso $Analyse.Chemin
  try {
    $fichiers = @(Get-ChildItem $src -Recurse -File -Force)
    $total = [int64][math]::Max([double]1, [double](($fichiers | Measure-Object Length -Sum).Sum))   # [double] : évite l'erreur Int32 (ISO > 2 Go)
    $fait = [int64]0
    Etape 'Copie des fichiers d''installation...' 20
    foreach ($f in $fichiers) {
      $rel = $f.FullName.Substring($src.Length)
      $fait += $f.Length
      if ($Analyse.DecouperWim -and $rel -ieq 'sources\install.wim') { continue }
      $cible = Join-Path $Dst $rel
      $dossier = Split-Path $cible -Parent
      if (-not (Test-Path -LiteralPath $dossier)) { New-Item -ItemType Directory -Force -Path $dossier | Out-Null }
      Copy-Item -LiteralPath $f.FullName -Destination $cible -Force
      Progression (20 + [int](60 * $fait / $total)) ('{0} %' -f [int](100 * $fait / $total))
    }
    if ($Analyse.DecouperWim) {
      Etape 'Découpage de install.wim en morceaux de moins de 4 Go (plusieurs minutes)...' 80
      Executer dism.exe @('/Split-Image', "/ImageFile:$(Join-Path $src 'sources\install.wim')", "/SWMFile:$(Join-Path $Dst 'sources\install.swm')", '/FileSize:3800') | Out-Null
    }
  } finally { Close-Iso $Analyse.Chemin }
  Executer attrib.exe @('-r', "$($Dst)*", '/s', '/d') | Out-Null
}

# Les systèmes qui cherchent leur support par étiquette (Fedora, Arch) sont redirigés vers SESAME ;
# casper reçoit « nopersistent », sinon il s'empare de l'espace libre en fin de disque (voir hop).
function Adapter-Configs([string]$Dst, [string]$Famille) {
  $regles = switch ($Famille) {
    'casper' { [ordered]@{ '(?m)^(\s*linux(?:efi)?\s+/casper\S*)(?=\s|$)(?![^\n]*\snopersistent(?:\s|$))' = '$1 nopersistent' } }
    'fedora' { [ordered]@{ 'root=live:CDLABEL=\S+' = "root=live:LABEL=$Etiquette $LiberationFedora"; '\s+rd\.live\.check' = ''
                           '(?m)^[ \t]*search\s.*$' = "search --no-floppy --label --set=root $Etiquette" } }
    'arch'   { [ordered]@{ 'archisosearchuuid=\S+' = "archisolabel=$Etiquette" } }
    'rhel'   { [ordered]@{ 'inst\.(stage2|repo)=hd:LABEL=\S+' = "inst.`$1=hd:LABEL=$Etiquette"; '\s+rd\.live\.check' = ''
                           '(?m)^[ \t]*search\s.*$' = "search --no-floppy --label --set=root $Etiquette" } }
    default  { $null }
  }
  if (-not $regles) { return }
  $latin1 = [Text.Encoding]::GetEncoding(28591)   # garde les octets tels quels
  Get-ChildItem $Dst -Recurse -File -Include *.cfg, *.conf -ErrorAction SilentlyContinue | Where-Object { $_.Length -lt 1MB } | ForEach-Object {
    $texte = $latin1.GetString([IO.File]::ReadAllBytes($_.FullName)); $nouveau = $texte
    foreach ($motif in $regles.Keys) { $nouveau = $nouveau -replace $motif, $regles[$motif] }
    if ($nouveau -ne $texte) { [IO.File]::WriteAllBytes($_.FullName, $latin1.GetBytes($nouveau)); Journal "Adapté : $($_.FullName)" }
  }
}

function Ajouter-EntreeDemarrage($Analyse, $Part, [string]$Nom, $Etat) {
  $chemin = '\EFI\BOOT\BOOTX64.EFI'; $lettre = [string]$Part.DriveLetter; $lesp = $null
  try {
    if ($Analyse.ViaEsp) { $lesp = Monter-Esp }
    if ($lesp) {
      $sources = @(Get-ChildItem (Join-Path "$($lettre):\" 'EFI\BOOT') -File | Where-Object { $_.Extension -eq '.efi' -and $_.Name -notmatch 'ia32' })
      $taille = ($sources | Measure-Object Length -Sum).Sum
      if (([IO.DriveInfo]"$($lesp):\").AvailableFreeSpace -gt $taille + 2MB) {   # DriveInfo : Get-Volume ne voit pas la lettre montée par mountvol
        $dossier = Join-Path "$($lesp):\" $DossierEsp
        New-Item -ItemType Directory -Force -Path $dossier | Out-Null
        $sources | Copy-Item -Destination $dossier -Force
        Set-Content -Path (Join-Path $dossier 'grub.cfg') -Encoding ASCII -Value (Get-GrubEsp $Analyse.Famille)
        $Etat.Esp = $true; Sauver-Etat $Etat
        $chemin = "\$DossierEsp\BOOTX64.EFI"; $lettre = $lesp
        Journal 'Chargeur copié sur la partition EFI.'
      } else { Journal 'Partition EFI trop pleine : démarrage direct depuis SESAME.' }
    }
    $sortie = Executer bcdedit.exe @('/copy', '{bootmgr}', '/d', "Sesame - $Nom")
    $id = [regex]::Match($sortie, '\{[0-9a-fA-F-]{36}\}').Value
    if (-not $id) { throw "Impossible de créer l'entrée de démarrage : $sortie" }
    $Etat.Bcd = $id; Sauver-Etat $Etat
    Executer bcdedit.exe @('/set', $id, 'device', "partition=$($lettre):") | Out-Null
    Executer bcdedit.exe @('/set', $id, 'path', $chemin) | Out-Null
    Executer bcdedit.exe @('/set', '{fwbootmgr}', 'displayorder', $id, '/addlast') | Out-Null
  } finally { Demonter-Esp $lesp }
  $id
}

# Fait tout sauf le redémarrage. En cas d'échec, tout est remis comme avant.
function Invoke-Installation($Analyse, [string]$IdEmplacement) {
  if (Test-Path $FichierEtat) { throw 'Une installation Sésame est déjà préparée sur ce PC. Nettoyez-la d''abord.' }
  if ($Analyse.Probleme) { throw $Analyse.Probleme }
  $plan = Get-Plan $Analyse $IdEmplacement
  if ($plan.Probleme) { throw $plan.Probleme }
  Journal "Emplacement : $($plan.Emplacement.Titre) ($($plan.Emplacement.Id))"

  $etat = [pscustomobject]@{ Nom = $Analyse.Nom; Iso = $Analyse.Chemin; Famille = $Analyse.Famille; PartitionGuid = $null
                             Bcd = $null; Esp = $false; DemarrageRapide = $null; LettreReduite = $plan.Lettre; Version = $Version }
  Sauver-Etat $etat
  try {
    if ($plan.BitLocker) { Etape 'Suspension de BitLocker pour 2 redémarrages...' 3; Suspend-BitLocker -MountPoint $env:SystemDrive -RebootCount 2 | Out-Null }
    # Le démarrage rapide laisse le disque « verrouillé » : l'installateur ne pourrait pas le modifier.
    if ((Get-ItemProperty -Path $ClePuissance -Name HiberbootEnabled -ErrorAction SilentlyContinue).HiberbootEnabled -eq 1) {
      Set-ItemProperty -Path $ClePuissance -Name HiberbootEnabled -Value 0 -Type DWord
      $etat.DemarrageRapide = 1; Sauver-Etat $etat
    }
    if ($plan.Reduire) { Etape "Réduction de $($plan.Lettre): de $(Go $plan.Besoin) Go..." 6; Resize-Partition -DriveLetter $plan.Lettre -Size $plan.Cible }

    Etape "Création de la partition $Etiquette..." 12
    $part = New-Partition -DiskNumber $plan.DisqueNumero -Size $plan.Besoin -AssignDriveLetter
    $etat.PartitionGuid = $part.Guid; Sauver-Etat $etat
    Start-Sleep -Seconds 2
    Format-Volume -Partition $part -FileSystem FAT32 -NewFileSystemLabel $Etiquette -Confirm:$false | Out-Null
    $part = Get-Partition -DiskNumber $plan.DisqueNumero -PartitionNumber $part.PartitionNumber
    if (-not (Est-Lettre $part.DriveLetter)) { throw 'La nouvelle partition n''a pas reçu de lettre de lecteur.' }
    $dst = "$($part.DriveLetter):\"

    Copier-Iso $Analyse $dst
    Adapter-Configs $dst $Analyse.Famille

    Etape 'Ajout au menu de démarrage...' 92
    $id = Ajouter-EntreeDemarrage $Analyse $part $Analyse.Nom $etat
    Remove-PartitionAccessPath -DiskNumber $plan.DisqueNumero -PartitionNumber $part.PartitionNumber -AccessPath $dst -ErrorAction SilentlyContinue
    Etape 'Tout est prêt.' 100
    $id
  } catch {
    $msg = $_.Exception.Message
    Journal "ÉCHEC : $msg"
    try { Invoke-Nettoyage } catch { Journal "Échec du retour en arrière : $($_.Exception.Message)" }
    throw "$msg`n`nLes modifications ont été annulées : votre PC est comme avant."
  }
}

# Démarrage unique sur l'installateur, à faire juste avant de redémarrer.
function Set-DemarrageUnique {
  $e = Lire-Etat
  if (-not $e -or -not $e.Bcd) { throw 'Aucune installation préparée.' }
  Executer bcdedit.exe @('/set', '{fwbootmgr}', 'bootsequence', $e.Bcd) | Out-Null
  Journal 'Démarrage unique programmé.'
}

function Get-Conseils([string]$Famille) {
  $c = @()
  if ($Famille -eq 'windows') {
    $c += 'Choisissez « Je n''ai pas de clé de produit » si besoin, puis « Personnalisé ».'
    $c += 'Sélectionnez la partition où installer Windows (pas la partition SESAME).'
  } elseif ($Famille -eq 'rhel') {
    $c += '« Destination de l''installation » : choisissez l''espace libre (configuration personnalisée si besoin).'
    $c += 'Ne touchez pas à la partition SESAME : l''installateur en a besoin.'
  } else {

    $c += 'Lancez « Installer » depuis le bureau de démonstration.'
    $c += 'Pour garder Windows, choisissez « Installer à côté de Windows » (double démarrage).'
    $c += 'Si ce choix n''apparaît pas : « Partitionnement manuel / Autre chose », puis l''espace libre.'
  }
  $c += 'Ne supprimez pas la partition SESAME pendant l''installation.'
  $c += 'Une fois terminé, rouvrez Sésame et cliquez sur « Nettoyer » pour récupérer la place.'
  $c
}

# ---------------------------------------------------- images téléchargées --
# Sous Windows, l'image n'est plus utile une fois copiée sur la partition SESAME : on peut tout supprimer.
function Get-ImagesTelechargees {
  if (-not (Test-Path $DossierEtat)) { return @() }
  @(Get-ChildItem -Path $DossierEtat -Filter *.iso -File -ErrorAction SilentlyContinue)
}
function Remove-ImagesTelechargees {
  $images = @(Get-ImagesTelechargees)
  if (-not $images.Count) { Etape 'Aucune image téléchargée à supprimer.'; return }
  $taille = ($images | Measure-Object Length -Sum).Sum
  foreach ($i in $images) { Close-Iso $i.FullName; Remove-Item -LiteralPath $i.FullName -Force }
  Etape "Images supprimées : $(Go $taille) Go libérés."
}

# --------------------------------------------------------------- nettoyer --
function Invoke-Nettoyage([switch]$SupprimerIso) {
  $e = Lire-Etat
  if (-not $e) { Etape 'Rien à nettoyer.'; return }
  if ($e.Bcd) {
    try { Executer bcdedit.exe @('/delete', $e.Bcd, '/f') | Out-Null; Etape 'Entrée de démarrage supprimée.' } catch { Journal $_.Exception.Message }
  }
  if ($e.Esp) {
    $l = Monter-Esp
    if ($l) {
      try { $d = Join-Path "$($l):\" $DossierEsp; if (Test-Path $d) { Remove-Item $d -Recurse -Force } } finally { Demonter-Esp $l }
    }
  }
  if ($e.PartitionGuid) {
    $p = Get-Partition | Where-Object { $_.Guid -eq $e.PartitionGuid } | Select-Object -First 1
    if ($p) {
      $vol = $p | Get-Volume -ErrorAction SilentlyContinue
      if (-not $vol -or -not $vol.FileSystem -or $vol.FileSystemLabel -eq $Etiquette) {
        Remove-Partition -InputObject $p -Confirm:$false
        Etape "Partition $Etiquette supprimée."
        # La place revient à la partition qui avait été réduite (C: pour les anciennes versions).
        $lr = if ($e.LettreReduite) { [string]$e.LettreReduite } elseif ($e.PSObject.Properties['LettreReduite']) { $null } else { $LettreC }
        if ($lr) {
          try {
            $max = (Get-PartitionSupportedSize -DriveLetter $lr).SizeMax
            if ($max -gt (Get-Partition -DriveLetter $lr).Size + 1MB) { Resize-Partition -DriveLetter $lr -Size $max; Etape "Espace rendu à $($lr):" }
          } catch { Etape "L'espace n'a pas pu être rendu à $($lr): automatiquement (Gestion des disques > Étendre le volume)." }
        } else { Etape 'La place libérée redevient de l''espace libre sur le disque.' }
      } else { Etape "La partition a été renommée : elle n'est pas supprimée, par sécurité." }
    }
  }
  if ($e.DemarrageRapide -eq 1) { Set-ItemProperty -Path $ClePuissance -Name HiberbootEnabled -Value 1 -Type DWord }
  if ($SupprimerIso -and $e.Iso -and $e.Iso.StartsWith($DossierEtat, [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $e.Iso)) {
    Remove-Item -LiteralPath $e.Iso -Force; Etape 'Image téléchargée supprimée.'
  }
  Remove-Item $FichierEtat -Force
  Etape 'Nettoyage terminé.'
}