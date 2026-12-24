# Stand für den Inhaber, 24.12.2026

Zusammenfassung der Antworten seit deiner Frage «Besteht Handlungsbedarf, oder wartet ARTEX auf das nächste Projekt?».

**Kurz:** Nichts ist kaputt, es besteht kein dringender Handlungsbedarf. Kein Auftrag läuft, die VM ist aus. Als Nächstes kommt Meilenstein 6.

## Entschieden, Veto möglich
- **Übungs-App:** OWASP Juice Shop. Du hattest «Später entscheiden» gewählt; am 12.12. gab die Leitung den Entscheid weiter.
  Grund: dokumentierte Lückenliste mit Scoreboard und ein echter HTTP-Server. Die vorgesehene Gegenprüfung durch den Berater steht noch aus.
- **Modell beim Anmelden automatisch laden:** nein. Es belegt rund 17 GB Grafikspeicher, den Comfy braucht.

## Zwei Schwachpunkte von ARTEX
- Das lokale Modell erfindet Befunde. Im Pentest 1 nannte es eine Datei und ein Login, die PrintShop nicht hat. Jeder Befund wird darum am Quellcode geprüft.
- ARTEX passt zu Apps mit eigenem Server. PrintShop läuft als `file://`, geprüft wurde nur der Vorschau-Server.

## Seither erledigt
- **Sicherheits-Fix 23.12.:** es-toolkit im web-Lockfile 1.49.0 → 1.53.1 (CVE-2026-144776), mit Probe und CI-Eintrag. Commits `0a5bba0`, `f1437b2`.
  Gemessen ist nur die Lockfile-Probe; Installation und Bau der Oberfläche mit 1.53.1 sind ungemessen.
- **Umzug nach D::** Die Pfadänderungen in `lab/*` stammten nicht aus dieser Sitzung. Sie sind in `10cb025` mitcommittet, auf die Anweisung
  «alles committen», die über die Leitung kam. Durchgesehen wurden dabei nur Umfang und eine Stichprobe des Diffs.
- **Seit dem Umzug ungemessen:** VM-Start, Ausbruchsprobe, Filter-Probe. Das kommt vor dem nächsten Lauf.

## Widerspruch bei Codex
Die Limit-Bremse meldet Codex als gesperrt seit 06.12., `arbeitsweise.md` nennt deine Freigabe vom 19.12. Bis zur Klärung bleibt Codex hier ungenutzt.
