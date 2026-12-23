#!/usr/bin/env bash
# ArtexLab: PrintShop_one als Ziel in die VM bringen (läuft auf dem Windows-Host in Git-Bash).
# Nur der committete Stand von app/ und serve.py (git archive HEAD): keine node_modules, keine ungetrackten Dateien.
set -euo pipefail
LAB_DIR="$(cd "$(dirname "$0")" && pwd)"
QUELLE=${PRINTSHOP_DIR:-/d/Dev/PrintShop_one}
VM=lab@10.66.0.10
SSH=(/c/Windows/System32/OpenSSH/ssh.exe -i D:/Dev/ARTEX/data/ArtexLab/ssh/id_ed25519 -o UserKnownHostsFile=D:/Dev/ARTEX/data/ArtexLab/ssh/known_hosts -o StrictHostKeyChecking=yes -o BatchMode=yes)
SCP=(/c/Windows/System32/OpenSSH/scp.exe -i D:/Dev/ARTEX/data/ArtexLab/ssh/id_ed25519 -o UserKnownHostsFile=D:/Dev/ARTEX/data/ArtexLab/ssh/known_hosts -o StrictHostKeyChecking=yes -o BatchMode=yes)

STAND=$(git -C "$QUELLE" rev-parse --short HEAD)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
git -C "$QUELLE" archive --format=tar -o "$TMP/printshop.tar" HEAD app serve.py
echo "PrintShop_one Stand $STAND: $(tar -tf "$TMP/printshop.tar" | wc -l) Einträge"

"${SSH[@]}" "$VM" 'mkdir -p ~/ziele/printshop ~/ziele/netz'
"${SCP[@]}" "$LAB_DIR/ziele/artexlab-ziele.sh" "$LAB_DIR/ziele/artexlab-ziele.service" "$VM:ziele/netz/"
"${SCP[@]}" "$LAB_DIR/ziele/printshop/compose.yml" "$LAB_DIR/ziele/printshop/ziel-start.py" "$TMP/printshop.tar" "$VM:ziele/printshop/"
"${SSH[@]}" "$VM" "set -e
  sudo install -m 0755 ~/ziele/netz/artexlab-ziele.sh /usr/local/sbin/artexlab-ziele.sh
  sudo install -m 0644 ~/ziele/netz/artexlab-ziele.service /etc/systemd/system/artexlab-ziele.service
  sudo systemctl daemon-reload
  sudo systemctl enable --now artexlab-ziele.service
  cd ~/ziele/printshop
  rm -rf app serve.py && tar -xf printshop.tar && rm printshop.tar
  echo $STAND > STAND
  docker compose -p ziel-printshop up -d
  docker compose -p ziel-printshop ps --format '{{.Name}} {{.Status}} {{.Ports}}'"
