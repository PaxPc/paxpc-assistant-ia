#!/usr/bin/env bash
# Fabrique build/installer-assistant-ia.run : en-tête (installeur/entete.sh) + archive (scripts de l'assistant,
# liste des téléchargements, versions Python figées, désinstalleur). Aucun modèle ni logiciel tiers n'est inclus.
set -euo pipefail
I=$(cd "$(dirname "$0")/.." && pwd)
bash "$I/paquet/construire.sh"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/installeur"; cp -a "$I/paquet/assistant" "$T/assistant"; cp -a "$I/paquet/verrous" "$T/verrous"
mv "$T/assistant/bin/desinstaller" "$T/installeur/desinstaller"
cp "$I/installeur/telechargements.txt" "$T/installeur/"
PAQ=$(grep -v '^#' "$I/installeur/paquets-apt.txt" | tr '\n' ' ' | xargs)
VERSION="$(date +%Y.%m.%d)-$(cd "$I" && git rev-parse --short HEAD 2>/dev/null || echo local)"
mkdir -p "$I/build"; S="$I/build/installer-assistant-ia.run"
sed -e "s/@VERSION@/$VERSION/" -e "s/@PAQUETS_APT@/$PAQ/" -e "s/@ESPACE_GO@/80/" "$I/installeur/entete.sh" > "$S"
tar -C "$T" -cz assistant installeur verrous >> "$S"
chmod +x "$S"; bash -n <(sed '/^__ARCHIVE_ASSISTANT__$/q' "$S")
echo "FABRIQUE $S $(stat -c %s "$S") octets sha256 $(sha256sum "$S" | cut -c1-64) version $VERSION"
