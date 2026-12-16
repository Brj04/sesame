#!/usr/bin/env bash
# =============================================================================
#  Sésame — Installer Linux ou Windows SANS clé USB (version pour Linux)
#  https://github.com/Brj04/sesame  —  Licence MIT
#
#  Utilisation :   sudo ./sesame.sh            (menu interactif)
#                  ./sesame-gui.sh             (fenêtre graphique)
#                  sudo ./sesame.sh --aide     (toutes les options)
#
#  Plusieurs idées viennent de hop (MIT, © 2026 Arjun Ingole) :
#  https://github.com/Arjun-Ingole/hop — « nopersistent » pour casper,
#  chargeur copié sur la partition EFI, correctif pour l'installateur de Fedora.
# =============================================================================
set -euo pipefail

VERSION="0.6.0"
ETIQUETTE="SESAME"                 # nom de la partition créée (mode partition)
DOSSIER_ISO="/sesame"              # où sont rangées les images téléchargées
FICHIER_ETAT="/var/lib/sesame/etat"
DOSSIER_GRUB_D="${SESAME_GRUB_D:-/etc/grub.d}"   # modifiable pour les tests automatiques
JOURNAL="/var/log/sesame.log"
RACINE_SYS="${SESAME_RACINE_SYS:-/sys}"   # modifiable pour les tests automatiques
SIMULATION=0
OUI=0                 # --oui : répond oui aux confirmations (utilisé par l'interface graphique)
PROGRESSION=0         # --progression : messages au format de « zenity --progress »
SUPPRIMER_ISO=0
OPT_CATALOGUE=""; OPT_ISO=""; OPT_METHODE=""; OPT_ZONE=""; OPT_SOURCE=""; OPT_MIO=0
MONTAGE_ISO=""
MONTAGE_PART=""

# Nom | adresse du dossier | fichier des sommes SHA-256 | motif du nom de l'ISO
# (même ordre que dans windows/moteur.ps1 et que les remarques de sesame-gui.sh)
CATALOGUE=(
  "Ubuntu 26.04 LTS|https://releases.ubuntu.com/26.04/|SHA256SUMS|ubuntu-[0-9.]+-desktop-amd64\.iso"
  "Linux Mint (Cinnamon)|https://mirrors.kernel.org/linuxmint/stable/22.3/|sha256sum.txt|linuxmint-[0-9.]+-cinnamon-64bit\.iso"
  "Kubuntu 26.04 LTS (KDE Plasma)|https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/|SHA256SUMS|kubuntu-[0-9.]+-desktop-amd64\.iso"
  "Xubuntu 26.04 LTS (léger)|https://cdimage.ubuntu.com/xubuntu/releases/26.04/release/|SHA256SUMS|xubuntu-[0-9.]+-desktop-amd64\.iso"
  "Fedora Workstation 45|https://download.fedoraproject.org/pub/fedora/linux/releases/45/Workstation/x86_64/iso/|Fedora-Workstation-45-1.4-x86_64-CHECKSUM|Fedora-Workstation-Live-[0-9]+-[0-9.]+\.x86_64\.iso"
  "Debian Live (GNOME)|https://cdimage.debian.org/debian-cd/current-live/amd64/iso-hybrid/|SHA256SUMS|debian-live-[0-9.]+-amd64-gnome\.iso"
  "Debian Live (KDE Plasma)|https://cdimage.debian.org/debian-cd/current-live/amd64/iso-hybrid/|SHA256SUMS|debian-live-[0-9.]+-amd64-kde\.iso"
  "Rocky Linux 10 (compatible Red Hat)|https://download.rockylinux.org/pub/rocky/10/live/x86_64/|CHECKSUM|Rocky-10\.[0-9]+-Workstation-x86_64-[0-9.]+\.iso"
  "AlmaLinux 10 (compatible Red Hat)|https://repo.almalinux.org/almalinux/10/live/x86_64/|CHECKSUM|AlmaLinux-10\.[0-9]+-x86_64-Live-GNOME\.iso"
  "Kali Linux Live|https://cdimage.kali.org/current/|SHA256SUMS|kali-linux-[0-9a-z.]+-live-amd64\.iso"
  "Parrot OS (Home)|https://deb.parrot.sh/parrot/iso/7.4/|signed-hashes.txt|Parrot-home-[0-9.]+_amd64\.iso"
  "Arch Linux|https://geo.mirror.pkgbuild.com/iso/latest/|sha256sums.txt|archlinux-[0-9.]+-x86_64\.iso"
  # Microsoft crée des liens temporaires : Sésame ouvre la page officielle, puis on choisit le fichier téléchargé.
  "Windows 11|https://www.microsoft.com/fr-fr/software-download/windows11|guide|"
  "Windows 10|https://www.microsoft.com/fr-fr/software-download/windows10ISO|guide|"
)

# Fedora : son installateur refuse le disque qui porte /run/initramfs/live ; systemd le démonte
# au démarrage, uniquement par arguments du noyau (repris de hop).
LIBERATION_FEDORA='"systemd.run=/usr/bin/umount -l /run/initramfs/live" systemd.run_success_action=none systemd.run_failure_action=none systemd.unit=graphical.target systemd.wants=kernel-command-line.service'

# ----------------------------------------------------------------- affichage --
if [[ -t 1 ]]; then R=$'\e[31m'; V=$'\e[32m'; J=$'\e[33m'; C=$'\e[36m'; G=$'\e[1m'; N=$'\e[0m'
else R=""; V=""; J=""; C=""; G=""; N=""; fi
info() {
  if (( PROGRESSION )); then printf '# %s\n' "$*" >&4; echo "==> $*"
  else printf '%s==>%s %s\n' "$V$G" "$N" "$*"; fi
}
avert()  { printf '%s[!]%s %s\n' "$J$G" "$N" "$*" >&2; }
erreur() {
  if (( PROGRESSION )); then printf '# ERREUR : %s\n' "$(tr '\n' ' ' <<<"$*" | tr -s ' ')" >&4; fi
  printf '%s[x]%s %s\n' "$R$G" "$N" "$*" >&2; exit 1
}
pourcent() { if (( PROGRESSION )); then echo "$1" >&4; fi; return 0; }
confirmer() { (( OUI )) && return 0; local r; read -rp "$1 [o/N] " r; [[ $r =~ ^[oOyY]$ ]]; }

# Affiche un menu numéroté (sur stderr) et renvoie le numéro choisi (sur stdout).
choisir() {
  local titre=$1; shift
  local i=1 o c
  printf '\n%s%s%s\n' "$C$G" "$titre" "$N" >&2
  for o in "$@"; do printf '  %d) %s\n' "$i" "$o" >&2; i=$((i + 1)); done
  while true; do
    read -rp "Votre choix : " c
    if [[ $c =~ ^[0-9]+$ ]] && (( c >= 1 && c <= $# )); then echo "$c"; return; fi
    avert "Choix invalide."
  done
}

nettoyer_montages() {
  [[ -n $MONTAGE_PART ]] && { umount "$MONTAGE_PART" 2>/dev/null || true; rmdir "$MONTAGE_PART" 2>/dev/null || true; }
  [[ -n $MONTAGE_ISO ]]  && { umount "$MONTAGE_ISO" 2>/dev/null || true;  rmdir "$MONTAGE_ISO" 2>/dev/null || true; }
  return 0
}
trap nettoyer_montages EXIT

verifier_prerequis() {
  local manquants=() c
  for c in "$@"; do command -v "$c" >/dev/null 2>&1 || manquants+=("$c"); done
  (( ${#manquants[@]} == 0 )) && return 0
  local paquets=()
  for c in "${manquants[@]}"; do
    case $c in
      mkfs.fat) paquets+=(dosfstools) ;;
      wimlib-imagex) paquets+=("wimlib (Arch) / wimtools (Debian, Ubuntu)") ;;
      *) paquets+=("$c") ;;
    esac
  done
  erreur "Outils manquants : ${manquants[*]}
    Installez-les, par exemple :
      Arch   : sudo pacman -S ${paquets[*]}
      Ubuntu : sudo apt install ${paquets[*]}
      Fedora : sudo dnf install ${paquets[*]}"
}

premier_existant() { local f; for f in "$@"; do [[ -e $f ]] && { echo "$f"; return 0; }; done; return 1; }

# ------------------------------------------------------- obtention de l'ISO --
# Entrée « guidée » (Windows) : pas de téléchargement automatique, on ouvre la page officielle.
est_guide() { local _n _b s _m; IFS='|' read -r _n _b s _m <<<"$1"; [[ $s == guide ]]; }
page_guide() { local _n b _r; IFS='|' read -r _n b _r <<<"$1"; echo "$b"; }

# Trouve la dernière image d'une ligne du catalogue. Sortie : fichier|sha256|adresse
resoudre_catalogue() {
  local nom base sommes motif liste ligne
  IFS='|' read -r nom base sommes motif <<<"$1"
  liste=$(curl -fsSL "$base$sommes") || erreur "Impossible de joindre $base (connexion Internet ?)"
  # Deux formats : « empreinte  fichier » (GNU) et « SHA256 (fichier) = empreinte » (BSD, Fedora).
  # Plusieurs versions possibles : on garde la plus récente (tri par numéro de version).
  # Seules les empreintes SHA-256 (64 caractères) comptent : certains fichiers mêlent MD5 et SHA-512 (Parrot).
  ligne=$(awk '$1 == "SHA256" && $3 == "=" { f = $2; gsub(/[()]/, "", f); print $4 " " f; next }
               { f = $2; sub(/^\*/, "", f); print $1 " " f }' <<<"$liste" \
          | grep -E "^[0-9a-fA-F]{64} ${motif}\$" | sort -k2,2V | tail -n1 || true)
  [[ -n $ligne ]] || erreur "Image introuvable dans $base$sommes"
  echo "${ligne#* }|${ligne%% *}|$base${ligne#* }"
}

telecharger() {
  local nom base infos hash fichier url taille libre
  IFS='|' read -r nom base _ <<<"$1"
  info "Recherche de la dernière version de $nom..."
  infos=$(resoudre_catalogue "$1") || exit 1
  IFS='|' read -r fichier hash url <<<"$infos"
  mkdir -p "$DOSSIER_ISO"
  ISO="$DOSSIER_ISO/$fichier"; NOM_OS=$nom

  if [[ -f $ISO ]] && echo "$hash  $ISO" | sha256sum -c --status - 2>/dev/null; then
    info "Image déjà téléchargée et vérifiée : $ISO"; return
  fi
  taille=$(taille_distante "$url")
  libre=$(df --output=avail -B1 "$DOSSIER_ISO" | tail -n1)
  (( taille == 0 || libre > taille )) || erreur "Pas assez d'espace dans $DOSSIER_ISO (il faut $((taille / 1024 / 1024)) Mio)."

  info "Téléchargement de $fichier ($((taille / 1024 / 1024)) Mio)..."
  if (( PROGRESSION )); then
    # on traduit la barre de curl en messages « # Téléchargement : 42 % » pour la fenêtre
    curl -fL -C - --progress-bar -o "$ISO" "$url" 2>&1 >/dev/null | stdbuf -oL tr '\r' '\n' \
      | awk -v f="$fichier" 'match($0, /[0-9]+\.[0-9]%/) { p = int(substr($0, RSTART, RLENGTH - 2))
          if (p != dernier) { print "# Téléchargement de " f " : " p " %"; fflush(); dernier = p } }' >&4 \
      || erreur "Échec du téléchargement (relancez : il reprendra où il s'est arrêté)."
  else
    curl -fL -C - --progress-bar -o "$ISO" "$url" || erreur "Échec du téléchargement (relancez : il reprendra où il s'est arrêté)."
  fi
  info "Vérification de l'intégrité (SHA-256)..."
  echo "$hash  $ISO" | sha256sum -c --status - || { rm -f "$ISO"; erreur "Fichier corrompu, relancez Sésame."; }
}

obtenir_iso() {
  local noms=() l c p maison
  if [[ -n $OPT_CATALOGUE ]]; then
    [[ $OPT_CATALOGUE =~ ^[0-9]+$ ]] && (( OPT_CATALOGUE >= 1 && OPT_CATALOGUE <= ${#CATALOGUE[@]} )) || erreur "Numéro de catalogue invalide : $OPT_CATALOGUE"
    est_guide "${CATALOGUE[OPT_CATALOGUE-1]}" && erreur "${CATALOGUE[OPT_CATALOGUE-1]%%|*} ne peut pas être téléchargé automatiquement : téléchargez l'ISO sur $(page_guide "${CATALOGUE[OPT_CATALOGUE-1]}") puis utilisez --iso FICHIER."
    telecharger "${CATALOGUE[OPT_CATALOGUE-1]}"; return
  fi
  if [[ -n $OPT_ISO ]]; then
    p=$OPT_ISO
  else
    for l in "${CATALOGUE[@]}"; do noms+=("${l%%|*}"); done
    noms+=("J'ai déjà un fichier ISO (Red Hat, Zorin OS, Pop!_OS...)")
    c=$(choisir "Quel système voulez-vous installer ?" "${noms[@]}")
    if (( c <= ${#CATALOGUE[@]} )) && ! est_guide "${CATALOGUE[c-1]}"; then telecharger "${CATALOGUE[c-1]}"; return; fi
    if (( c <= ${#CATALOGUE[@]} )); then
      echo "  1. Ouvrez cette page officielle dans votre navigateur : $(page_guide "${CATALOGUE[c-1]}")"
      echo "  2. Téléchargez l'image ISO (choisissez votre langue, puis « 64 bits »)."
      echo "  3. Indiquez ci-dessous le fichier téléchargé."
    fi
    read -rep "Chemin du fichier ISO (vous pouvez le glisser-déposer ici) : " p
  fi
  p=${p%"${p##*[![:space:]]}"}; p=${p#\'}; p=${p%\'}; p=${p#\"}; p=${p%\"}
  # shellcheck disable=SC2088  # on compare bien le texte « ~/ » tapé par l'utilisateur
  if [[ $p == "~/"* ]]; then
    maison=$(getent passwd "${SUDO_USER:-root}" | cut -d: -f6)
    p="$maison/${p#"~/"}"
  fi
  [[ -f $p ]] || erreur "Fichier introuvable : $p"
  ISO=$(realpath "$p")
  NOM_OS=$(basename "$ISO" .iso | tr -d "'\"")
}

# ------------------------------------------------------ analyse de l'image --
monter_iso() {
  MONTAGE_ISO=$(mktemp -d /tmp/sesame-iso.XXXXXX)
  mount -o loop,ro "$ISO" "$MONTAGE_ISO" 2>/dev/null || erreur "Impossible d'ouvrir l'image $ISO (fichier ISO valide ?)"
}

detecter_famille() {
  local m=$MONTAGE_ISO
  if   compgen -G "$m/sources/install.*" >/dev/null || [[ -e $m/sources/boot.wim ]]; then FAMILLE=windows
  elif [[ -d $m/casper ]];        then FAMILLE=casper    # Ubuntu, Linux Mint, Pop!_OS...
  elif [[ -d $m/live ]];          then FAMILLE=live      # Debian, Kali...
  elif [[ -d $m/arch ]];          then FAMILLE=arch      # Arch Linux
  elif [[ -d $m/images/pxeboot && -e $m/LiveOS/squashfs.img ]]; then FAMILLE=fedora   # Fedora, Rocky, AlmaLinux (live)
  elif [[ -d $m/images/pxeboot ]]; then FAMILLE=rhel     # Red Hat, Rocky, AlmaLinux (DVD, installateur Anaconda)
  else FAMILLE=inconnue; fi
}

# Le mode « sans partition » demande GRUB et un disque lisible par GRUB (pas chiffré).
raison_boucle_impossible() {
  local source
  case $FAMILLE in casper|live|arch|fedora) ;; windows) echo "Windows ne peut pas démarrer depuis un fichier ISO"; return ;;
    rhel) echo "l'installateur de Red Hat (Anaconda) ne démarre pas depuis un fichier ISO"; return ;;
    *) echo "cette distribution n'est pas reconnue pour ce mode"; return ;; esac
  command -v grub-mkconfig >/dev/null 2>&1 || command -v grub2-mkconfig >/dev/null 2>&1 || { echo "GRUB n'est pas installé"; return; }
  [[ -d $DOSSIER_GRUB_D ]] || { echo "GRUB n'est pas configuré ($DOSSIER_GRUB_D absent)"; return; }
  premier_existant /boot/grub/grub.cfg /boot/grub2/grub.cfg >/dev/null || { echo "GRUB ne semble pas être votre chargeur de démarrage"; return; }
  source=$(findmnt -no SOURCE -T "$ISO"); source=${source%%\[*}
  if lsblk -nso TYPE "$source" 2>/dev/null | grep -q crypt; then echo "l'image est sur un disque chiffré, illisible par GRUB"; return; fi
  return 0
}

# --------------------------------------------- mode 1 : GRUB + fichier ISO --
mode_boucle() {
  local m=$MONTAGE_ISO uuid fs module rel k i params etiq slug fichier_grub gr
  uuid=$(findmnt -no UUID -T "$ISO")
  fs=$(findmnt -no FSTYPE -T "$ISO")
  case $fs in ext2|ext3|ext4) module=ext2 ;; *) module=$fs ;; esac
  rel=$(grub-mkrelpath "$ISO" 2>/dev/null || grub2-mkrelpath "$ISO")

  case $FAMILLE in
    casper) k=$(premier_existant "$m"/casper/vmlinuz*) && i=$(premier_existant "$m"/casper/initrd*) || erreur "Noyau introuvable dans l'image."
            # nopersistent : sinon casper crée une partition dans l'espace libre en fin de disque (voir hop)
            params='boot=casper iso-scan/filename=$isofile nopersistent quiet splash' ;;
    live)   k=$(premier_existant "$m"/live/vmlinuz*) && i=$(premier_existant "$m"/live/initrd*) || erreur "Noyau introuvable dans l'image."
            params='boot=live components findiso=$isofile quiet splash' ;;
    arch)   k=$m/arch/boot/x86_64/vmlinuz-linux; i=$m/arch/boot/x86_64/initramfs-linux.img
            params="img_dev=/dev/disk/by-uuid/$uuid"' img_loop=$isofile earlymodules=loop' ;;
    fedora) k=$m/images/pxeboot/vmlinuz; i=$m/images/pxeboot/initrd.img
            etiq=$(blkid -o value -s LABEL "$ISO"); etiq=${etiq// /\\x20}
            params="root=live:CDLABEL=$etiq"' iso-scan/filename=$isofile rd.live.image quiet' ;;
  esac

  slug=$(basename "$ISO" .iso | tr -c 'A-Za-z0-9\n' '_')
  fichier_grub="$DOSSIER_GRUB_D/42_sesame_$slug"
  TITRE="Sesame - $NOM_OS"

  info "Ajout de l'entrée « $TITRE » au menu GRUB..."
  cat >"$fichier_grub" <<EOF
#!/bin/sh
exec tail -n +3 \$0
# Ajouté par Sésame. Pour retirer cette entrée : sudo ./sesame.sh --nettoyer
menuentry '$TITRE' {
    insmod part_gpt
    insmod part_msdos
    insmod $module
    insmod loopback
    insmod iso9660
    search --no-floppy --fs-uuid --set=root $uuid
    set isofile='$rel'
    loopback loop \$isofile
    linux (loop)${k#"$m"} $params
    initrd (loop)${i#"$m"}
}
EOF
  chmod +x "$fichier_grub"
  mkdir -p "$(dirname "$FICHIER_ETAT")"
  echo "boucle|$fichier_grub|$ISO|$TITRE" >>"$FICHIER_ETAT"
  regenerer_grub

  gr=$(command -v grub-reboot || command -v grub2-reboot || true)
  if [[ -n $gr ]] && grep -qE '^GRUB_DEFAULT=["]?saved' /etc/default/grub 2>/dev/null; then
    "$gr" "$TITRE" && info "Au prochain démarrage, « $TITRE » sera lancé automatiquement (une seule fois)."
  else
    info "Au prochain démarrage, choisissez « $TITRE » dans le menu GRUB."
    if grep -qE '^GRUB_TIMEOUT_STYLE=["]?hidden|^GRUB_TIMEOUT=["]?0["]?$' /etc/default/grub 2>/dev/null; then
      avert "Votre menu GRUB est caché : maintenez Maj (ou appuyez sur Échap) au démarrage pour l'afficher."
    fi
  fi
}

regenerer_grub() {
  local cfg
  info "Mise à jour de GRUB..."
  if command -v update-grub >/dev/null 2>&1; then update-grub
  else
    cfg=$(premier_existant /boot/grub/grub.cfg /boot/grub2/grub.cfg)
    if command -v grub-mkconfig >/dev/null 2>&1; then grub-mkconfig -o "$cfg"; else grub2-mkconfig -o "$cfg"; fi
  fi
}

# ------------------------------------ mode 2 : partition dédiée + UEFI ------
# Zones non allouées (au moins 1 Gio) des disques GPT internes, lues dans /sys : pas besoin d'être root,
# donc la fenêtre peut les afficher avant de demander le mot de passe.
# Sortie : disque|début(Mio)|fin(Mio)|taille(Mio)|modèle
lister_espaces_libres() {
  local d pttype nom total pos fin s t modele f
  while read -r d pttype; do
    [[ $pttype == gpt ]] || continue
    nom=${d#/dev/}
    [[ $nom == zram* ]] && continue
    [[ $(cat "$RACINE_SYS/block/$nom/removable" 2>/dev/null) == 1 || $(cat "$RACINE_SYS/block/$nom/ro" 2>/dev/null) == 1 ]] && continue
    total=$(cat "$RACINE_SYS/block/$nom/size")       # en secteurs de 512 octets
    modele=$(lsblk -dno MODEL "$d" 2>/dev/null | xargs)
    pos=2048                                  # 1 Mio : début utilisable d'un disque GPT
    fin=$(( total - 2048 ))                   # 1 Mio réservé en fin (table GPT de secours)
    while read -r s t; do
      emettre_zone "$d" "$pos" "$s" "$modele"
      (( s + t > pos )) && pos=$(( s + t ))
    done < <(for f in "$RACINE_SYS"/block/"$nom"/"$nom"*/start; do [[ -e $f ]] && echo "$(cat "$f") $(cat "${f%/start}/size")"; done | sort -n)
    emettre_zone "$d" "$pos" "$fin" "$modele"
  done < <(lsblk -dnpo NAME,TYPE,PTTYPE 2>/dev/null | awk '$2 == "disk" {print $1, $3}')
}
emettre_zone() {   # disque, début, fin (en secteurs), modèle
  local debut=$(( ($2 + 2047) / 2048 )) fin=$(( $3 / 2048 ))
  (( fin - debut >= 1024 )) && echo "$1|$debut|$fin|$((fin - debut))|$4"
  return 0
}
en_go() { awk -v m="$1" 'BEGIN { printf "%.1f", m / 1024 }'; }
taille_distante() { curl -fsIL "$1" | tr -d '\r' | awk 'tolower($1) == "content-length:" {v = $2} END {print v + 0}'; }

# Place nécessaire (Mio) pour une image du catalogue (numéro) ou un fichier ISO. Pas besoin d'être root.
afficher_besoin() {
  local octets infos url
  if [[ $1 =~ ^[0-9]+$ ]]; then
    (( $1 >= 1 && $1 <= ${#CATALOGUE[@]} )) || erreur "Numéro de catalogue invalide : $1"
    est_guide "${CATALOGUE[$1-1]}" && erreur "Cette image se télécharge sur le site officiel : choisissez le fichier."
    infos=$(resoudre_catalogue "${CATALOGUE[$1-1]}") || exit 1
    url=${infos##*|}; octets=$(taille_distante "$url")
  else
    [[ -f $1 ]] || erreur "Fichier introuvable : $1"
    octets=$(stat -c %s "$1")
  fi
  echo $(( octets / 1024 / 1024 + 400 ))
}

choisir_espace() {
  local zones=() libelles=() d s t m c i reco
  BESOIN=$(( $(stat -c %s "$ISO") / 1024 / 1024 + 400 ))
  mapfile -t zones < <(lister_espaces_libres | awk -F'|' -v b="$BESOIN" '$4 >= b' | sort -t'|' -k4,4nr)
  if (( ${#zones[@]} == 0 )); then
    erreur "Aucun espace libre (non alloué) d'au moins $((BESOIN / 1024 + 1)) Go trouvé sur un disque GPT.
    Libérez-en d'abord : réduisez une partition avec GParted ou KDE Partition Manager,
    ou, depuis Windows : Gestion des disques > clic droit sur C: > Réduire le volume.
    (Ou lancez Sésame depuis Windows : il réduit C: tout seul.)"
  fi
  # Recommandation : la plus grande zone libre (première de la liste triée).
  if [[ $OPT_ZONE == auto ]]; then c=1
  elif [[ -n $OPT_ZONE ]]; then                     # --zone /dev/sda:123456 (choix de la fenêtre)
    c=0
    for i in "${!zones[@]}"; do IFS='|' read -r d s _ _ _ <<<"${zones[i]}"; [[ "$d:$s" == "$OPT_ZONE" ]] && c=$((i + 1)); done
    (( c )) || erreur "La zone choisie ($OPT_ZONE) n'existe plus ou est trop petite (il faut $(en_go "$BESOIN") Go)."
  else
    for i in "${!zones[@]}"; do
      IFS='|' read -r d _ _ t m <<<"${zones[i]}"
      reco=""; (( i == 0 )) && reco="   ← recommandé : la plus grande zone libre"
      libelles+=("$d : $(en_go "$t") Go libres${m:+ ($m)}$reco")
    done
    c=$(choisir "Où créer la partition temporaire ($(en_go "$BESOIN") Go, supprimée au nettoyage) ?" "${libelles[@]}")
  fi
  IFS='|' read -r DISQUE DEBUT _ _ <<<"${zones[c-1]}"
}

copier_contenu() {
  local src=$1 dst=$2 f rel wim="" exclure=()
  while IFS= read -r f; do
    [[ -z $f ]] && continue
    rel=${f#"$src"/}
    if [[ ${rel,,} == sources/install.wim ]]; then
      verifier_prerequis wimlib-imagex
      wim=$f; exclure+=("--exclude=/$rel")
    else
      erreur "Le fichier $rel dépasse 4 Go (limite du format FAT32)."
    fi
  done < <(find "$src" -type f -size +4095M)

  info "Copie des fichiers d'installation (quelques minutes)..."; pourcent 25
  rsync -r --info=progress2 "${exclure[@]}" "$src"/ "$dst"/ 2> >(grep -v 'skipping non-regular' >&2) \
    || erreur "Échec de la copie."
  if [[ -n $wim ]]; then
    info "Découpage de install.wim en morceaux de moins de 4 Go..."; pourcent 75
    wimlib-imagex split "$wim" "$dst/sources/install.swm" 3800 || erreur "Échec du découpage de install.wim."
  fi
}

# Adapte les menus de démarrage copiés (règles reprises de hop) :
#  - casper (Ubuntu...) : « nopersistent », sinon il crée une partition dans l'espace libre en fin de disque ;
#  - Fedora, Red Hat (et dérivés) et Arch cherchent leur support par étiquette : on leur donne SESAME.
adapter_configs() {
  local f
  while IFS= read -r -d '' f; do
    case $FAMILLE in
      casper) sed -i -E '/nopersistent/! s#^([[:space:]]*linux(efi)?[[:space:]]+/casper[^[:space:]]*)#\1 nopersistent#' "$f" ;;
      fedora) sed -i -E "s#root=live:CDLABEL=[^ ]+#root=live:LABEL=$ETIQUETTE $LIBERATION_FEDORA#g;
                         s#[[:space:]]+rd\.live\.check##g;
                         s#^[[:space:]]*search[[:space:]].*\$#search --no-floppy --label --set=root $ETIQUETTE#" "$f" ;;
      arch)   sed -i -E "s#archisosearchuuid=[^ ]+#archisolabel=$ETIQUETTE#g" "$f" ;;
      rhel)   sed -i -E "s#inst\.(stage2|repo)=hd:LABEL=[^ ]+#inst.\1=hd:LABEL=$ETIQUETTE#g;
                         s#[[:space:]]+rd\.live\.check##g;
                         s#^[[:space:]]*search[[:space:]].*\$#search --no-floppy --label --set=root $ETIQUETTE#" "$f" ;;
    esac
  done < <(find "$1" -type f \( -iname '*.cfg' -o -iname '*.conf' \) -size -1024k -print0)
}

# Point de montage de la partition EFI du système en cours (là où tout firmware sait démarrer).
trouver_esp() {
  local m
  for m in /boot/efi /efi /boot; do
    if [[ $(findmnt -no FSTYPE "$m" 2>/dev/null) == vfat && -d $m/EFI ]]; then echo "$m"; return 0; fi
  done
  return 1
}

# Copie le chargeur signé (shim + GRUB) de l'ISO dans \EFI\sesame de la partition EFI.
# Renvoie « disque|numéro|chemin|dossier » à utiliser pour l'entrée de démarrage, ou rien.
installer_chargeur_esp() {
  local esp source_esp fichiers=() taille
  [[ $FAMILLE =~ ^(casper|live|fedora|rhel)$ ]] || return 0
  mapfile -t fichiers < <(find "$MONTAGE_ISO" -maxdepth 3 -ipath '*/efi/boot/*.efi' ! -iname '*ia32*')
  printf '%s\n' "${fichiers[@]}" | grep -qi '/grubx64\.efi$' || return 0
  esp=$(trouver_esp) || return 0
  taille=$(du -cb "${fichiers[@]}" | tail -n1 | cut -f1)
  (( $(df --output=avail -B1 "$esp" | tail -n1) > taille + 2 * 1024 * 1024 )) || { avert "Partition EFI trop pleine : démarrage direct."; return 0; }
  mkdir -p "$esp/EFI/sesame"
  cp -f "${fichiers[@]}" "$esp/EFI/sesame/"
  local dossier=boot/grub
  case $FAMILLE in fedora) dossier=boot/grub2 ;; rhel) dossier=EFI/BOOT ;; esac
  printf 'search --no-floppy --label --set=root %s\nset prefix=($root)/%s\nconfigfile $prefix/grub.cfg\n' "$ETIQUETTE" "$dossier" >"$esp/EFI/sesame/grub.cfg"
  source_esp=$(findmnt -no SOURCE "$esp")
  echo "/dev/$(lsblk -no PKNAME "$source_esp")|$(cat "/sys/class/block/$(basename "$source_esp")/partition")|\\EFI\\sesame\\BOOTX64.EFI|$esp/EFI/sesame"
}

mode_partition() {
  local avant apres part num ordre entrees_avant entrees_apres nouveau partuuid cible disque_boot chemin
  ESP_DOSSIER=""
  avant=$(lsblk -lnpo NAME "$DISQUE" | sort)
  info "Création de la partition $ETIQUETTE sur $DISQUE..."; pourcent 10
  parted -s "$DISQUE" mkpart "$ETIQUETTE" fat32 "${DEBUT}MiB" "$((DEBUT + BESOIN))MiB" || erreur "Échec de création de la partition."
  partprobe "$DISQUE" 2>/dev/null || true; udevadm settle; sleep 1
  apres=$(lsblk -lnpo NAME "$DISQUE" | sort)
  part=$(comm -13 <(echo "$avant") <(echo "$apres") | head -n1)
  [[ -b $part ]] || erreur "Nouvelle partition introuvable."
  mkfs.fat -F 32 -n "$ETIQUETTE" "$part" >/dev/null
  partuuid=$(blkid -o value -s PARTUUID "$part")
  mkdir -p "$(dirname "$FICHIER_ETAT")"
  echo "partition|$partuuid||$NOM_OS|" >>"$FICHIER_ETAT"

  MONTAGE_PART=$(mktemp -d /tmp/sesame-part.XXXXXX)
  mount "$part" "$MONTAGE_PART"
  copier_contenu "$MONTAGE_ISO" "$MONTAGE_PART"
  adapter_configs "$MONTAGE_PART"
  premier_existant "$MONTAGE_PART"/[Ee][Ff][Ii]/[Bb][Oo][Oo][Tt]/[Bb][Oo][Oo][Tt][Xx]64.[Ee][Ff][Ii] >/dev/null \
    || erreur "Cette image ne contient pas de démarrage UEFI 64 bits."
  sync; umount "$MONTAGE_PART"; rmdir "$MONTAGE_PART"; MONTAGE_PART=""

  info "Ajout d'une entrée de démarrage UEFI (utilisée une seule fois)..."; pourcent 90
  num=$(cat "/sys/class/block/$(basename "$part")/partition")
  disque_boot=$DISQUE; chemin='\EFI\BOOT\BOOTX64.EFI'
  cible=$(installer_chargeur_esp)
  [[ -n $cible ]] && IFS='|' read -r disque_boot num chemin ESP_DOSSIER <<<"$cible"
  ordre=$(efibootmgr | sed -n 's/^BootOrder: //p')
  entrees_avant=$(efibootmgr | grep -oE '^Boot[0-9A-Fa-f]{4}' | sort)
  efibootmgr -q -c -d "$disque_boot" -p "$num" -L "Sesame - $NOM_OS" -l "$chemin" || erreur "efibootmgr a échoué."
  entrees_apres=$(efibootmgr | grep -oE '^Boot[0-9A-Fa-f]{4}' | sort)
  nouveau=$(comm -13 <(echo "$entrees_avant") <(echo "$entrees_apres") | head -n1); nouveau=${nouveau#Boot}
  [[ -n $nouveau ]] || erreur "Entrée UEFI introuvable après création."
  [[ -n $ordre ]] && efibootmgr -q -o "$ordre,$nouveau"     # l'ordre habituel ne change pas
  efibootmgr -q -n "$nouveau"                                # ... seul le prochain démarrage
  sed -i "s#^partition|$partuuid||\(.*\)|\$#partition|$partuuid|$nouveau|\1|${ESP_DOSSIER:-}#" "$FICHIER_ETAT"
  info "Au prochain démarrage, l'installateur sera lancé automatiquement (une seule fois)."
}

# ------------------------------------------------- images téléchargées ----
# Une image utilisée par une entrée GRUB préparée (mode sans partition) doit rester en place.
images_utilisees() { if [[ -s $FICHIER_ETAT ]]; then awk -F'|' '$1 == "boucle" {print $3}' "$FICHIER_ETAT"; fi; return 0; }

supprimer_images() {
  local f liste=() utilisees total=0 go
  utilisees=$(images_utilisees)
  shopt -s nullglob
  for f in "$DOSSIER_ISO"/*.iso; do
    if grep -qxF -- "$f" <<<"$utilisees"; then
      avert "$(basename "$f") sert à l'installation préparée : lancez d'abord « Nettoyer »."; continue
    fi
    liste+=("$f"); total=$((total + $(stat -c %s "$f")))
  done
  shopt -u nullglob
  (( ${#liste[@]} )) || { info "Aucune image téléchargée à supprimer."; return 0; }
  go=$(awk -v o="$total" 'BEGIN { printf "%.1f", o / 1073741824 }')
  echo "Images téléchargées dans $DOSSIER_ISO ($go Go) :"
  for f in "${liste[@]}"; do echo "  - $(basename "$f")"; done
  confirmer "Supprimer ces images ?" || { info "Annulé."; return 0; }
  rm -f -- "${liste[@]}"
  rmdir "$DOSSIER_ISO" 2>/dev/null || true
  info "Images supprimées : $go Go libérés."
}

# ----------------------------------------------------------------- nettoyer --
nettoyer() {
  local type a b c e regen=0 dev disque num
  if [[ ! -s $FICHIER_ETAT ]]; then
    info "Aucune installation préparée à retirer."
    (( SUPPRIMER_ISO )) && supprimer_images
    return 0
  fi
  while IFS='|' read -r -u 3 type a b c e; do
    case $type in
      boucle)
        info "Retrait de l'entrée GRUB « $c »"; rm -f "$a"; regen=1
        if [[ -f $b && $b == "$DOSSIER_ISO"/* ]] && { (( SUPPRIMER_ISO )) || { (( ! OUI )) && confirmer "Supprimer aussi l'image $b ?"; }; }; then rm -f "$b"; fi ;;
      partition)
        [[ -n $b ]] && { info "Retrait de l'entrée de démarrage UEFI $b"; efibootmgr -q -b "$b" -B || avert "Entrée $b déjà absente."; }
        [[ -n $e && $e == */EFI/sesame && -d $e ]] && rm -rf "$e"
        dev=$(readlink -f "/dev/disk/by-partuuid/$a" 2>/dev/null || true)
        if [[ -b $dev && $(blkid -o value -s LABEL "$dev") == "$ETIQUETTE" ]]; then
          if confirmer "Supprimer la partition $dev ($c) ?"; then
            umount "$dev" 2>/dev/null || true
            disque="/dev/$(lsblk -no PKNAME "$dev")"; num=$(cat "/sys/class/block/$(basename "$dev")/partition")
            parted -s "$disque" rm "$num" && info "Partition supprimée (l'espace redevient libre)."
          fi
        fi ;;
    esac
  done 3<"$FICHIER_ETAT"
  rm -f "$FICHIER_ETAT"
  if (( SUPPRIMER_ISO )); then rm -f "$DOSSIER_ISO"/*.iso; fi
  rmdir "$DOSSIER_ISO" 2>/dev/null || true
  (( regen )) && regenerer_grub
  info "Nettoyage terminé."
}

# ----------------------------------------------------------------- préparer --
conseils_installation() {
  echo
  echo "${G}Pendant l'installation :${N}"
  if [[ $FAMILLE == windows ]]; then
    echo "  - Choisissez « Personnalisé » puis la partition où installer Windows."
  elif [[ $FAMILLE == rhel ]]; then
    echo "  - « Destination de l'installation » : choisissez l'espace libre (configuration personnalisée si besoin)."
  else

    echo "  - Pour garder votre système actuel : « Installer à côté de ... » (double démarrage)."
  fi
  echo "  - Ne supprimez PAS la partition « $ETIQUETTE » tant que l'installation n'est pas finie."
  echo "  - Ensuite, relancez Sésame > Nettoyer pour récupérer la place."
}

preparer() {
  local raison methode=partition c
  pourcent 2
  obtenir_iso
  monter_iso
  detecter_famille
  info "Image : $ISO (type : $FAMILLE)"; pourcent 5

  raison=$(raison_boucle_impossible)
  case ${OPT_METHODE:-} in
    boucle)    [[ -z $raison ]] || erreur "Le mode sans partition n'est pas possible ici : $raison."; methode=boucle ;;
    partition) methode=partition ;;
    auto)      [[ -z $raison ]] && methode=boucle ;;
    *)
      if [[ -z $raison ]]; then
        c=$(choisir "Comment préparer l'installation ?" \
          "Sans partition — GRUB démarre directement le fichier ISO (recommandé, le plus simple)" \
          "Partition dédiée — copie l'installateur sur une petite partition")
        (( c == 1 )) && methode=boucle
      fi ;;
  esac
  [[ $methode == partition && -n $raison ]] && info "Méthode : partition dédiée ($raison)."

  if [[ $methode == partition ]]; then
    [[ -d /sys/firmware/efi ]] || erreur "Ce mode nécessite un PC qui démarre en UEFI (tous les PC récents)."
    verifier_prerequis parted mkfs.fat rsync efibootmgr partprobe
    choisir_espace
  fi

  if (( ! PROGRESSION )); then
    echo
    echo "${G}Récapitulatif${N}"
    echo "  Système à installer : $NOM_OS"
    echo "  Image               : $ISO"
    if [[ $methode == boucle ]]; then echo "  Méthode             : entrée GRUB (aucune partition créée)"
    else echo "  Méthode             : nouvelle partition de $BESOIN Mio sur $DISQUE (dans l'espace libre)"; fi
    echo
  fi

  if (( SIMULATION )); then info "Mode simulation : aucune modification effectuée."; pourcent 100; return; fi
  confirmer "Continuer ?" || { info "Annulé."; return; }

  if [[ $methode == boucle ]]; then mode_boucle; else mode_partition; fi
  info "Tout est prêt : redémarrez pour lancer l'installation."; pourcent 100
  (( PROGRESSION )) && return
  conseils_installation
  echo
  if confirmer "Redémarrer maintenant pour lancer l'installation ?"; then systemctl reboot; fi
}

aide() {
  cat <<EOF
Sésame $VERSION — installer Linux ou Windows sans clé USB.

  sudo ./sesame.sh                 menu interactif
  ./sesame-gui.sh                  fenêtre graphique (zenity)

Options :
  --simulation          vérifie et affiche le plan sans rien modifier
  --nettoyer            retire les entrées et partitions ajoutées
  --supprimer-images    supprime les images ISO téléchargées (libère de la place)
  --supprimer-iso       avec --nettoyer : supprime aussi les images téléchargées
  --catalogue N         installe le système n° N du catalogue (voir --liste)
  --iso FICHIER         installe depuis un fichier ISO
  --methode M           boucle (sans partition), partition, ou auto
  --zone Z              où créer la partition : auto (recommandé) ou DISQUE:DÉBUT_MIO
  --besoin N|FICHIER    affiche la place nécessaire (Mio) pour une image
  --lister-zones MIO    liste les zones libres d'au moins MIO Mio (disque|début|fin|taille|modèle)
  --page-guide N        page officielle d'une entrée à télécharger soi-même (Windows)


  --oui                 répond oui à toutes les confirmations
  --progression         messages pour « zenity --progress » (journal : $JOURNAL)
  --liste               affiche le catalogue
  --aide, --version
EOF
}

main() {
  local action=preparer
  while (( $# )); do
    case $1 in
      --simulation)    SIMULATION=1 ;;
      --nettoyer)      action=nettoyer ;;
      --supprimer-iso) SUPPRIMER_ISO=1 ;;
      --supprimer-images) action=images ;;
      --catalogue)     OPT_CATALOGUE=${2:-}; shift ;;
      --iso)           OPT_ISO=${2:-}; shift ;;
      --methode)       OPT_METHODE=${2:-}; shift ;;
      --zone)          OPT_ZONE=${2:-}; shift ;;
      --besoin)        action=besoin; OPT_SOURCE=${2:-}; shift ;;
      --lister-zones)  action=zones; OPT_MIO=${2:-0}; shift ;;
      --page-guide)    action=guide; OPT_SOURCE=${2:-}; shift ;;
      --oui)           OUI=1 ;;
      --progression)   PROGRESSION=1 ;;
      --liste)         local i=1 l; for l in "${CATALOGUE[@]}"; do echo "$i) ${l%%|*}"; i=$((i + 1)); done; exit 0 ;;
      --aide|-h|--help) aide; exit 0 ;;
      --version)       echo "$VERSION"; exit 0 ;;
      *) aide >&2; erreur "Option inconnue : $1" ;;
    esac
    shift
  done
  [[ -z $OPT_METHODE || $OPT_METHODE =~ ^(boucle|partition|auto)$ ]] || erreur "Méthode inconnue : $OPT_METHODE"
  # Actions de consultation : pas besoin d'être root (utilisées par la fenêtre)
  case $action in
    besoin) afficher_besoin "$OPT_SOURCE"; exit 0 ;;
    zones)  lister_espaces_libres | awk -F'|' -v b="${OPT_MIO:-0}" '$4 >= b' | sort -t'|' -k4,4nr; exit 0 ;;
    guide)  # page officielle d'une entrée « guidée » (rien si l'image se télécharge automatiquement)
            [[ $OPT_SOURCE =~ ^[0-9]+$ ]] && (( OPT_SOURCE >= 1 && OPT_SOURCE <= ${#CATALOGUE[@]} )) || exit 1
            if est_guide "${CATALOGUE[OPT_SOURCE-1]}"; then page_guide "${CATALOGUE[OPT_SOURCE-1]}"; fi; exit 0 ;;
  esac
  if (( EUID != 0 )); then exec sudo -- "$0" "${ARGS_ORIGINE[@]}"; fi
  if (( PROGRESSION )); then
    # fd 4 = messages pour la fenêtre ; tout le reste va dans le journal.
    exec 4>&1 >>"$JOURNAL" 2>&1
    echo "----- $(date '+%F %T') Sésame $VERSION ${ARGS_ORIGINE[*]}"
  fi
  verifier_prerequis curl sha256sum findmnt lsblk blkid mount

  if (( ! PROGRESSION )); then printf '\n%s  Sésame %s — installer un système sans clé USB%s\n' "$C$G" "$VERSION" "$N"; fi
  if [[ $action == nettoyer ]]; then nettoyer; exit 0; fi
  if [[ $action == images ]]; then supprimer_images; exit 0; fi
  if [[ -n $OPT_CATALOGUE || -n $OPT_ISO ]]; then preparer; exit 0; fi
  case $(choisir "Que voulez-vous faire ?" \
          "Préparer l'installation d'un système (Linux ou Windows)" \
          "Nettoyer (retirer ce que Sésame a ajouté)" \
          "Supprimer les images téléchargées (libérer de la place)" \
          "Quitter") in
    1) preparer ;;
    2) nettoyer ;;
    3) supprimer_images ;;
  esac
}

ARGS_ORIGINE=("$@")
# Lancé directement (et non chargé avec « source » par les tests automatiques)
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
