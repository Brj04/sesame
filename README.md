<div align="center">

# 🔑 Sésame

**Installez Linux ou Windows sans clé USB, sans DVD, en quelques clics.**

*Sésame, ouvre-toi.*

[![Tests](https://github.com/Brj04/sesame/actions/workflows/tests.yml/badge.svg)](https://github.com/Brj04/sesame/actions/workflows/tests.yml)
[![Licence MIT](https://img.shields.io/badge/licence-MIT-green.svg)](LICENSE)
![Windows 10 | 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?logo=windows&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-UEFI-FCC624?logo=linux&logoColor=black)
![Statut : bêta](https://img.shields.io/badge/statut-b%C3%AAta-orange)

[Démarrage rapide](#-démarrage-rapide) · [Comment ça marche](#-comment-ça-marche-) · [Systèmes pris en charge](#-systèmes-pris-en-charge) · [FAQ](#-faq) · [Contribuer](CONTRIBUTING.md) · [English](README.en.md)

<img src="docs/demo.gif" alt="Démonstration de Sésame : choix du système, de l'emplacement, préparation puis redémarrage" width="720">

</div>

Sésame prépare l'installateur **directement sur votre disque dur**, puis redémarre le PC dessus **une seule fois**. Pas de clé à acheter ni à formater, pas de Rufus ni d'Etcher, pas de touche F12 à chercher.

## ✨ Fonctionnalités

- 🖱️ **Une fenêtre simple**, sous Windows (double-clic) comme sous Linux, et une version texte pour les habitués.
- ⬇️ **12 systèmes téléchargés automatiquement** depuis leurs sites officiels (Ubuntu, Linux Mint, Kubuntu, Xubuntu, Fedora, Debian, Rocky Linux, AlmaLinux, Kali, Parrot, Arch…), **vérifiés par SHA-256**, avec reprise si la connexion coupe. **Windows 11 et 10** depuis la page officielle de Microsoft, ou votre propre fichier ISO (Red Hat, Zorin OS…).
- 📍 **Vous choisissez où mettre l'installateur**, et Sésame vous **recommande** le meilleur emplacement en expliquant pourquoi. Aucune donnée n'est jamais effacée.
- 🪄 **Mode « sans partition »** sous Linux : GRUB démarre directement le fichier ISO.
- 🛟 **Sûr** : retour en arrière automatique en cas d'échec, BitLocker et démarrage rapide gérés, bouton **« Nettoyer »** pour tout retirer.
- 🧪 **Testé automatiquement** à chaque modification, sous Linux et sous Windows.

> **Statut : bêta.** Sésame fonctionne en simulation et sur les premières machines de test. Testez d'abord dans une machine virtuelle, et [racontez-nous](https://github.com/Brj04/sesame/issues/new/choose) comment ça s'est passé sur votre PC !

## 🖼️ Aperçu

| Choix du système | Choix de l'emplacement (avec recommandation) |
|---|---|
| ![Écran d'accueil](docs/capture-accueil.png) | ![Choix de l'emplacement](docs/capture-emplacement.png) |
| **Récapitulatif avant de commencer** | **Tout est prêt** |
| ![Récapitulatif](docs/capture-recapitulatif.png) | ![Prêt à redémarrer](docs/capture-pret.png) |

## ⚡ Démarrage rapide

### Depuis Windows

1. Téléchargez le projet (**Code → Download ZIP**, ou la dernière [version publiée](https://github.com/Brj04/sesame/releases)) et **décompressez-le complètement** (clic droit → *Extraire tout*). Ne lancez pas Sésame depuis l'intérieur du ZIP : les autres fichiers n'y sont pas accessibles et rien ne s'ouvrira.
2. Ouvrez le dossier `windows` et **double-cliquez sur `Sesame.bat`**. Acceptez la demande d'administrateur.
3. Choisissez un système → un emplacement → vérifiez le récapitulatif → **Préparer l'installation** → **Redémarrer maintenant**.

> 💡 La fenêtre de Sésame apparaît au bout de quelques secondes ; la petite fenêtre noire qui se ferme tout de suite est normale.

**Depuis un terminal** (PowerShell ou Invite de commandes), dans le dossier `windows` :

```powershell
cd "C:\chemin\vers\sesame\windows"   # entre guillemets si le chemin contient une espace
.\Sesame.bat                            # fenêtre graphique
.\Sesame-Terminal.bat                   # version texte
.\Sesame-Terminal.bat -Simulation       # tout vérifier sans rien modifier
```

Si le dossier est dans OneDrive, faites un clic droit dessus → **« Toujours conserver sur cet appareil »** avant de lancer Sésame. En cas de problème, voir [Dépannage sous Windows](#-dépannage-sous-windows).

### Depuis Linux

```bash
git clone https://github.com/Brj04/sesame.git
cd sesame
./sesame-gui.sh                        # fenêtre graphique (demande votre mot de passe)
./sesame-gui.sh --installer-raccourci  # ajoute « Sésame » au menu des applications
sudo ./sesame.sh                       # version texte
sudo ./sesame.sh --simulation          # tout vérifier sans rien modifier
```

Outils nécessaires (Sésame vous le dit s'il en manque un) :

```bash
sudo pacman -Syu --needed zenity curl parted dosfstools rsync efibootmgr wimlib   # Arch
sudo apt install zenity curl parted dosfstools rsync efibootmgr wimtools          # Ubuntu / Debian
```

## 🧠 Comment ça marche ?

Une clé USB n'est qu'un support qui contient l'installateur. Sésame met ce même installateur **sur votre disque** :

| Méthode | Quand | Ce qui se passe |
|---|---|---|
| **Partition temporaire** (Windows et Linux) | Pour tout système, y compris Windows | Une petite partition `SESAME` (taille de l'ISO + 0,4 Go) est créée à l'emplacement **que vous choisissez**. Le contenu de l'ISO y est copié, puis une entrée de démarrage UEFI « une seule fois » est ajoutée. |
| **Sans partition** (Linux) | Distribution Linux, depuis un Linux qui utilise GRUB | Le fichier ISO reste un simple fichier ; GRUB démarre directement dessus. Aucune partition n'est touchée. |

```
 Votre PC ──► Sésame ──► [ISO officiel, vérifié SHA-256]
                               │
               ┌───────────────┴───────────────┐
      Partition SESAME (temporaire)     Entrée GRUB → fichier ISO
               │                               │
               └──────► Redémarrage unique ◄───┘
                               │
                   Installateur Linux / Windows
```

Au redémarrage suivant, le PC revient à son démarrage habituel. Plus de détails techniques : [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

### 📍 Choisir l'emplacement

Sésame liste les endroits possibles et **recommande** le meilleur :

| Emplacement | Recommandation | Pourquoi |
|---|:-:|---|
| Espace libre (non alloué) sur un disque interne | ⭐⭐⭐ | Aucune partition existante n'est modifiée |
| Réduire une partition de données (`D:`…) avec beaucoup de place | ⭐⭐ | La partition de Windows n'est pas touchée |
| Réduire `C:` (Windows) | ⭐ | Sans danger, mais Windows aura moins de place |
| Partition presque pleine, disque USB | ✖️ | Proposé grisé, avec la raison |

Sésame **n'efface jamais** une partition : il utilise de l'espace libre ou réduit une partition NTFS avec les outils de Windows. Sous Linux, seules les zones libres sont proposées (une partition Linux montée ne peut pas être réduite).

## 💿 Systèmes pris en charge

| Système | Catalogue | Partition temporaire | Sans partition (GRUB) | Secure Boot |
|---|:-:|:-:|:-:|:-:|
| Ubuntu 26.04 LTS | ✅ | ✅ | ✅ | ✅ |
| Linux Mint (Cinnamon) ¹ | ✅ | ✅ | ✅ | ✅ |
| Kubuntu 26.04 LTS (KDE Plasma) | ✅ | ✅ | ✅ | ✅ |
| Xubuntu 26.04 LTS (léger) | ✅ | ✅ | ✅ | ✅ |
| Fedora Workstation 45 | ✅ | ✅ | 🧪 | ✅ |
| Debian Live (GNOME ou KDE Plasma) | ✅ | ✅ | ✅ | ✅ |
| Rocky Linux 10, AlmaLinux 10 (compatibles Red Hat) ³ | ✅ | ✅ | 🧪 | ✅ |
| Red Hat Enterprise Linux | ISO à fournir ⁴ | 🧪 | — | ✅ |
| Kali Linux Live | ✅ | ✅ | ✅ | à désactiver |
| Parrot OS (Home) | ✅ | ✅ | ✅ | à désactiver |
| Arch Linux | ✅ | 🧪 | ✅ | à désactiver |
| Windows 11, Windows 10 | page officielle ² | ✅ | — | ✅ |
| Zorin OS, Pop!_OS, elementary OS… | ISO à fournir | ✅ | ✅ | selon le système |

✅ fonctionne · 🧪 expérimental

1. Choisissez « Autre chose » à l'étape du partitionnement (voir la FAQ).
2. Microsoft crée des liens de téléchargement temporaires : Sésame ouvre la page officielle, vous téléchargez l'ISO, puis vous le choisissez. **Windows 10 ne reçoit plus de mises à jour de sécurité** : préférez Windows 11 si votre PC le permet.
3. Version Live avec bureau GNOME. Rocky Linux 10 et AlmaLinux 10 demandent un processeur récent (x86-64-v3, environ 2013 et après).
4. Red Hat demande un compte gratuit « Red Hat Developer » pour télécharger l'ISO. Sésame prend en charge l'ISO DVD de RHEL (et de Rocky ou AlmaLinux) avec l'option « Un fichier ISO sur ce PC ».

**Prérequis** : un PC qui démarre en **UEFI** (presque tous depuis 2012) avec un disque **GPT**, et environ la taille de l'ISO + 1 Go de place.

Sésame doit tourner **directement sur le PC** : il ne fonctionne pas dans WSL (Linux sous Windows) ni dans une machine virtuelle qui démarre en BIOS classique, car il lui faut accéder au vrai démarrage UEFI (il s'arrête alors avec le message « Ce mode nécessite un PC qui démarre en UEFI »).

## 🧹 Nettoyer et libérer la place

- **Nettoyer** (après l'installation) retire l'entrée de démarrage et la partition `SESAME`, puis rend la place à la partition qui avait été réduite.
- **Supprimer les images téléchargées** efface les ISO (6 à 8 Go chacune) gardées pour ne pas les retélécharger.

Les deux sont dans la fenêtre, dans le menu texte, ou en options : `--nettoyer`, `--supprimer-images` (Windows : `-Nettoyer`, `-SupprimerImages`).

## ❓ FAQ

<details>
<summary><b>Puis-je perdre mes données ?</b></summary>

Sésame ne supprime jamais de fichiers ni de partition existante. Mais pendant l'installation, c'est **vous** qui choisissez où installer le nouveau système : lisez bien les écrans, et **sauvegardez vos fichiers importants** avant, comme pour toute installation.
</details>

<details>
<summary><b>Le PC redémarre sur Windows sans lancer l'installateur.</b></summary>

Certains firmwares ignorent le « démarrage unique ». Ouvrez le menu de démarrage (F12, F11, F8 ou Échap selon la marque) et choisissez **« Sesame - … »**. En mode GRUB, choisissez l'entrée dans le menu (maintenez **Maj** si le menu est caché).
</details>

<details>
<summary><b>« Violation de sécurité » ou « Secure Boot ».</b></summary>

Ubuntu, Debian, Fedora et Windows démarrent avec Secure Boot. Pour Arch, Kali et les ISO non signés, désactivez *Secure Boot* dans le BIOS/UEFI : la fenêtre Windows propose un bouton pour y aller directement.
</details>

<details>
<summary><b>J'ai BitLocker.</b></summary>

Sésame le suspend automatiquement pour 2 redémarrages. Gardez quand même votre clé de récupération à portée de main.
</details>

<details>
<summary><b>Linux Mint ou Zorin OS ne proposent pas « Installer à côté de Windows ».</b></summary>

Leur installateur refuse parfois de partitionner le disque d'où il démarre. Choisissez « Autre chose » et installez dans l'espace libre.
</details>

<details>
<summary><b>Et Windows 7 ?</b></summary>

Il n'est pas proposé, pour trois raisons :
- Microsoft ne le distribue plus.
- Il ne reçoit plus aucune mise à jour de sécurité depuis 2020 : un PC sous Windows 7 connecté à Internet est très exposé.
- Son ISO ne sait pas démarrer seul sur un PC UEFI moderne. Sésame le refuse, avec un message explicatif.

Pour un vieux logiciel qui n'existe que pour Windows 7, utilisez plutôt une machine virtuelle (VirtualBox).
</details>

<details>
<summary><b>« Le fichier filesystem.squashfs dépasse 4 Go » (Kali, Parrot Security…)</b></summary>

Certaines grosses images contiennent un fichier de plus de 4 Go, trop gros pour la partition temporaire (format FAT32). Sous Linux, utilisez le mode **« Sans partition »**. Ou choisissez une édition plus légère (Parrot **Home**, puis installez les outils avec `sudo apt install parrot-tools-full`).
</details>

<details>
<summary><b>Quelle différence avec Ventoy, Rufus ou hop ?</b></summary>

Rufus et Ventoy préparent une **clé USB**. [hop](https://github.com/Arjun-Ingole/hop) installe Linux à côté de Windows sans clé, depuis Windows. Sésame fonctionne **depuis Windows et depuis Linux**, installe **Linux ou Windows**, propose un mode **sans partition** sous Linux et vous laisse **choisir l'emplacement**.
</details>

## 🛠️ Dépannage sous Windows

<details>
<summary><b>Je double-clique sur <code>Sesame.bat</code> et rien ne s'ouvre.</b></summary>

- Vérifiez que le ZIP est bien **extrait** (voir plus haut) et que le dossier `windows` contient `moteur.ps1` et `Sesame-GUI.ps1`.
- Acceptez la fenêtre « Contrôle de compte d'utilisateur » (droits administrateur).
- Essayez `Sesame-Terminal.bat` : la version texte affiche ses messages et ses erreurs.
- Si Sésame a démarré puis échoué, le détail est dans `C:\ProgramData\Sesame\journal.txt` : joignez-le à votre [ticket](https://github.com/Brj04/sesame/issues/new/choose).
</details>

<details>
<summary><b>« Un problème est survenu… Les modifications ont été annulées. »</b></summary>

Sésame a rencontré une erreur et a **tout remis comme avant** : votre PC n'est pas modifié. Copiez le message affiché (ou `journal.txt`) dans un [ticket](https://github.com/Brj04/sesame/issues/new/choose) pour que nous puissions corriger.
</details>

<details>
<summary><b>Sésame refuse de démarrer sous WSL ou en machine virtuelle.</b></summary>

C'est voulu : Sésame modifie le démarrage UEFI du PC réel. Sous Windows, utilisez le dossier `windows` (pas `sesame.sh`). Pour tester sans risque, utilisez une machine virtuelle **en mode UEFI**, ou l'option `-Simulation`.
</details>

## 🗂️ Structure du projet

```
sesame/
├── sesame.sh               # Linux : moteur + version texte (Bash)
├── sesame-gui.sh           # Linux : fenêtre graphique (zenity + pkexec)
├── windows/
│   ├── Sesame.bat          # Windows : double-clic → fenêtre graphique
│   ├── Sesame-GUI.ps1      # Windows : fenêtre (WinForms, inclus dans Windows)
│   ├── Sesame-Terminal.bat # Windows : version texte
│   ├── sesame.ps1
│   └── moteur.ps1          # Windows : moteur partagé, sans interface
├── tests/                  # tests automatiques (Bash et Pester)
├── docs/                   # architecture, captures, démo
└── .github/                # intégration continue, modèles de tickets
```

Journaux : `C:\ProgramData\Sesame\journal.txt` (Windows) et `/var/log/sesame.log` (Linux).

## 🛣️ Feuille de route

- [x] Interface graphique (Windows et Linux)
- [x] Choix de l'emplacement, avec recommandation
- [x] Tests automatiques (Linux et Windows)
- [ ] Fichier `.exe` unique et signé pour Windows
- [ ] « Faire de la place » quand Windows refuse de réduire une partition
- [x] Plus de systèmes dans le catalogue (Linux Mint, Kubuntu, Xubuntu, Fedora, Debian KDE)
- [ ] Mise à jour automatique du catalogue à chaque nouvelle version des systèmes
- [ ] Mode « sans partition » depuis Windows
- [ ] Interface en anglais

## 🤝 Contribuer

Testeurs, traducteurs et développeurs sont les bienvenus : lisez le [guide de contribution](CONTRIBUTING.md). Le plus utile aujourd'hui : **tester Sésame sur votre PC** et [nous dire ce qui s'est passé](https://github.com/Brj04/sesame/issues/new/choose). Faille de sécurité : voir [SECURITY.md](SECURITY.md).

## 🙏 Remerciements

Sésame s'inspire de **[hop](https://github.com/Arjun-Ingole/hop)** d'Arjun Ingole (licence MIT). Sa documentation, fondée sur de vrais tests, a apporté plusieurs règles reprises ici : `nopersistent` pour Ubuntu, le chargeur copié sur la partition EFI, le correctif Fedora et la gestion du démarrage rapide.

## 📜 Licence

[MIT](LICENSE) © 2026 Bassolé René Junior

> ⚠️ Logiciel fourni « tel quel », sans garantie. Modifier le démarrage et les partitions d'un PC comporte toujours un risque : sauvegardez vos données.