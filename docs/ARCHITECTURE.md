# Architecture de Sésame

Ce document explique comment Sésame fonctionne et pourquoi il fait certains choix. Pour utiliser Sésame, le [README](../README.md) suffit.

## Vue d'ensemble

```
             ┌──────────────── Interface ────────────────┐
 Windows :   Sesame-GUI.ps1 (fenêtre)   sesame.ps1 (texte)
                      └────────── moteur.ps1 ─────────────┘
 Linux :     sesame-gui.sh (zenity) ──► sesame.sh (moteur + texte)
```

- **Windows** : `moteur.ps1` contient toutes les opérations, sans aucune interface. La fenêtre l'exécute dans un *runspace* séparé (la fenêtre ne se fige pas) et lit la progression dans une table partagée `$Sync`.
- **Linux** : `sesame.sh` est à la fois le moteur et la version texte. La fenêtre `sesame-gui.sh` tourne sans droits ; elle lit les zones libres via `--lister-zones` (lecture de `/sys`, sans root), puis lance le moteur avec `pkexec … --progression --oui`, dont les messages alimentent `zenity --progress`.

## Déroulement d'une installation

1. **Image** : téléchargement depuis le dossier officiel. La liste `SHA256SUMS` donne le nom exact de la dernière version et son empreinte, vérifiée avant usage. Le téléchargement reprend là où il s'est arrêté.
2. **Analyse** : l'image est montée en lecture seule pour reconnaître sa famille : `casper` (Ubuntu et dérivés), `live` (Debian, Kali), `arch`, `fedora` ou `windows`.
3. **Emplacement** (voir plus bas), puis **partition temporaire** `SESAME` en FAT32 : c'est le seul format que tout firmware UEFI sait démarrer.
4. **Copie** du contenu de l'ISO. Le fichier `install.wim` de Windows, souvent plus gros que 4 Go (limite du FAT32), est découpé en `install.swm` (DISM ou wimlib), que l'installateur de Windows accepte.
5. **Adaptation des menus** de démarrage copiés (voir plus bas).
6. **Démarrage unique** : une entrée UEFI est créée, ajoutée en *fin* de l'ordre de démarrage et programmée pour le **prochain démarrage seulement** (`bcdedit /set {fwbootmgr} bootsequence`, `efibootmgr --bootnext`). Sous Windows, elle n'est programmée qu'au clic sur « Redémarrer », pour qu'un redémarrage imprévu (mise à jour) ne lance pas l'installateur.

En cas d'échec (Windows), `Invoke-Installation` appelle `Invoke-Nettoyage` : la partition est supprimée, la place rendue, le démarrage rapide rétabli.

## Choix de l'emplacement

| Source | Note | Raison |
|---|:-:|---|
| Espace non alloué ≥ besoin | 300 | Aucune partition modifiée |
| Partition NTFS de données, réduction confortable | 200 | Windows n'est pas touché |
| `C:`, réduction confortable | 150 | Sans danger, mais moins de place pour Windows |
| Réduction possible mais serrée (moins de 10 Go ou 10 % de libre après) | 50 | Proposé, rarement recommandé |
| Impossible (trop petit, fichiers inamovibles) | 0 | Grisé, avec la raison |

Le besoin vaut la taille de l'ISO + 400 Mo, plus 64 Mo de marge d'alignement. Les disques USB, SD et virtuels sont exclus : ils pourraient être débranchés pendant l'installation. La partition réduite est mémorisée dans l'état (`LettreReduite`) pour lui rendre la place au nettoyage.

Sous Linux, les zones libres sont calculées à partir de `/sys/block/<disque>/<partition>/{start,size}` (secteurs de 512 octets), en gardant 1 Mio au début et à la fin du disque GPT.

## Adaptation des menus de démarrage

Règles reprises de [hop](https://github.com/Arjun-Ingole/hop) (MIT), qui les a établies par des tests sur de vrais PC :

- **casper (Ubuntu)** : ajout de `nopersistent`. Sinon casper crée une partition de persistance dans l'espace libre en fin de disque, et l'installateur n'a plus de place.
- **Fedora** : `root=live:LABEL=SESAME` (au lieu du label du CD) et suppression de `rd.live.check`. Des arguments `systemd.run` démontent aussi `/run/initramfs/live` au démarrage : sinon l'installateur refuse le disque qui contient la partition d'installation.
- **Arch** : `archisosearchuuid=…` devient `archisolabel=SESAME`.

## Chargeur sur la partition EFI

Certains firmwares ne démarrent que les fichiers situés sur la partition EFI du système. Pour les familles qui ont un chargeur signé (shim + GRUB : Ubuntu, Debian, Fedora), Sésame copie `EFI/BOOT/*.efi` dans `\EFI\sesame` sur la partition EFI, avec un petit `grub.cfg` qui cherche la partition par son étiquette :

```
search --no-floppy --label --set=root SESAME
set prefix=($root)/boot/grub        # boot/grub2 pour Fedora
configfile $prefix/grub.cfg
```

L'entrée de démarrage pointe alors vers `\EFI\sesame\BOOTX64.EFI`. Secure Boot reste satisfait, puisque ce sont les fichiers signés d'origine. Pour Windows et Arch, l'entrée pointe directement sur la partition `SESAME`.

## Mode sans partition (Linux)

Un fichier `/etc/grub.d/42_sesame_<image>` ajoute une entrée GRUB qui monte l'ISO en *loopback* et passe au noyau l'argument propre à chaque famille : `iso-scan/filename=` (casper, Fedora), `findiso=` (live) ou `img_dev=`/`img_loop=` (Arch). Ce mode est impossible si l'image se trouve sur un disque chiffré, que GRUB ne sait pas lire.

## État et nettoyage

| | Windows | Linux |
|---|---|---|
| État | `C:\ProgramData\Sesame\etat.json` | `/var/lib/sesame/etat` |
| Journal | `C:\ProgramData\Sesame\journal.txt` | `/var/log/sesame.log` |
| Images | `C:\ProgramData\Sesame\*.iso` | `/sesame/*.iso` |

Avant de supprimer une partition, Sésame vérifie son GUID (ou PARTUUID) **et** son étiquette `SESAME`. Une image encore utilisée par une entrée GRUB n'est jamais supprimée.

## Tests

- `tests/test_sesame.sh` : moteur Linux (catalogue, menus, entrée GRUB, zones libres sur un faux disque, protection des images).
- `tests/moteur.Tests.ps1` : moteur Windows avec Pester (syntaxe et BOM des scripts, catalogue, menus, choix de l'emplacement avec des disques simulés).

Les deux tournent sur GitHub Actions (Ubuntu et Windows) à chaque modification.
