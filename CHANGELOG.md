# Journal des versions

## 0.6.0 — 3 décembre 2026
- **Nouveaux systèmes** : Parrot OS (Home), Rocky Linux 10 et AlmaLinux 10 (compatibles Red Hat, version Live GNOME).
- **Windows 11 et Windows 10** dans la liste : Sésame ouvre la page officielle de Microsoft (qui ne permet pas de téléchargement automatique), puis on choisit le fichier téléchargé.
- **Red Hat Enterprise Linux** (et les ISO DVD de Rocky ou AlmaLinux) : nouvelle famille « rhel », avec l'installateur Anaconda redirigé vers la partition SESAME.
- Seules les empreintes SHA-256 sont retenues dans les fichiers de sommes (Parrot mêle MD5, SHA-256 et SHA-512).
- Option Linux `--page-guide N`.
- Windows 7 n'est volontairement pas pris en charge (voir la FAQ).

## 0.5.0 — 3 décembre 2026
- **Catalogue élargi à 9 systèmes** : ajout de Linux Mint (Cinnamon), Kubuntu 26.04, Xubuntu 26.04, Fedora Workstation 45 et Debian Live KDE Plasma.
- Lecture du format de sommes de contrôle de Fedora (`SHA256 (fichier) = empreinte`).
- Quand plusieurs versions sont proposées, la plus récente est choisie (tri par numéro de version).
- Nouveau test : le catalogue doit être identique sous Windows et sous Linux.

## 0.4.0 — 2 décembre 2026
- **Choix de l'emplacement de la partition temporaire**, avec une recommandation expliquée :
  - Windows : espace libre, ou réduction de n'importe quelle partition NTFS d'un disque interne (pas seulement `C:`). Les emplacements impossibles sont grisés avec la raison.
  - Linux : zones libres de tous les disques, lues sans droits root ; la fenêtre propose « Automatique », « Sans partition » ou « Je choisis où ».
- Le nettoyage rend la place à la partition qui avait été réduite.
- Nouvelles options Linux : `--besoin`, `--lister-zones`, `--zone DISQUE:DÉBUT`.
- **Tests automatiques** : 14 tests Bash, des tests Pester pour Windows, intégration continue GitHub Actions (ShellCheck, PSScriptAnalyzer, Pester sous Windows PowerShell 5.1).
- Dépôt : guide de contribution, politique de sécurité, code de conduite, modèles de tickets et de *pull request*, Dependabot, `.gitattributes`, `.editorconfig`.
- Documentation : README refait (démo animée, captures, FAQ), version anglaise, `docs/ARCHITECTURE.md`.

## 0.3.0 — 2 décembre 2026
- L'outil s'appelle désormais **Sésame** (anciennement SansClé) : scripts `sesame.sh`, `sesame-gui.sh`, `windows/Sesame.bat`, partition `SESAME`, dossiers `/sesame` et `C:\ProgramData\Sesame`.

## 0.2.1 — 2 décembre 2026
- Nouvelle option **« Supprimer les images téléchargées »** (fenêtres, menus, `--supprimer-images` / `-SupprimerImages`), même sans installation préparée.
- Une image encore utilisée par une entrée GRUB (mode sans partition) est protégée.

## 0.2.0 — 2 décembre 2026
- **Interface graphique** : fenêtre Windows (WinForms, double-clic sur `Sesame.bat`) et fenêtre Linux (`sesame-gui.sh`, zenity).
- Moteur Windows séparé (`moteur.ps1`), partagé par la fenêtre et la version texte.
- Règles reprises de [hop](https://github.com/Arjun-Ingole/hop) (MIT) : `nopersistent` pour casper, chargeur signé copié sur la partition EFI, correctif pour l'installateur de Fedora, démarrage rapide de Windows désactivé puis rétabli.
- Retour en arrière automatique si une étape échoue (Windows).
- Téléchargement avec reprise et barre de progression.
- Ubuntu passe à 26.04 LTS.
- Linux : options non interactives (`--catalogue`, `--iso`, `--methode auto`, `--zone auto`, `--oui`, `--progression`).

## 0.1.0 — 2 décembre 2026
- Première version : scripts texte pour Windows et Linux.
