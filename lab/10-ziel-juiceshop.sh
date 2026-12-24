#!/usr/bin/env bash
# ArtexLab: OWASP Juice Shop als Ziel in die VM bringen (läuft auf dem Windows-Host in Git-Bash, VM muss laufen).
# Der Host hat kein Docker und die VM kein Internet: crane (Prüfsumme fest) lädt das Image (Digest fest) als Archiv,
# scp bringt es in die VM, dort `docker load`. Voraussetzung: Ziel-Netz aus 08-ziel-printshop.sh.
# Danach Ausbruchsprobe VM und Ziel-Netz wiederholen (0 Lücken).
set -euo pipefail
LAB_DIR="$(cd "$(dirname "$0")" && pwd)"
DATEN="$LAB_DIR/../data/ArtexLab"
VM=lab@10.66.0.10
OPT=(-i D:/Dev/ARTEX/data/ArtexLab/ssh/id_ed25519 -o UserKnownHostsFile=D:/Dev/ARTEX/data/ArtexLab/ssh/known_hosts -o StrictHostKeyChecking=yes -o BatchMode=yes -o ConnectTimeout=10)
SSH=(/c/Windows/System32/OpenSSH/ssh.exe "${OPT[@]}")
SCP=(/c/Windows/System32/OpenSSH/scp.exe "${OPT[@]}")

VERSION=v20.5.0
# linux/amd64-Manifest von bkimminich/juice-shop:v20.5.0 (Docker Hub, 24.12.2026)
DIGEST=sha256:9a34691e6ea8fb401ec380cefa3fa1e56b492095a14fcda5ec319378768f1da0
CRANE_URL=https://github.com/google/go-containerregistry/releases/download/v0.22.1/go-containerregistry_Windows_x86_64.tar.gz
CRANE_SHA=0e073ea8192c3b8442ec8aaf44d53c1050a09084669fae3a6ceb0f2026cf8b21

# Zuerst die VM prüfen, damit ohne sie nichts geladen wird
"${SSH[@]}" "$VM" 'systemctl is-active --quiet artexlab-ziele.service' ||
  { echo "FEHLER VM nicht erreichbar oder Ziel-Netz-Dienst nicht aktiv" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
CRANE="$DATEN/werkzeuge/crane-v0.22.1.exe"
if [ ! -f "$CRANE" ]; then
  curl -fsSL -o "$TMP/crane.tar.gz" "$CRANE_URL"
  echo "$CRANE_SHA *$TMP/crane.tar.gz" | sha256sum -c -
  tar -xzf "$TMP/crane.tar.gz" -C "$TMP" crane.exe
  mkdir -p "$DATEN/werkzeuge"
  mv "$TMP/crane.exe" "$CRANE"
fi

# crane prüft den Inhalt gegen den Digest
"$CRANE" pull --platform linux/amd64 "bkimminich/juice-shop@$DIGEST" "$(cygpath -m "$TMP")/juiceshop.tar"

"${SSH[@]}" "$VM" 'mkdir -p ~/ziele/juiceshop'
"${SCP[@]}" "$LAB_DIR/ziele/juiceshop/compose.yml" "$(cygpath -m "$TMP")/juiceshop.tar" "$VM:ziele/juiceshop/"
# Beim Laden per Digest vergibt crane den Tag «i-was-a-digest»; darum den gemeldeten Namen übernehmen
"${SSH[@]}" "$VM" "set -e
  cd ~/ziele/juiceshop
  geladen=\$(docker load -q -i juiceshop.tar | sed -n 's/^Loaded image: //p')
  test -n \"\$geladen\"
  docker tag \"\$geladen\" artexlab/juice-shop:$VERSION
  rm juiceshop.tar
  echo '$VERSION $DIGEST' > STAND
  docker compose -p ziel-juiceshop up -d --force-recreate
  # Absender 10.66.0.10: sonst wäre er 10.99.0.10 und die Antwort fiele in die INPUT-Sperre auf 10.99.0.0/24
  for _ in \$(seq 60); do
    if curl -fsS --interface 10.66.0.10 -o /dev/null --max-time 3 http://10.99.0.10:8081/ 2>/dev/null; then
      docker compose -p ziel-juiceshop ps --format '{{.Name}} {{.Status}} {{.Ports}}'
      exit 0
    fi
    sleep 2
  done
  echo 'FEHLER Juice Shop antwortet nicht auf 10.99.0.10:8081' >&2
  docker compose -p ziel-juiceshop logs --tail 30 >&2
  exit 1"
