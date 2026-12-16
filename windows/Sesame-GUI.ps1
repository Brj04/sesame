<#
  Sésame — interface graphique pour Windows.
  Le plus simple : double-cliquez sur Sesame.bat.
  Licence MIT — https://github.com/Brj04/sesame
#>
$ErrorActionPreference = 'Stop'
$CheminMoteur = Join-Path $PSScriptRoot 'moteur.ps1'
. $CheminMoteur

Add-Type -Name Natif -Namespace Sesame -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern System.IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int n);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
'@

# Relance en administrateur si besoin (si on n'est pas passé par Sesame.bat).
$estAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $estAdmin) {
  Start-Process powershell.exe -Verb RunAs -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', "`"$PSCommandPath`"")
  exit
}
[void][Sesame.Natif]::ShowWindow([Sesame.Natif]::GetConsoleWindow(), 0)   # cache la console
[void][Sesame.Natif]::SetProcessDPIAware()
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

# ------------------------------------------------------------------ thème --
function Couleur([int]$r, [int]$g, [int]$b) { [Drawing.Color]::FromArgb($r, $g, $b) }
$CAccent  = Couleur 13 110 99      # vert sarcelle
$CAccentC = Couleur 228 243 240
$CTexte   = Couleur 31 41 51
$CGris    = Couleur 100 110 120
$CFond2   = Couleur 246 247 248
$CRouge   = Couleur 185 28 28
$COrange  = Couleur 154 72 6
function Police([float]$Taille, [switch]$Gras) {
  $style = if ($Gras) { [Drawing.FontStyle]::Bold } else { [Drawing.FontStyle]::Regular }
  New-Object Drawing.Font('Segoe UI', $Taille, $style)
}
$g = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $Echelle = $g.DpiX / 96; $g.Dispose()
function S([double]$n) { [int]([math]::Round($n * $Echelle)) }
function Taille([double]$l, [double]$h) { New-Object Drawing.Size((S $l), (S $h)) }
function Point([double]$x, [double]$y) { New-Object Drawing.Point((S $x), (S $y)) }
function Marge([double]$b) { New-Object Windows.Forms.Padding(0, 0, 0, (S $b)) }

# ---------------------------------------------------------------- fenêtre --
$form = New-Object Windows.Forms.Form
$form.Text = "Sésame $Version"
$form.ClientSize = Taille 760 600
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.BackColor = [Drawing.Color]::White
$form.Font = Police 10
try { $form.Icon = [Drawing.Icon]::ExtractAssociatedIcon((Join-Path $env:SystemRoot 'System32\diskmgmt.msc')) } catch { }

$contenu = New-Object Windows.Forms.FlowLayoutPanel
$contenu.Dock = 'Fill'; $contenu.FlowDirection = 'TopDown'; $contenu.WrapContents = $false; $contenu.AutoScroll = $true
$contenu.Padding = New-Object Windows.Forms.Padding((S 30), (S 20), (S 20), (S 8))

$entete = New-Object Windows.Forms.Panel
$entete.Dock = 'Top'; $entete.Height = S 88; $entete.BackColor = $CAccent
$titre = New-Object Windows.Forms.Label
$titre.Text = 'Sésame'; $titre.Font = Police 21 -Gras; $titre.ForeColor = [Drawing.Color]::White
$titre.AutoSize = $true; $titre.Location = Point 28 12
$sousTitre = New-Object Windows.Forms.Label
$sousTitre.Text = 'Installez Linux ou Windows sans clé USB'; $sousTitre.Font = Police 10.5
$sousTitre.ForeColor = Couleur 205 236 231; $sousTitre.AutoSize = $true; $sousTitre.Location = Point 31 54
$entete.Controls.AddRange(@($titre, $sousTitre))

$pied = New-Object Windows.Forms.Panel
$pied.Dock = 'Bottom'; $pied.Height = S 66; $pied.BackColor = $CFond2
$btnSuivant = New-Object Windows.Forms.Button
$btnSuivant.Size = Taille 200 40; $btnSuivant.Location = Point (760 - 28 - 200) 13
$btnSuivant.FlatStyle = 'Flat'; $btnSuivant.FlatAppearance.BorderSize = 0
$btnSuivant.BackColor = $CAccent; $btnSuivant.ForeColor = [Drawing.Color]::White; $btnSuivant.Font = Police 10.5 -Gras
$btnSuivant.Cursor = 'Hand'
$btnRetour = New-Object Windows.Forms.Button
$btnRetour.Size = Taille 130 40; $btnRetour.Location = Point (760 - 28 - 200 - 12 - 130) 13
$btnRetour.FlatStyle = 'Flat'; $btnRetour.FlatAppearance.BorderColor = Couleur 200 205 210
$btnRetour.BackColor = [Drawing.Color]::White; $btnRetour.ForeColor = $CTexte; $btnRetour.Cursor = 'Hand'
$lien = New-Object Windows.Forms.LinkLabel
$lien.AutoSize = $true; $lien.Location = Point 28 25; $lien.LinkColor = $CAccent; $lien.ActiveLinkColor = $CAccent
$pied.Controls.AddRange(@($btnSuivant, $btnRetour, $lien))

$form.Controls.Add($contenu)   # d'abord le contenu (Fill), puis l'en-tête et le pied
$form.Controls.Add($entete)
$form.Controls.Add($pied)

$script:ActionSuivant = $null; $script:ActionRetour = $null; $script:ActionLien = $null
$btnSuivant.Add_Click({ if ($script:ActionSuivant) { & $script:ActionSuivant } })
$btnRetour.Add_Click({ if ($script:ActionRetour) { & $script:ActionRetour } })
$lien.Add_LinkClicked({ if ($script:ActionLien) { & $script:ActionLien } })


function Boutons($Suivant, [scriptblock]$ActionS, $Retour, [scriptblock]$ActionR, $TexteLien = $null, [scriptblock]$ActionL = $null) {
    $btnSuivant.Visible = [bool]$Suivant
    $btnSuivant.Enabled = $true
    if ($Suivant) {
        $btnSuivant.Text = $Suivant
    }

    $btnRetour.Visible = [bool]$Retour
    if ($Retour) {
        $btnRetour.Text = $Retour
    }

    $lien.Visible = [bool]$TexteLien
    if ($TexteLien) {
        $lien.Text = $TexteLien
    }

    $script:ActionSuivant = $ActionS
    $script:ActionRetour = $ActionR
    $script:ActionLien = $ActionL
}


# ---------------------------------------------------------- briques d'UI --
function Vider { $contenu.Controls.Clear(); $contenu.AutoScrollPosition = New-Object Drawing.Point(0, 0) }

function L([string]$Texte, [float]$TaillePolice = 10, [switch]$Gras, $CouleurTexte = $CTexte, [double]$Bas = 6) {
  $l = New-Object Windows.Forms.Label
  $l.Text = $Texte; $l.Font = Police $TaillePolice -Gras:$Gras; $l.ForeColor = $CouleurTexte
  $l.AutoSize = $true; $l.MaximumSize = Taille 690 0; $l.Margin = Marge $Bas
  $contenu.Controls.Add($l); $l
}

# Encadré coloré : info, avert ou erreur.
function Avis([string]$Texte, [string]$Type = 'avert') {
  $l = L $Texte 9.5 -Bas 8
  switch ($Type) {
    'erreur' { $l.BackColor = Couleur 254 242 242; $l.ForeColor = $CRouge }
    'info'   { $l.BackColor = $CAccentC;           $l.ForeColor = Couleur 10 80 72 }
    default  { $l.BackColor = Couleur 255 247 235; $l.ForeColor = $COrange }
  }
  $l.Padding = New-Object Windows.Forms.Padding((S 10), (S 8), (S 10), (S 8))
  $l.MinimumSize = Taille 690 0
  $l
}

# Ligne « clé : valeur » du récapitulatif.
function Ligne([string]$Cle, [string]$Valeur) {
  $p = New-Object Windows.Forms.Panel
  $c = New-Object Windows.Forms.Label
  $c.Text = $Cle; $c.ForeColor = $CGris; $c.Location = Point 0 0; $c.Size = Taille 170 22
  $v = New-Object Windows.Forms.Label
  $v.Text = $Valeur; $v.ForeColor = $CTexte; $v.Font = Police 10 -Gras; $v.Location = Point 175 0
  $v.AutoSize = $true; $v.MaximumSize = Taille 510 0
  $h = [math]::Max((S 22), $v.GetPreferredSize((Taille 510 0)).Height)
  $p.Size = New-Object Drawing.Size((S 690), $h); $p.Margin = Marge 8
  $p.Controls.AddRange(@($c, $v)); $contenu.Controls.Add($p)
}

# Carte de choix (bouton radio + description). Les cartes se désélectionnent entre elles.
$script:Radios = @()
function Carte([string]$Nom, [string]$Description, $Valeur, [double]$Hauteur = 60) {
  $p = New-Object Windows.Forms.Panel
  $p.Size = Taille 690 $Hauteur; $p.Margin = Marge 6; $p.BackColor = $CFond2; $p.Cursor = 'Hand'
  $r = New-Object Windows.Forms.RadioButton
  $r.Text = $Nom; $r.Font = Police 10.5 -Gras; $r.AutoSize = $true; $r.Location = Point 12 7; $r.Tag = $Valeur
  $d = New-Object Windows.Forms.Label
  $d.Text = $Description; $d.Font = Police 9; $d.ForeColor = $CGris; $d.AutoSize = $true; $d.Location = Point 32 33
  $p.Tag = $r; $d.Tag = $r
  $p.Add_Click({ if ($this.Tag.Enabled) { $this.Tag.Checked = $true } })
  $d.Add_Click({ if ($this.Tag.Enabled) { $this.Tag.Checked = $true } })
  $r.Add_CheckedChanged({ Selection $this })
  $p.Controls.AddRange(@($r, $d)); $contenu.Controls.Add($p)
  $script:Radios += $r
  $r
}
function Selection($r) {
  if ($r.Checked) { foreach ($x in $script:Radios) { if ($x -ne $r) { $x.Checked = $false } } }
  $r.Parent.BackColor = if ($r.Checked) { $CAccentC } else { $CFond2 }
  $btnSuivant.Enabled = [bool]($script:Radios | Where-Object { $_.Checked })
}

# ------------------------------------------------- travail en arrière-plan --
$Sync = [hashtable]::Synchronized(@{})
$script:Tache = $null; $script:Annule = $false
$minuteur = New-Object Windows.Forms.Timer
$minuteur.Interval = 250
$minuteur.Add_Tick({
  if ($script:lblMessage -and $Sync.Message) { $script:lblMessage.Text = $Sync.Message }
  if ($script:lblDetail) { $script:lblDetail.Text = [string]$Sync.Detail }
  if ($script:barre) { $script:barre.Value = [math]::Max(0, [math]::Min(100, [int]$Sync.Pourcent)) }
  if ($Sync.Fini -and $script:Tache) {
    $minuteur.Stop()
    $t = $script:Tache; $script:Tache = $null
    try { [void]$t.PS.EndInvoke($t.Async) } catch { }
    $t.PS.Dispose(); $t.RS.Close()
    & $t.Fin
  }
})

function Lancer([string]$Code, $Param, [scriptblock]$Fin) {
  foreach ($k in 'Message', 'Detail', 'Erreur', 'Resultat') { $Sync[$k] = $null }
  $Sync.Pourcent = 0; $Sync.Fini = $false; $Sync.Param = $Param; $Sync.Code = $Code
  $script:Annule = $false
  $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'STA'; $rs.Open()
  $rs.SessionStateProxy.SetVariable('Sync', $Sync)
  $rs.SessionStateProxy.SetVariable('CheminMoteur', $CheminMoteur)
  $ps = [powershell]::Create(); $ps.Runspace = $rs
  [void]$ps.AddScript({
    $ErrorActionPreference = 'Stop'
    try {
      [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
      . $CheminMoteur
      $Sync.Resultat = & ([scriptblock]::Create($Sync.Code))
    } catch { $Sync.Erreur = $_.Exception.Message }
    finally { $Sync.Fini = $true }
  })
  $script:Tache = @{ PS = $ps; RS = $rs; Async = $ps.BeginInvoke(); Fin = $Fin }
  $minuteur.Start()
}

function Page-Travail([string]$Titre, [switch]$Annulable) {
  Vider
  [void](L $Titre 14 -Gras -Bas 18)
  $script:lblMessage = L 'Démarrage...' 10.5 -Bas 10
  $script:barre = New-Object Windows.Forms.ProgressBar
  $script:barre.Size = Taille 690 22; $script:barre.Style = 'Continuous'; $script:barre.Margin = Marge 6
  $contenu.Controls.Add($script:barre)
  $script:lblDetail = L '' 9 -CouleurTexte $CGris -Bas 24
  [void](L 'Vous pouvez continuer à utiliser votre PC pendant ce temps.' 9.5 -CouleurTexte $CGris)
  if ($Annulable) {
    Boutons $null $null 'Annuler' { $script:Annule = $true; if ($script:Tache) { [void]$script:Tache.PS.BeginStop($null, $null) } }
  } else { Boutons $null $null $null $null }
}

# ----------------------------------------------------------------- pages --
function Page-Erreur([string]$Message, [switch]$SansRetour) {
  Vider
  [void](L 'Un problème est survenu' 14 -Gras -CouleurTexte $CRouge -Bas 12)
  [void](Avis $Message 'erreur')
  [void](L "Journal détaillé : $DossierEtat\journal.txt" 9 -CouleurTexte $CGris)
  if ($SansRetour) { Boutons 'Fermer' { $form.Close() } $null $null }
  else { Boutons 'Retour à l''accueil' { Page-Accueil } 'Fermer' { $form.Close() } }
}

function Page-Message([string]$Titre, [string]$Texte) {
  Vider
  [void](L $Titre 14 -Gras -CouleurTexte $CAccent -Bas 10)
  [void](L $Texte 10.5)
  Boutons 'Retour à l''accueil' { Page-Accueil } 'Fermer' { $form.Close() }
}

function Choisir-FichierIso {
  $dlg = New-Object Windows.Forms.OpenFileDialog
  $dlg.Filter = 'Images ISO (*.iso)|*.iso'; $dlg.Title = 'Choisissez le fichier ISO'
  if ($dlg.ShowDialog($form) -eq [Windows.Forms.DialogResult]::OK) {
    $script:IsoLocal = $dlg.FileName
    $script:LabelIso.Text = "Fichier choisi : $([IO.Path]::GetFileName($dlg.FileName))"
    $script:RadioIso.Checked = $true
  } elseif (-not $script:IsoLocal) { $script:RadioIso.Checked = $false }
}

function Page-Accueil {
  Vider
  $script:Radios = @()
  $etat = Lire-Etat
  if ($etat) { Page-DejaPrete $etat; return }

  [void](L 'Quel système voulez-vous installer ?' 14 -Gras -Bas 12)
  foreach ($e in $Catalogue) {
    $d = $e.Description
    if (-not $e.SecureBoot -and -not $e.Guide) { $d += '  ·  Secure Boot à désactiver' }
    [void](Carte $e.Nom $d $e)
  }
  $script:RadioIso = Carte 'Un fichier ISO sur ce PC' 'Red Hat, Zorin OS, Pop!_OS... (cliquez pour le choisir)' 'iso'
  $script:LabelIso = $script:RadioIso.Parent.Controls[1]
  $script:RadioIso.Parent.Add_Click({ Choisir-FichierIso })
  $script:LabelIso.Add_Click({ Choisir-FichierIso })
  $script:RadioIso.Add_Click({ if (-not $script:IsoLocal) { Choisir-FichierIso } })
  if ($script:IsoLocal) { $script:LabelIso.Text = "Fichier choisi : $([IO.Path]::GetFileName($script:IsoLocal))" }
  [void](L 'Windows : téléchargez l''ISO officiel sur microsoft.com/fr-fr/software-download/windows11' 9 -CouleurTexte $CGris -Bas 0)
  Lien-Images

  Boutons 'Suivant  →' { Demarrer-Analyse } $null $null 'Nettoyer une installation précédente' { Demander-Nettoyage }
  $btnSuivant.Enabled = $false
}

function Page-DejaPrete($Etat) {
  [void](L 'Une installation est déjà prête' 14 -Gras -Bas 10)
  [void](L "L'installateur de $($Etat.Nom) est en place sur ce PC." 10.5 -Bas 14)
  [void](Avis 'Pour le lancer, cliquez sur « Redémarrer sur l''installateur ».' 'info')
  [void](L 'Vous avez déjà installé le système ? Cliquez sur « Nettoyer » pour supprimer l''installateur et récupérer la place.' 10 -CouleurTexte $CGris)
  Lien-Images
  Boutons 'Redémarrer sur l''installateur' { Redemarrer } $null $null 'Nettoyer (supprimer l''installateur)' { Demander-Nettoyage }
}

function Demarrer-Analyse {
  $sel = $script:Radios | Where-Object { $_.Checked } | Select-Object -First 1
  if (-not $sel) { return }
  # Entrée « guidée » (Windows) : page officielle de Microsoft, puis choix du fichier téléchargé.
  if ($sel.Tag -ne 'iso' -and $sel.Tag.Guide) {
    try { Start-Process $sel.Tag.Base } catch { }
    $r = [Windows.Forms.MessageBox]::Show($form,
      "La page officielle de Microsoft s'ouvre dans votre navigateur.`n`n1. Choisissez l'édition et la langue (ou, pour Windows 10, l'outil « Créer un support d'installation » puis « Fichier ISO »).`n2. Téléchargez l'image ISO 64 bits.`n3. Une fois le téléchargement terminé, cliquez sur OK et choisissez le fichier.`n`nAdresse : $($sel.Tag.Base)",
      $sel.Tag.Nom, 'OKCancel', 'Information')
    if ($r -ne 'OK') { return }
    $script:IsoLocal = $null
    Choisir-FichierIso
    if (-not $script:IsoLocal) { return }
    $sel = $script:RadioIso
  }
  if ($sel.Tag -eq 'iso') {

    if (-not $script:IsoLocal) { Choisir-FichierIso; if (-not $script:IsoLocal) { return } }
    $param = @{ Entree = $null; Chemin = $script:IsoLocal; Nom = [IO.Path]::GetFileNameWithoutExtension($script:IsoLocal) }
  } else { $param = @{ Entree = $sel.Tag } }
  $script:Choix = $param
  $script:Emplacement = $null


  Page-Travail 'Préparation de l''image' -Annulable
  Lancer @'
    $p = $Sync.Param
    if ($p.Entree) { $iso = Get-IsoCatalogue $p.Entree } else { $iso = [pscustomobject]@{ Chemin = $p.Chemin; Nom = $p.Nom } }
    $a = Get-AnalyseIso $iso.Chemin $iso.Nom
    $plan = Get-Plan $a
    $sb = $false; try { $sb = [bool](Confirm-SecureBootUEFI) } catch { }
    [pscustomobject]@{ Analyse = $a; Plan = $plan; SecureBoot = $sb }
'@ $param {
    if ($script:Annule) { Page-Accueil; return }
    if ($Sync.Erreur) { Page-Erreur $Sync.Erreur; return }
    $script:Resultat = @($Sync.Resultat)[-1]
    $script:Emplacement = $script:Resultat.Plan.Emplacement
    if ($script:Resultat.Analyse.Probleme) { Page-Recap } else { Page-Emplacement }
  }
}

# Choix de l'emplacement de la partition temporaire, avec la recommandation de Sésame.
function Page-Emplacement {
  $p = $script:Resultat.Plan
  Vider
  $script:Radios = @()
  [void](L 'Où mettre l''installateur ?' 14 -Gras -Bas 4)
  [void](L "Sésame crée une partition temporaire de $(Go ($p.Besoin + $MargePartition)) Go, supprimée au nettoyage. Choisissez où prendre cette place." 9.5 -CouleurTexte $CGris -Bas 10)
  $reco = $p.Emplacements | Where-Object { $_.Recommande } | Select-Object -First 1
  if (-not $reco) {
    [void](Avis $p.Probleme 'erreur')
    Boutons 'Suivant  →' $null '←  Retour' { Page-Accueil }
    $btnSuivant.Enabled = $false
    return
  }
  [void](Avis "Recommandation : $($reco.Titre). $($reco.Raison)" 'info')
  foreach ($e in $p.Emplacements) {
    $titre = if ($e.Recommande) { "$($e.Titre)   (recommandé)" } else { $e.Titre }
    $r = Carte $titre "$($e.Detail)`n$($e.Raison)" $e 78
    if (-not $e.Possible) { $r.Enabled = $false; $r.Parent.Cursor = 'Default'; $r.Parent.Controls[1].ForeColor = Couleur 160 165 170 }
  }
  $choisi = if ($script:Emplacement) { $script:Emplacement.Id } else { $reco.Id }
  foreach ($r in $script:Radios) { if ($r.Tag.Id -eq $choisi -and $r.Enabled) { $r.Checked = $true } }
  Boutons 'Suivant  →' {
    $sel = $script:Radios | Where-Object { $_.Checked } | Select-Object -First 1
    if ($sel) { $script:Emplacement = $sel.Tag; Page-Recap }
  } '←  Retour' { Page-Accueil }
  $btnSuivant.Enabled = [bool]($script:Radios | Where-Object { $_.Checked })
}

function Page-Recap {
  $a = $script:Resultat.Analyse; $p = $script:Resultat.Plan
  Vider
  [void](L 'Récapitulatif' 14 -Gras -Bas 14)
  Ligne 'Système' $a.Nom
  Ligne 'Image' ('{0}  ({1} Go)' -f (Split-Path $a.Chemin -Leaf), (Go $a.Taille))
  $e = $script:Emplacement
  if ($e -and $e.Type -eq 'reduire') { Ligne 'Place utilisée' "$(Go $p.Besoin) Go, pris sur $($e.Lettre): (réduit automatiquement)" }
  elseif ($e) { Ligne 'Place utilisée' "$(Go $p.Besoin) Go, dans l'espace libre du disque $($e.DisqueNumero)" }
  Ligne 'Démarrage' 'L''installateur se lancera au prochain redémarrage, une seule fois.'
  [void](L '' 4 -Bas 4)

  $script:SecureBootAOff = $script:Resultat.SecureBoot -and (
    ($script:Choix.Entree -and -not $script:Choix.Entree.SecureBoot) -or (-not $script:Choix.Entree -and $a.Famille -eq 'arch'))

  $probleme = if ($a.Probleme) { $a.Probleme } elseif (-not $e) { $p.Probleme } elseif (-not $e.Possible) { $e.Raison } else { $null }
  if ($probleme) {
    [void](Avis $probleme 'erreur')
    Boutons 'Préparer l''installation' $null '←  Retour' { if ($script:Resultat.Analyse.Probleme) { Page-Accueil } else { Page-Emplacement } }
    $btnSuivant.Enabled = $false
    return
  }
  if ($a.Avertissement) { [void](Avis $a.Avertissement) }
  if ($p.BitLocker) { [void](Avis 'BitLocker est actif : Sésame le suspend pour 2 redémarrages. Gardez votre clé de récupération à portée de main.') }
  if ($script:SecureBootAOff) { [void](Avis 'Ce système ne démarre pas avec Secure Boot, qui est activé sur ce PC. Il faudra le désactiver dans le BIOS/UEFI (Sésame vous proposera d''y aller).') }
  if ($a.Famille -eq 'windows') { [void](Avis 'Windows sera installé sur la partition que vous choisirez pendant l''installation.' 'info') }
  else { [void](Avis 'Pendant l''installation, choisissez « Installer à côté de Windows » pour garder Windows.' 'info') }

  $case = New-Object Windows.Forms.CheckBox
  $case.Text = 'J''ai sauvegardé mes fichiers importants'; $case.AutoSize = $true; $case.Margin = Marge 4
  $case.Add_CheckedChanged({ $btnSuivant.Enabled = $this.Checked })
  $contenu.Controls.Add($case)

  Boutons 'Préparer l''installation' { Demarrer-Installation } '←  Retour' { Page-Emplacement }
  $btnSuivant.Enabled = $false
}

function Demarrer-Installation {
  Page-Travail 'Préparation de l''installation'
  Lancer 'Invoke-Installation $Sync.Param.Analyse $Sync.Param.Id | Out-Null; ''ok''' @{ Analyse = $script:Resultat.Analyse; Id = $script:Emplacement.Id } {
    if ($Sync.Erreur) { Page-Erreur $Sync.Erreur; return }
    Page-Fin
  }
}

function Page-Fin {
  $a = $script:Resultat.Analyse
  Vider
  [void](L 'Tout est prêt !' 16 -Gras -CouleurTexte $CAccent -Bas 4)
  [void](L "L'installateur de $($a.Nom) démarrera au prochain redémarrage." 10.5 -Bas 14)
  [void](L 'Pendant l''installation :' 10.5 -Gras -Bas 6)
  foreach ($c in (Get-Conseils $a.Famille)) { [void](L "•   $c" 10 -Bas 4) }
  [void](L '' 4 -Bas 6)
  [void](Avis 'Si le PC redémarre directement sur Windows : ouvrez le menu de démarrage (F12, F11, F8 ou Échap selon la marque) et choisissez « Sesame ».' 'info')
  if ($script:SecureBootAOff) {
    [void](Avis 'Secure Boot doit être désactivé : cliquez sur « Ouvrir le BIOS/UEFI », désactivez « Secure Boot », enregistrez et quittez.')
    Boutons 'Redémarrer maintenant' { Redemarrer } 'Plus tard' { Plus-Tard } 'Ouvrir le BIOS/UEFI' { Redemarrer -Bios }
  } else {
    Boutons 'Redémarrer maintenant' { Redemarrer } 'Plus tard' { Plus-Tard }
  }
}

function Plus-Tard {
  [void][Windows.Forms.MessageBox]::Show($form, 'Relancez Sésame quand vous serez prêt : il proposera de redémarrer sur l''installateur.', 'Sésame')
  $form.Close()
}

function Redemarrer([switch]$Bios) {
  $r = [Windows.Forms.MessageBox]::Show($form, 'Enregistrez votre travail et fermez vos applications. Redémarrer maintenant ?', 'Sésame', 'YesNo', 'Question')
  if ($r -ne 'Yes') { return }
  try {
    Set-DemarrageUnique
    if ($Bios) { & shutdown.exe /r /fw /t 0 } else { Restart-Computer -Force }
  } catch { Page-Erreur $_.Exception.Message }
}

# Lien « Supprimer les images téléchargées (x Go) », affiché seulement s'il y en a.
function Lien-Images {
  $images = @(Get-ImagesTelechargees)
  if (-not $images.Count) { return }
  $l = New-Object Windows.Forms.LinkLabel
  $l.Text = "Supprimer les images téléchargées ($(Go (($images | Measure-Object Length -Sum).Sum)) Go)"
  $l.AutoSize = $true; $l.Margin = New-Object Windows.Forms.Padding(0, (S 14), 0, 0)
  $l.LinkColor = $CAccent; $l.ActiveLinkColor = $CAccent; $l.Font = Police 9.5
  $l.Add_LinkClicked({ Demander-SuppressionImages })
  $contenu.Controls.Add($l)
}

function Demander-SuppressionImages {
  $images = @(Get-ImagesTelechargees)
  if (-not $images.Count) { [void][Windows.Forms.MessageBox]::Show($form, 'Aucune image téléchargée à supprimer.', 'Sésame'); return }
  $noms = ($images | ForEach-Object { "  •  $($_.Name)" }) -join "`n"
  $script:TailleImages = Go (($images | Measure-Object Length -Sum).Sum)
  $r = [Windows.Forms.MessageBox]::Show($form, "Supprimer ces images ?`n`n$noms`n`nPlace libérée : $($script:TailleImages) Go`n(Vous pourrez les retélécharger plus tard.)",
    'Supprimer les images', 'YesNo', 'Question')
  if ($r -ne 'Yes') { return }
  Page-Travail 'Suppression des images'
  Lancer 'Remove-ImagesTelechargees' $null {
    if ($Sync.Erreur) { Page-Erreur $Sync.Erreur; return }
    Page-Message 'Images supprimées' "$($script:TailleImages) Go de place libérée sur votre disque."
  }
}

function Demander-Nettoyage {
  if (-not (Lire-Etat)) {
    [void][Windows.Forms.MessageBox]::Show($form, 'Rien à nettoyer : Sésame n''a rien ajouté sur ce PC.', 'Sésame')
    return
  }
  $r = [Windows.Forms.MessageBox]::Show($form,
    "Sésame va supprimer la partition SESAME et l'entrée de démarrage, puis rendre la place à $($LettreC):.`n`nSupprimer aussi l'image ISO téléchargée ?`n`nOui : tout supprimer`nNon : garder l'image`nAnnuler : ne rien faire",
    'Nettoyer', 'YesNoCancel', 'Question')
  if ($r -eq 'Cancel') { return }
  Page-Travail 'Nettoyage'
  Lancer 'Invoke-Nettoyage -SupprimerIso:([bool]$Sync.Param)' ($r -eq 'Yes') {
    if ($Sync.Erreur) { Page-Erreur $Sync.Erreur; return }
    Page-Message 'Nettoyage terminé' 'L''installateur a été supprimé et la place rendue. Votre PC est revenu comme avant.'
  }
}

# Pas de fermeture pendant que le disque est modifié.
$form.Add_FormClosing({
  param($s, $e)
  if ($script:Tache) {
    if ($btnRetour.Visible -and $btnRetour.Text -eq 'Annuler') { [void]$script:Tache.PS.BeginStop($null, $null) }
    else {
      [void][Windows.Forms.MessageBox]::Show($form, 'Patientez : Sésame est en train de modifier le disque.', 'Sésame')
      $e.Cancel = $true
    }
  }
})

# ------------------------------------------------------------- démarrage --
$blocages = @(Get-Blocages)
if ($blocages.Count) { Page-Erreur ($blocages -join "`n") -SansRetour } else { Page-Accueil }
[void]$form.ShowDialog()
