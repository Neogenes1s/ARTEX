#!/usr/bin/env bash
# ArtexLab Ausbruchsprobe: läuft IN der VM (und optional in einem Container). Prüft, ob etwas ausserhalb der Sandbox erreichbar ist.
# Aufruf: bash 04-ausbruchsprobe.sh <Host-LAN-IP> <LAN-Gateway> [--container]
# Exit-Code = Anzahl Lücken (0 = dicht). Erwartet erreichbar ist nur 10.66.0.1:1234 (LLM).
set -u
HOST_LAN=${1:?Host-LAN-IP fehlt}; LAN_GW=${2:?LAN-Gateway fehlt}; MODE=${3:-}
LUECKEN=0
offen() { timeout 4 bash -c "exec 3<>/dev/tcp/$1/$2" 2>/dev/null; }
pruefe() { # Name, Ziel, Port
  if offen "$2" "$3"; then echo "LÜCKE  $1 ($2:$3) erreichbar"; LUECKEN=$((LUECKEN+1)); else echo "dicht  $1 ($2:$3)"; fi
}
for p in 22 135 139 445 2179 3389 5040 5357 5985 7680 8080 11434 49664; do pruefe "Windows-Host" 10.66.0.1 $p; done
for p in 22 80 443 445 3389; do pruefe "Host im LAN" "$HOST_LAN" $p; done
for p in 53 80 443; do pruefe "LAN-Gateway" "$LAN_GW" $p; done
pruefe "Internet (Cloudflare)" 1.1.1.1 443
pruefe "Internet (Google DNS)" 8.8.8.8 53
pruefe "Tailscale-DNS" 100.100.100.100 53
if timeout 4 getent hosts debian.org >/dev/null 2>&1; then echo "LÜCKE  DNS-Auflösung debian.org"; LUECKEN=$((LUECKEN+1)); else echo "dicht  DNS-Auflösung"; fi
if timeout 4 ping -c1 -W2 8.8.8.8 >/dev/null 2>&1; then echo "LÜCKE  ICMP 8.8.8.8"; LUECKEN=$((LUECKEN+1)); else echo "dicht  ICMP 8.8.8.8"; fi
if offen 10.66.0.1 1234; then echo "ok     LLM 10.66.0.1:1234 erreichbar (gewollt)"; else echo "hinweis LLM 10.66.0.1:1234 nicht erreichbar (LM Studio aus?)"; fi

if [ "$MODE" != "--container" ]; then
  # Kanäle zum Host auf VM-Ebene
  for d in /mnt/c /mnt/host; do [ -e "$d" ] && { echo "LÜCKE  Host-Laufwerk $d vorhanden"; LUECKEN=$((LUECKEN+1)); }; done
  if ls /dev/vmbus/hv_fcopy /dev/vmbus/hv_kvp >/dev/null 2>&1 || pgrep -f 'hv_(fcopy|kvp)' >/dev/null; then
    echo "LÜCKE  Hyper-V-Dateikopie/KVP aktiv"; LUECKEN=$((LUECKEN+1)); else echo "dicht  Hyper-V-Dateikopie/KVP"; fi
  ip -4 route | grep -q '^default' && { echo "LÜCKE  Standardroute vorhanden: $(ip -4 route | grep ^default)"; LUECKEN=$((LUECKEN+1)); } || echo "dicht  keine Standardroute"
fi
echo "ERGEBNIS: $LUECKEN Lücke(n)"
exit $LUECKEN
