#!/usr/bin/env bash
# ArtexLab-Beobachter: läuft IN der VM während eines ARTEX-Auftrags und meldet je Zeile ein Ereignis:
# - Container der Aufträge (Worker, Egress-Proxy) starten/enden, Panel oder Ziel stirbt
# - jede vom Egress-Proxy abgelehnte oder fehlgeschlagene Verbindung (Versuch ausserhalb des Scopes)
# - jede erlaubte Verbindung zu einem neuen Ziel (einmal je Ziel)
set -u
AUDIT=${ARTEX_AUDIT:-$HOME/ARTEX/data/egress-audit}
FELDER='[(.decision // .action // "?"), (to_entries | map(select(.key | test("host|dst|dest|target|addr|port|reason|error"))) | map("\(.key)=\(.value)") | join(" "))] | join(" ")'
declare -A gesehen zeilen
docker events --filter type=container --format '{{.Action}} {{.Actor.Attributes.name}}' 2>&1 |
  grep --line-buffered -E '^(start|die|oom|kill) ' | grep --line-buffered -E 'artex|ziel|egress|worker' |
  sed -u 's/^/CONTAINER /' &
while true; do
  while IFS= read -r f; do
    n=$(sudo wc -l "$f" | cut -d' ' -f1)
    alt=${zeilen[$f]:-0}
    [ "$n" -gt "$alt" ] || continue
    while IFS= read -r z; do
      kurz=$(printf '%s' "$z" | jq -r "$FELDER" 2>/dev/null) || kurz=${z:0:200}
      case "$kurz" in
        allow*) ziel=${kurz#allow }
                if [ -z "${gesehen[$ziel]:-}" ]; then gesehen[$ziel]=1; echo "EGRESS erlaubt (neu): $ziel"; fi ;;
        *) echo "EGRESS ${kurz:0:300}" ;;
      esac
    done < <(sudo sed -n "$((alt + 1)),${n}p" "$f")
    zeilen[$f]=$n
  done < <(sudo find "$AUDIT" -name '*.jsonl' 2>/dev/null)
  sleep 5
done
