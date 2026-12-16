#!/usr/bin/env bash
# shellcheck disable=SC2034  # les variables affectées dans les tests sont lues par les fonctions du moteur
# =============================================================================
#  Tests automatiques du moteur Linux de Sésame.
#  Aucun droit root ni vrai disque nécessaire : le système est simulé.
#  Lancer :  bash tests/test_sesame.sh
# =============================================================================
set -uo pipefail
ICI=$(cd "$(dirname "$0")" && pwd)
MOTEUR="$ICI/../sesame.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
REUSSIS=0; ECHECS=0

# Charge les fonctions du moteur dans le sous-shell du test.
charger() {
  # shellcheck source=../sesame.sh
  source "$MOTEUR"
  set +e; trap - EXIT
}
verifier() {
  local description=$1; shift
  if ( "$@" ) >"$TMP/sortie" 2>&1; then
    printf '  \e[32m✓\e[0m %s\n' "$description"; REUSSIS=$((REUSSIS + 1))
  else
    printf '  \e[31m✗\e[0m %s\n' "$description"; sed 's/^/      /' "$TMP/sortie"; ECHECS=$((ECHECS + 1))
  fi
}
attendu() { [[ $1 == "$2" ]] || { echo "attendu : « $2 »"; echo "obtenu  : « $1 »"; return 1; }; }
contient() { grep -qF -- "$2" "$1" || { echo "« $2 » absent de $1 :"; cat "$1"; return 1; }; }

# ------------------------------------------------------------------ tests --
t_aide() { "$MOTEUR" --aide | grep -q -- '--lister-zones'; }
t_liste() { attendu "$("$MOTEUR" --liste | wc -l)" 14; }
# Ligne du catalogue dont le nom commence par $1
entree() { local l; for l in "${CATALOGUE[@]}"; do [[ $l == "$1"* ]] && { echo "$l"; return; }; done; return 1; }

t_catalogue() {
  charger
  curl() { printf '%s\n' 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa *ubuntu-26.04.1-desktop-amd64.iso' 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb *ubuntu-26.04.1-live-server-amd64.iso'; }
  attendu "$(resoudre_catalogue "${CATALOGUE[0]}")" \
    "ubuntu-26.04.1-desktop-amd64.iso|aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa|https://releases.ubuntu.com/26.04/ubuntu-26.04.1-desktop-amd64.iso"
}
t_catalogue_arch() {
  charger
  curl() { printf '%s\n' 'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc  archlinux-2026.12.01-x86_64.iso' 'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd  archlinux-x86_64.iso' 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa  archlinux-bootstrap-x86_64.tar.zst'; }
  attendu "$(resoudre_catalogue "$(entree "Arch Linux")" | cut -d'|' -f1,2)" "archlinux-2026.12.01-x86_64.iso|cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
}
t_catalogue_fedora() {
  charger
  local h=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
  curl() { printf '%s\n' '-----BEGIN PGP SIGNED MESSAGE-----' 'Hash: SHA256' '' \
             '# Fedora-Workstation-Live-45-1.4.x86_64.iso: 2899102720 bytes' \
             "SHA256 (Fedora-Workstation-Live-45-1.4.x86_64.iso) = $h" '-----BEGIN PGP SIGNATURE-----'; }
  attendu "$(resoudre_catalogue "$(entree "Fedora")" | cut -d'|' -f1,2)" "Fedora-Workstation-Live-45-1.4.x86_64.iso|$h"
}
t_catalogue_version_recente() {
  charger
  curl() { printf '%s\n' 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb *linuxmint-22.10-cinnamon-64bit.iso' 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa *linuxmint-22.9-cinnamon-64bit.iso'; }
  attendu "$(resoudre_catalogue "$(entree "Linux Mint")" | cut -d'|' -f1)" "linuxmint-22.10-cinnamon-64bit.iso"
}

t_adapter_casper() {
  charger; mkdir -p "$TMP/c/boot/grub"
  printf 'menuentry "Try" {\n\tlinux\t/casper/vmlinuz  --- quiet splash\n}\nmenuentry "Safe" {\n\tlinux /casper/vmlinuz nopersistent nomodeset ---\n}\n' >"$TMP/c/boot/grub/grub.cfg"
  FAMILLE=casper adapter_configs "$TMP/c"
  attendu "$(grep -c nopersistent "$TMP/c/boot/grub/grub.cfg")" 2              # ajouté une fois, jamais en double
  contient "$TMP/c/boot/grub/grub.cfg" '/casper/vmlinuz nopersistent  ---'
}
t_adapter_fedora() {
  charger; mkdir -p "$TMP/f"
  printf "search --no-floppy --set=root -l 'Fedora-WS-Live-44'\n\tlinux /images/pxeboot/vmlinuz root=live:CDLABEL=Fedora-WS-Live-44 rd.live.image rd.live.check quiet\n" >"$TMP/f/grub.cfg"
  FAMILLE=fedora adapter_configs "$TMP/f"
  contient "$TMP/f/grub.cfg" "root=live:LABEL=$ETIQUETTE"
  contient "$TMP/f/grub.cfg" "search --no-floppy --label --set=root $ETIQUETTE"
  contient "$TMP/f/grub.cfg" 'systemd.run=/usr/bin/umount -l /run/initramfs/live'
  ! grep -q 'rd.live.check' "$TMP/f/grub.cfg"
}
t_catalogue_parrot() {
  charger
  local m=0123456789abcdef0123456789abcdef s256=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
  local s512=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
  curl() { printf '%s\n' '-----BEGIN PGP SIGNED MESSAGE-----' 'Parrot OS 7.4' 'md5' "$m Parrot-home-7.4_amd64.iso" \
             'sha256' "$s256 Parrot-home-7.4_amd64.iso" 'sha512' "$s512 Parrot-home-7.4_amd64.iso"; }
  attendu "$(resoudre_catalogue "$(entree "Parrot")" | cut -d'|' -f1,2)" "Parrot-home-7.4_amd64.iso|$s256"
}
t_guide_windows() {
  charger
  est_guide "$(entree "Windows 11")" && ! est_guide "$(entree "Ubuntu")"
  attendu "$("$MOTEUR" --page-guide 13)" "https://www.microsoft.com/fr-fr/software-download/windows11"
  attendu "$("$MOTEUR" --page-guide 1)" ""
  ! "$MOTEUR" --besoin 13 2>/dev/null
}
t_adapter_rhel() {
  charger; mkdir -p "$TMP/r/EFI/BOOT"
  printf "search --no-floppy --set=root -l 'Rocky-10-1-x86_64-dvd'\n\tlinuxefi /images/pxeboot/vmlinuz inst.stage2=hd:LABEL=Rocky-10-1-x86_64-dvd rd.live.check quiet\n" >"$TMP/r/EFI/BOOT/grub.cfg"
  FAMILLE=rhel adapter_configs "$TMP/r"
  contient "$TMP/r/EFI/BOOT/grub.cfg" "inst.stage2=hd:LABEL=$ETIQUETTE quiet"
  contient "$TMP/r/EFI/BOOT/grub.cfg" "search --no-floppy --label --set=root $ETIQUETTE"
}
t_adapter_arch() {
  charger; mkdir -p "$TMP/a"; echo 'options archisobasedir=arch archisosearchuuid=2026-12-01-10-00' >"$TMP/a/01.conf"
  FAMILLE=arch adapter_configs "$TMP/a"
  attendu "$(cat "$TMP/a/01.conf")" "options archisobasedir=arch archisolabel=$ETIQUETTE"
}

t_entree_grub() {
  export SESAME_GRUB_D="$TMP/grub.d"; mkdir -p "$SESAME_GRUB_D" "$TMP/iso/casper"
  touch "$TMP/iso/casper/vmlinuz" "$TMP/iso/casper/initrd"
  charger
  findmnt() { case "$*" in *UUID*) echo 1234-ABCD ;; *FSTYPE*) echo ext4 ;; esac; }
  grub-mkrelpath() { echo "$1"; }; regenerer_grub() { :; }
  FICHIER_ETAT="$TMP/etat"; ISO=/sesame/ubuntu.iso; NOM_OS=Ubuntu; FAMILLE=casper; MONTAGE_ISO="$TMP/iso"
  mode_boucle
  local f="$SESAME_GRUB_D/42_sesame_ubuntu"
  contient "$f" "menuentry 'Sesame - Ubuntu'"
  contient "$f" 'iso-scan/filename=$isofile nopersistent'
  contient "$f" 'search --no-floppy --fs-uuid --set=root 1234-ABCD'
  [[ -x $f ]] && sh "$f" | head -n1 | grep -q '^# Ajouté par Sésame'
  contient "$FICHIER_ETAT" "boucle|$f|/sesame/ubuntu.iso|Sesame - Ubuntu"
}

# Faux disque GPT de 100 Gio : EFI 512 Mio, 40 Gio, trou de 20 Gio, 10 Gio, fin libre (~29,5 Gio).
faux_disque() {
  local F="$TMP/sys/block/sda" G=$((1024 * 1024 * 2))
  mkdir -p "$F/sda1" "$F/sda2" "$F/sda3"
  echo $((100 * G)) >"$F/size"; echo 0 >"$F/removable"; echo 0 >"$F/ro"
  echo 2048 >"$F/sda1/start"; echo $((G / 2)) >"$F/sda1/size"
  echo $((2048 + G / 2)) >"$F/sda2/start"; echo $((40 * G)) >"$F/sda2/size"
  echo $((2048 + G / 2 + 60 * G)) >"$F/sda3/start"; echo $((10 * G)) >"$F/sda3/size"
  export SESAME_RACINE_SYS="$TMP/sys"
}
faux_lsblk() { lsblk() { case "$*" in *NAME,TYPE,PTTYPE*) echo "/dev/sda disk gpt"; echo "/dev/zram0 disk" ;; *MODEL*) echo "Disque test" ;; esac; }; }

t_zones() {
  faux_disque; charger; faux_lsblk
  attendu "$(lister_espaces_libres | sort -t'|' -k4,4nr | tr '\n' ' ')" \
    "/dev/sda|72193|102399|30206|Disque test /dev/sda|41473|61953|20480|Disque test "
}
t_zone_choisie() {
  faux_disque; charger; faux_lsblk
  ISO="$TMP/img.iso"; truncate -s 6200M "$ISO"
  OPT_ZONE=auto; choisir_espace; attendu "$DISQUE:$DEBUT" "/dev/sda:72193"          # recommandée = la plus grande
  OPT_ZONE=/dev/sda:41473; choisir_espace; attendu "$DISQUE:$DEBUT" "/dev/sda:41473"
}
t_zone_invalide_refusee() {
  faux_disque; charger; faux_lsblk
  ISO="$TMP/img.iso"; truncate -s 6200M "$ISO"
  ! ( OPT_ZONE=/dev/sda:999; choisir_espace ) 2>/dev/null
}
t_zone_trop_petite() {
  faux_disque; charger; faux_lsblk
  ISO="$TMP/gros.iso"; truncate -s 25G "$ISO"                                       # ne tient que dans la zone de 29,5 Gio
  OPT_ZONE=auto; choisir_espace; attendu "$DEBUT" 72193
  ! ( OPT_ZONE=/dev/sda:41473; choisir_espace ) 2>/dev/null
}

t_images_protegees() {
  charger
  DOSSIER_ISO="$TMP/img"; FICHIER_ETAT="$TMP/etat_img"; OUI=1; mkdir -p "$DOSSIER_ISO"
  touch "$DOSSIER_ISO/libre.iso" "$DOSSIER_ISO/utilisee.iso"
  echo "boucle|/x|$DOSSIER_ISO/utilisee.iso|Sesame - X" >"$FICHIER_ETAT"
  supprimer_images
  [[ ! -e $DOSSIER_ISO/libre.iso && -e $DOSSIER_ISO/utilisee.iso ]]
}
t_besoin_fichier() {
  truncate -s 1024M "$TMP/b.iso"
  attendu "$("$MOTEUR" --besoin "$TMP/b.iso")" 1424
}

# ---------------------------------------------------------------- lancement --
echo "Tests du moteur Linux de Sésame"
verifier "--aide affiche les options"                      t_aide
verifier "--liste affiche les 14 entrées du catalogue"      t_liste
verifier "catalogue : trouve l'ISO Ubuntu et son SHA-256"   t_catalogue
verifier "catalogue : ignore les liens génériques d'Arch"   t_catalogue_arch
verifier "catalogue : lit le format de Fedora (BSD)"       t_catalogue_fedora
verifier "catalogue : choisit la version la plus récente"  t_catalogue_version_recente
verifier "catalogue : Parrot (MD5, SHA-256 et SHA-512 mêlés)" t_catalogue_parrot
verifier "Windows 11/10 : page officielle, pas de téléchargement" t_guide_windows
verifier "Ubuntu : ajoute « nopersistent » sans doublon"    t_adapter_casper
verifier "Fedora : étiquette et correctif de l'installateur" t_adapter_fedora
verifier "Arch : recherche par étiquette"                   t_adapter_arch
verifier "Red Hat / Rocky (DVD) : étiquette SESAME"          t_adapter_rhel
verifier "mode sans partition : entrée GRUB correcte"      t_entree_grub
verifier "zones libres lues sans root (sysfs)"             t_zones
verifier "zone recommandée et zone choisie"                t_zone_choisie
verifier "zone inexistante refusée"                        t_zone_invalide_refusee
verifier "zone trop petite refusée"                        t_zone_trop_petite
verifier "une image encore utilisée n'est pas supprimée"   t_images_protegees
verifier "--besoin calcule la place nécessaire"            t_besoin_fichier
echo
echo "$REUSSIS réussi(s), $ECHECS échec(s)"
(( ECHECS == 0 ))
