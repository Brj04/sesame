#!/usr/bin/env bash
# =============================================================================
#  Sésame — fenêtre graphique pour Linux (zenity)
#  Lancez :  ./sesame-gui.sh
#  Raccourci dans le menu des applications :  ./sesame-gui.sh --installer-raccourci
#  Licence MIT — https://github.com/Brj04/sesame
# =============================================================================
set -uo pipefail

DOSSIER=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
MOTEUR="$DOSSIER/sesame.sh"
TITRE="Sésame"
FICHIER_ETAT="/var/lib/sesame/etat"
JOURNAL="/var/log/sesame.log"
# Remarques affichées à côté des systèmes du catalogue (même ordre que dans sesame.sh)
REMARQUES=("Le plus populaire, idéal pour débuter"
           "Ressemble à Windows : parfait pour changer en douceur"
           "Ubuntu avec le bureau KDE Plasma, très personnalisable"
           "Léger, pour les PC anciens ou modestes"
           "Logiciels très récents, apprécié des développeurs"
           "Très stable, la base de nombreuses distributions"
           "Debian avec le bureau KDE Plasma"
           "Gratuit et compatible Red Hat (bureau GNOME) · PC de 2013 ou plus récent"
           "Gratuit et compatible Red Hat (bureau GNOME) · PC de 2013 ou plus récent"
           "Cybersécurité · Secure Boot à désactiver"
           "Cybersécurité et vie privée · Secure Boot à désactiver"
           "Utilisateurs avancés · Secure Boot à désactiver"
           "Ouvre la page officielle de Microsoft, puis vous choisissez le fichier"
           "Plus de mises à jour de sécurité · ouvre la page officielle de Microsoft")

if ! command -v zenity >/dev/null 2>&1; then
  msg="Sésame a besoin de zenity pour afficher ses fenêtres.
Installez-le :  sudo pacman -S zenity   |   sudo apt install zenity   |   sudo dnf install zenity
(ou utilisez la version texte :  sudo ./sesame.sh)"
  command -v notify-send >/dev/null 2>&1 && notify-send "$TITRE" "$msg"
  echo "$msg" >&2; exit 1
fi

z() { zenity --title="$TITRE" --width=560 "$@" 2>/dev/null; }
echappe() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' <<<"$1"; }

if [[ ${1:-} == --installer-raccourci ]]; then
  mkdir -p "$HOME/.local/share/applications"
  cat >"$HOME/.local/share/applications/sesame.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Sésame
Comment=Installer Linux ou Windows sans clé USB
Exec="$DOSSIER/sesame-gui.sh"
Icon=drive-harddisk
Terminal=false
Categories=System;Settings;
EOF
  z --info --text="Raccourci ajouté : cherchez « Sésame » dans le menu des applications."
  exit 0
fi

command -v pkexec >/dev/null 2>&1 || { z --error --text="pkexec (polkit) est introuvable : impossible de demander les droits administrateur.\nUtilisez la version texte :  sudo ./sesame.sh"; exit 1; }
[[ -x $MOTEUR ]] || chmod +x "$MOTEUR" 2>/dev/null

# Lance le moteur en administrateur et affiche sa progression. Renvoie son code de sortie.
MESSAGE_ERREUR=""
lancer_root() {
  local sortie code
  sortie=$(mktemp)
  pkexec "$MOTEUR" --progression --oui "$@" | tee "$sortie" \
    | z --progress --text="Démarrage..." --percentage=0 --auto-close --no-cancel
  code=${PIPESTATUS[0]}
  MESSAGE_ERREUR=$(grep '^# ERREUR' "$sortie" | tail -n1 | sed 's/^# ERREUR : //')
  rm -f "$sortie"
  case $code in
    126|127) MESSAGE_ERREUR="Autorisation administrateur refusée ou annulée." ;;
  esac
  return "$code"
}

erreur_fenetre() {
  z --error --text="<b>Un problème est survenu</b>\n\n$(echappe "${MESSAGE_ERREUR:-Erreur inconnue.}")\n\n<small>Journal détaillé : $JOURNAL</small>"
}

nettoyer() {
  z --question --text="Sésame va supprimer ce qu'il a ajouté : entrée de démarrage et partition SESAME (ou entrée GRUB).\n\nContinuer ?" \
    --ok-label="Nettoyer" --cancel-label="Annuler" || return
  local options=(--nettoyer)
  z --question --text="Supprimer aussi les images ISO téléchargées par Sésame ?" --ok-label="Oui, les supprimer" --cancel-label="Non, les garder" \
    && options+=(--supprimer-iso)
  if lancer_root "${options[@]}"; then
    z --info --text="<b>Nettoyage terminé.</b>\n\nVotre PC est revenu comme avant."
  else erreur_fenetre; fi
}

supprimer_images() {
  local f liste="" total=0 n=0 go
  shopt -s nullglob
  for f in /sesame/*.iso; do liste+="  •  $(basename "$f")\n"; total=$((total + $(stat -c %s "$f"))); n=$((n + 1)); done
  shopt -u nullglob
  if (( n == 0 )); then z --info --text="Aucune image téléchargée à supprimer."; return; fi
  go=$(awk -v o="$total" 'BEGIN { printf "%.1f", o / 1073741824 }')
  z --question --ok-label="Supprimer" --cancel-label="Annuler" \
    --text="<b>Supprimer les images téléchargées ?</b>\n\n$(echappe "$liste")\nPlace libérée : <b>$go Go</b>\n\nUne image qui sert à une installation préparée est conservée." || return
  if lancer_root --supprimer-images; then
    z --info --text="<b>Images supprimées.</b>\n\n$go Go libérés (sauf image encore utilisée)."
  else erreur_fenetre; fi
}

redemarrer() {
  z --question --text="Enregistrez votre travail et fermez vos applications.\n\nRedémarrer maintenant ?" --ok-label="Redémarrer" --cancel-label="Plus tard" \
    && systemctl reboot
}

# ------------------------------------------------------------- démarrage --
if [[ -s $FICHIER_ETAT ]]; then
  choix=$(z --question --text="<b>Une installation est déjà prête.</b>\n\nRedémarrez pour lancer l'installateur.\nVous avez déjà installé le système ? Cliquez sur « Nettoyer » pour récupérer la place." \
            --ok-label="Redémarrer maintenant" --cancel-label="Fermer" --extra-button="Nettoyer")
  code=$?
  if [[ $choix == Nettoyer ]]; then nettoyer
  elif (( code == 0 )); then systemctl reboot; fi
  exit 0
fi

lignes=(); n=1
while IFS= read -r l; do
  nom=${l#*) }
  lignes+=("$([[ $n == 1 ]] && echo TRUE || echo FALSE)" "$n" "$nom" "${REMARQUES[n-1]:-}")
  n=$((n + 1))
done < <("$MOTEUR" --liste)
lignes+=(FALSE iso "Un fichier ISO sur ce PC" "Red Hat, Zorin OS, Pop!_OS…")

choix=$(z --list --radiolist --height=640 --width=760 \
          --text="<b>Quel système voulez-vous installer ?</b>" \
          --column="" --column="N°" --column="Système" --column="Remarque" --hide-column=2 --print-column=2 \
          --ok-label="Suivant" --cancel-label="Quitter" --extra-button="Nettoyer" --extra-button="Supprimer les images" \
          "${lignes[@]}")
code=$?
[[ $choix == Nettoyer ]] && { nettoyer; exit 0; }
[[ $choix == "Supprimer les images" ]] && { supprimer_images; exit 0; }
(( code == 0 )) && [[ -n $choix ]] || exit 0

# Entrée « guidée » (Windows) : on ouvre la page officielle, puis on choisit le fichier téléchargé.
page=$([[ $choix != iso ]] && "$MOTEUR" --page-guide "$choix")
if [[ -n $page ]]; then
  xdg-open "$page" >/dev/null 2>&1 &
  z --info --ok-label="J'ai téléchargé l'ISO" --text="<b>La page officielle de Microsoft s'ouvre dans votre navigateur.</b>\n\n1. Choisissez l'édition, puis la langue.\n2. Cliquez sur « 64-bit Download ».\n3. Une fois le téléchargement terminé, cliquez sur le bouton ci-dessous et choisissez le fichier.\n\n<small>Adresse : $page</small>" || exit 0
  choix=iso
fi

if [[ $choix == iso ]]; then
  iso=$(z --file-selection --title="Choisissez le fichier ISO" --file-filter="Images ISO | *.iso *.ISO") || exit 0
  nom=$(basename "$iso" .iso)
  options=(--iso "$iso")
else
  nom=$("$MOTEUR" --liste | sed -n "${choix}p" | sed 's/^[0-9]*) //')
  options=(--catalogue "$choix")
fi

# ------------------------------------------------- méthode et emplacement --
source_besoin=$([[ $choix == iso ]] && echo "$iso" || echo "$choix")
methode=$(z --list --radiolist --height=330 --width=720 \
            --text="<b>Comment préparer l'installation ?</b>" \
            --column="" --column="id" --column="Méthode" --column="Ce que ça fait" --hide-column=2 --print-column=2 \
            --ok-label="Suivant" --cancel-label="Annuler" \
            TRUE  auto      "Automatique (recommandé)"            "Sans partition si possible, sinon la meilleure zone libre" \
            FALSE boucle    "Sans partition"                      "GRUB démarre directement le fichier ISO : aucune partition modifiée" \
            FALSE partition "Partition dédiée : je choisis où"    "Une partition temporaire, dans la zone libre de votre choix") || exit 0

zone=auto; texte_place="sans partition si possible, sinon dans la plus grande zone libre (recommandé)"
if [[ $methode == partition ]]; then
  besoin=$("$MOTEUR" --besoin "$source_besoin" 2>/dev/null | tail -n1)
  [[ $besoin =~ ^[0-9]+$ ]] || { MESSAGE_ERREUR="Impossible de connaître la taille de l'image (connexion Internet ?)."; erreur_fenetre; exit 1; }
  lignes_zones=(); n=0
  while IFS='|' read -r disque debut _ taille modele; do
    [[ -z $disque ]] && continue
    go=$(awk -v m="$taille" 'BEGIN { printf "%.1f", m / 1024 }')
    remarque=$( (( n == 0 )) && echo "Recommandé : la plus grande zone libre" || echo "")
    lignes_zones+=("$( (( n == 0 )) && echo TRUE || echo FALSE)" "$disque:$debut" "$disque${modele:+ ($modele)}" "$go Go libres" "$remarque")
    n=$((n + 1))
  done < <("$MOTEUR" --lister-zones "$besoin")
  if (( n == 0 )); then
    MESSAGE_ERREUR="Aucune zone libre d'au moins $(awk -v m="$besoin" 'BEGIN { printf "%.1f", m / 1024 }') Go sur vos disques.
Libérez-en avec GParted (depuis un autre système), ou choisissez « Sans partition »."
    erreur_fenetre; exit 1
  fi
  zone=$(z --list --radiolist --height=360 --width=760 \
           --text="<b>Où mettre la partition temporaire ?</b>\nElle fait $(awk -v m="$besoin" 'BEGIN { printf "%.1f", m / 1024 }') Go et sera supprimée au nettoyage. Seules les zones <b>libres</b> sont proposées : aucune donnée n'est effacée." \
           --column="" --column="id" --column="Disque" --column="Place" --column="Remarque" --hide-column=2 --print-column=2 \
           --ok-label="Suivant" --cancel-label="Annuler" "${lignes_zones[@]}") || exit 0
  [[ -n $zone ]] || exit 0
  texte_place="sur une partition temporaire dans la zone libre choisie (${zone%%:*})"
elif [[ $methode == boucle ]]; then
  texte_place="<b>sans partition</b> : GRUB démarre directement le fichier ISO"
fi

z --question --ok-label="Préparer l'installation" --cancel-label="Annuler" --text="<b>Récapitulatif</b>

Système : <b>$(echappe "$nom")</b>

Sésame va :
  •  $( [[ $choix != iso ]] && echo "télécharger l'image officielle et vérifier son intégrité ;" || echo "utiliser votre fichier ISO ;")
  •  préparer l'installateur $texte_place ;
  •  le lancer au prochain redémarrage, une seule fois.

<b>Sauvegardez vos fichiers importants</b> avant d'installer un système.
Votre mot de passe administrateur va être demandé." || exit 0

if ! lancer_root "${options[@]}" --methode "$methode" --zone "$zone"; then erreur_fenetre; exit 1; fi

z --info --ok-label="Continuer" --text="<b>Tout est prêt !</b>

L'installateur de <b>$(echappe "$nom")</b> démarrera au prochain redémarrage.

Pendant l'installation :
  •  pour garder votre système actuel : « Installer à côté de… » (double démarrage) ;
  •  ne supprimez pas la partition SESAME si elle existe ;
  •  ensuite, rouvrez Sésame et cliquez sur « Nettoyer ».

Si le menu GRUB s'affiche, choisissez « Sesame - … ».
Si le PC refuse de démarrer l'installateur, désactivez « Secure Boot » dans le BIOS/UEFI."
redemarrer
