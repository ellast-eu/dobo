#!/usr/bin/env bash
# Crée TA clé de signature Android, une seule fois, et la confie à GitHub.
# Repris de l'Atelier JDR (app/scripts/creer-cle-android.sh). Guide : docs/SIGNATURE.md
#
# Tant que cette clé n'existe pas, GitHub signe les APK avec android/cle-test.p12,
# une clé de TEST au mot de passe public : suffisant pour essayer l'appli, pas pour la diffuser.
#
# Android n'installe une mise à jour que si elle porte la même signature que l'application
# en place : passer de la clé de test à ta clé oblige à désinstaller une fois l'appli
# (la progression locale est alors perdue). Ensuite, garde une copie de ta clé et de son
# mot de passe hors de l'ordinateur (gestionnaire de mots de passe) : perdue, elle oblige
# à désinstaller l'application sur chaque appareil.
#
# Usage, depuis le dossier du projet :  ./tools/creer_cle_android.sh
set -euo pipefail
R="$(cd "$(dirname "$0")/.." && pwd)"
CLE="$R/android/cle-android.p12"
B64="$R/android/cle-android.p12.b64.txt"
[[ -e "$CLE" ]] && { echo "$CLE existe déjà : je n'écrase pas une clé."; exit 1; }
command -v keytool >/dev/null || { echo "Il faut keytool (Java 17) : sudo apt install openjdk-17-jdk-headless   (Fedora : sudo dnf install java-17-openjdk-headless)"; exit 1; }

read -rsp "Mot de passe de la clé (12 caractères au moins) : " MDP; echo
[[ ${#MDP} -ge 12 ]] || { echo "Trop court."; exit 1; }
read -rsp "Retape-le : " MDP2; echo
[[ "$MDP" == "$MDP2" ]] || { echo "Les deux saisies diffèrent."; exit 1; }

keytool -genkeypair -storetype PKCS12 -keystore "$CLE" -alias dobo -keyalg RSA -keysize 4096 -validity 10950 \
  -storepass "$MDP" -keypass "$MDP" -dname "CN=Dobo, O=ellast.eu, C=FR" 2>/dev/null
chmod 600 "$CLE"
echo "Clé créée : $CLE (ignorée par git)."
echo "Empreinte SHA-256 (à noter avec la sauvegarde) :"
keytool -list -v -keystore "$CLE" -storepass "$MDP" -alias dobo 2>/dev/null | grep -m1 "SHA256" || true

if command -v gh >/dev/null && gh auth status >/dev/null 2>&1; then
  read -rp "La confier à GitHub (secrets ANDROID_CLE_B64 et ANDROID_CLE_MDP du dépôt) ? [o/N] " R2
  if [[ "$R2" == o* || "$R2" == O* ]]; then
    base64 -w0 "$CLE" | gh secret set ANDROID_CLE_B64 --repo ellast-eu/dobo
    printf '%s' "$MDP" | gh secret set ANDROID_CLE_MDP --repo ellast-eu/dobo
    echo "Secrets enregistrés : le prochain APK de GitHub sera signé avec cette clé."
    exit 0
  fi
fi
# Sans gh : contenu à coller dans l'interface web de GitHub.
base64 -w0 "$CLE" > "$B64"
chmod 600 "$B64"
cat <<EOF

Sans l'outil gh, ajoute les deux secrets à la main :
  https://github.com/ellast-eu/dobo/settings/secrets/actions  ›  New repository secret
  1. Nom ANDROID_CLE_B64  —  valeur : tout le contenu de $B64
  2. Nom ANDROID_CLE_MDP  —  valeur : le mot de passe que tu viens de choisir
Puis supprime $B64 (rm "$B64").
EOF
echo "Sauvegarde $CLE et le mot de passe hors de l'ordinateur."
