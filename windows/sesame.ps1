<#
  Sésame — version terminal pour Windows (la fenêtre graphique est Sesame-GUI.ps1).
  Options :  -Simulation  vérifie tout et affiche le plan, sans rien modifier
             -Nettoyer    retire la partition et l'entrée de démarrage ajoutées
             -SupprimerImages  supprime les images ISO téléchargées
  Licence MIT — https://github.com/Brj04/sesame
#>
param([switch]$Simulation, [switch]$Nettoyer, [switch]$SupprimerImages)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'moteur.ps1')

function Avert([string]$m) { Write-Host "[!] $m" -ForegroundColor Yellow }
function Quitter([int]$code = 0) { Read-Host "`nAppuyez sur Entrée pour fermer" | Out-Null; exit $code }
function Erreur([string]$m) { Write-Host "[x] $m" -ForegroundColor Red; Quitter 1 }
function Confirmer([string]$q) { (Read-Host "$q [o/N]") -match '^[oOyY]$' }
function Choisir([string]$titre, [string[]]$options) {
  Write-Host ''; Write-Host $titre -ForegroundColor Cyan
  for ($i = 0; $i -lt $options.Count; $i++) { Write-Host ('  {0}) {1}' -f ($i + 1), $options[$i]) }
  while ($true) {
    $n = 0
    if ([int]::TryParse((Read-Host 'Votre choix'), [ref]$n) -and $n -ge 1 -and $n -le $options.Count) { return $n }
    Avert 'Choix invalide.'
  }
}

function Preparer {
  if (Lire-Etat) {
    Avert 'Une installation Sésame est déjà préparée sur ce PC.'
    $c = Choisir 'Que faire ?' @('Redémarrer maintenant sur l''installateur', 'La nettoyer', 'Rien')
    if ($c -eq 1) { Set-DemarrageUnique; Restart-Computer -Force }
    if ($c -eq 2) { Invoke-Nettoyage }
    return
  }
  $options = @($Catalogue | ForEach-Object { "$($_.Nom) — $($_.Description)" }) + 'J''ai déjà un fichier ISO (Red Hat, Zorin OS, Pop!_OS...)'
  $c = Choisir 'Quel système voulez-vous installer ?' $options
  if ($c -le $Catalogue.Count -and -not $Catalogue[$c - 1].Guide) {
    $iso = Get-IsoCatalogue $Catalogue[$c - 1]
    Write-Progress -Activity 'Sésame' -Completed
  } else {
    if ($c -le $Catalogue.Count) {
      $e = $Catalogue[$c - 1]
      Write-Host "  1. La page officielle s'ouvre : $($e.Base)"
      Write-Host '  2. Téléchargez l''image ISO 64 bits (pour Windows 10 : outil « Créer un support », puis « Fichier ISO »).'
      Write-Host '  3. Indiquez ci-dessous le fichier téléchargé.'
      try { Start-Process $e.Base } catch { }
    }

    $chemin = (Read-Host 'Chemin du fichier ISO (glissez-le ici)').Trim('"', ' ')
    if (-not (Test-Path -LiteralPath $chemin)) { Erreur 'Fichier introuvable.' }
    $iso = [pscustomobject]@{ Chemin = $chemin; Nom = [IO.Path]::GetFileNameWithoutExtension($chemin) }
  }

  $a = Get-AnalyseIso $iso.Chemin $iso.Nom
  if ($a.Probleme) { Erreur $a.Probleme }
  $plan = Get-Plan $a
  $possibles = @($plan.Emplacements | Where-Object { $_.Possible })
  if (-not $possibles.Count) { Erreur $plan.Probleme }

  # Choix de l'emplacement de la partition temporaire (Entrée = recommandation)
  Write-Host ''; Write-Host 'Où mettre l''installateur ?' -ForegroundColor Cyan
  Write-Host "  Sésame crée une partition temporaire de $(Go ($plan.Besoin + $MargePartition)) Go, supprimée au nettoyage."
  $i = 0
  foreach ($e in $plan.Emplacements) {
    $i++
    $marque = if ($e.Recommande) { '  (recommandé)' } elseif (-not $e.Possible) { '  (impossible)' } else { '' }
    $couleur = if ($e.Possible) { 'White' } else { 'DarkGray' }
    Write-Host ('  {0}) {1}{2}' -f $i, $e.Titre, $marque) -ForegroundColor $couleur
    Write-Host "     $($e.Detail)" -ForegroundColor DarkGray
    Write-Host "     $($e.Raison)" -ForegroundColor DarkGray
  }
  while ($true) {
    $r = Read-Host 'Votre choix (Entrée = recommandé)'
    if (-not $r) { $choisi = $plan.Emplacement; break }
    $n = 0
    if ([int]::TryParse($r, [ref]$n) -and $n -ge 1 -and $n -le $plan.Emplacements.Count -and $plan.Emplacements[$n - 1].Possible) { $choisi = $plan.Emplacements[$n - 1]; break }
    Avert 'Choix invalide ou emplacement impossible.'
  }

  Write-Host ''; Write-Host 'Récapitulatif' -ForegroundColor Cyan
  Write-Host "  Système à installer : $($a.Nom)"
  if ($choisi.Type -eq 'reduire') { Write-Host "  Place utilisée      : $(Go $plan.Besoin) Go pris sur $($choisi.Lettre): (réduit automatiquement)" }
  else { Write-Host "  Place utilisée      : $(Go $plan.Besoin) Go dans l'espace libre du disque $($choisi.DisqueNumero)" }
  Write-Host '  Démarrage           : l''installateur se lancera au prochain redémarrage (une seule fois)'
  if ($a.Avertissement) { Avert $a.Avertissement }
  if ($plan.BitLocker) { Avert 'BitLocker est actif : il sera suspendu 2 redémarrages. Gardez votre clé de récupération à portée de main.' }
  Avert 'Sauvegardez vos fichiers importants avant d''installer un système.'
  Write-Host ''
  if ($Simulation) { Etape 'Mode simulation : aucune modification effectuée.'; return }
  if (-not (Confirmer 'Continuer ?')) { return }

  try { Invoke-Installation $a $choisi.Id | Out-Null }
 catch { Write-Progress -Activity 'Sésame' -Completed; Erreur $_.Exception.Message }
  Write-Progress -Activity 'Sésame' -Completed
  Write-Host ''; Write-Host 'Pendant l''installation :' -ForegroundColor Cyan
  Get-Conseils $a.Famille | ForEach-Object { Write-Host "  - $_" }
  Write-Host '  - Si le PC refuse de démarrer l''installateur : désactivez « Secure Boot » dans le BIOS/UEFI.'
  Write-Host ''
  if (Confirmer 'Redémarrer maintenant pour lancer l''installation ?') { Set-DemarrageUnique; Restart-Computer -Force }
  else { Write-Host 'Relancez Sésame quand vous serez prêt : il proposera de redémarrer sur l''installateur.' }
}

function Supprimer-Images {
  $images = @(Get-ImagesTelechargees)
  if (-not $images.Count) { Etape 'Aucune image téléchargée à supprimer.'; return }
  Write-Host "Images téléchargées ($(Go (($images | Measure-Object Length -Sum).Sum)) Go) :"
  $images | ForEach-Object { Write-Host "  - $($_.Name)" }
  if (Confirmer 'Supprimer ces images ?') { Remove-ImagesTelechargees }
}

try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  Write-Host ''; Write-Host "  Sésame $Version — installer un système sans clé USB" -ForegroundColor Cyan
  $blocages = @(Get-Blocages)
  if ($blocages.Count) { Erreur ($blocages -join "`n    ") }
  if ($SupprimerImages) { Supprimer-Images; Quitter }
  if ($Nettoyer) { Invoke-Nettoyage -SupprimerIso:(Confirmer 'Supprimer aussi l''image téléchargée ?'); Quitter }
  switch (Choisir 'Que voulez-vous faire ?' @('Préparer l''installation d''un système (Linux ou Windows)', 'Nettoyer (retirer ce que Sésame a ajouté)', 'Supprimer les images téléchargées (libérer de la place)', 'Quitter')) {
    1 { Preparer }
    2 { Invoke-Nettoyage -SupprimerIso:(Confirmer 'Supprimer aussi l''image téléchargée ?') }
    3 { Supprimer-Images }
  }
  Quitter
} catch { Erreur "Erreur inattendue : $($_.Exception.Message)" }
