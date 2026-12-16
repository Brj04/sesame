# Contribuer à Sésame

Merci de votre intérêt ! Toutes les contributions sont les bienvenues, même petites.

## Façons d'aider sans coder

- **Tester** Sésame sur votre PC ou dans une machine virtuelle, puis dire ce qui a marché ou non (ticket « Signaler un problème ») : marque du PC, système de départ, système installé.
- **Améliorer la documentation** ou les messages affichés.
- **Traduire** l'interface.

## Préparer son environnement

```bash
git clone https://github.com/<votre-compte>/sesame.git
cd sesame
git checkout -b ma-modification
```

## Avant d'envoyer une modification

| Partie modifiée | Commande à lancer |
|---|---|
| Linux (`sesame.sh`, `sesame-gui.sh`) | `shellcheck -S warning sesame.sh sesame-gui.sh tests/test_sesame.sh` puis `bash tests/test_sesame.sh` |
| Windows (`windows/*.ps1`) | `Invoke-Pester ./tests` (Pester 5) et `Invoke-ScriptAnalyzer -Path windows -Recurse` |

Les mêmes vérifications tournent automatiquement sur GitHub (onglet **Actions**) à chaque *pull request*.

Testez ensuite **dans une machine virtuelle UEFI** (VirtualBox avec « Activer EFI », ou QEMU + OVMF) avant tout essai sur un vrai PC : Sésame modifie le démarrage et les partitions.

## Règles de code

- Code et messages **en français**, simples et compréhensibles par un débutant.
- Fichiers `.ps1` en **UTF-8 avec BOM** (sinon les accents s'affichent mal sous Windows PowerShell 5.1) ; fichiers `.sh` en UTF-8 sans BOM, fins de ligne LF ; fichiers `.bat` en CRLF.
- Toute opération qui modifie le disque doit pouvoir être **annulée** par « Nettoyer ».
- Ajoutez un test quand vous corrigez un bug ou ajoutez une fonction.

## Ajouter un système au catalogue

1. Ajoutez une ligne au catalogue dans `sesame.sh` **et** dans `windows/moteur.ps1` (nom, dossier officiel, fichier des sommes SHA-256, motif du nom de l'ISO).
2. Si son menu de démarrage cherche le support par étiquette ou UUID, ajoutez une règle dans `adapter_configs` (Linux) et `Adapter-Configs` (Windows), avec un test.
3. Indiquez dans le README s'il démarre avec Secure Boot.

## Code de conduite

En participant, vous acceptez le [code de conduite](CODE_OF_CONDUCT.md).
