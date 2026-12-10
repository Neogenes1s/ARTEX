# Fallen (ArtexLab)

Lehren aus dem Aufbau der abgeschotteten Pentest-Umgebung (Branch `lab`). Je Eintrag: Auslöser · Fehler · Regel · Beleg.

## 2026-12-10

- **Ein ARTEX-Auftrag mit Target gate braucht ZWEI Freigaben, sonst bleibt die Engine «Idle».** Auslöser: erster Auftrag
  «PrintShop Pentest 1» stand nach dem Anlegen auf «Running», machte aber 0 Anfragen (Engine «Idle», 0 Befunde). Fehler: Bei
  «Network target gate: On» und deny-by-default-Egress muss der Operator (1) unter **Approval records** die `target_fingerprint`-
  Anfrage für `host:port` freigeben UND (2) auf der Auftragsseite den **Scope-Eintrag** `10.99.0.10/32` («Scope approval needed»)
  freigeben. Erst nach beidem wechselt der Status auf «Exploring» («Scope approved. Worker egress opens on the task's next command»).
  Regel: Nach dem Anlegen die Auftragsseite auf «Scope approval needed» und das Dashboard auf «Pending approvals» prüfen, beide freigeben.
  Nachtrag 16:15: Nach einem VM-Neustart kam die **Scope-Freigabe** erneut (deny-by-default), die Egress-/target_fingerprint-Freigabe
  blieb. Also beim Wiederanlauf die Auftragsseite immer auf «Scope approval needed» prüfen und neu freigeben.
- **ARTEX-Regel «Delete critical system directories» blockiert harmloses `rm -f /tmp/...`.** Auslöser: Info-Disclosure-Agent wollte
  ein Probeskript mit `rm -f /tmp/probe_body.bin` schreiben (Write-Tool). Fehler: Das eingebaute Deny-Muster (`db/db.go`,
  `\brm\b[^"'\n]{0,60}["'\s](/|...)`) trifft schon den führenden `/` und lehnte den Write ab (Denied). Das ist Schutz, kein Ausbruch;
  die Regel bleibt. Regel: Beim Auswerten Denied-Einträge mit dieser Regel als Fehlalarm des Agenten einordnen, nicht als Befund.
- **browser-MCP bleibt im Panel «not connected» — das ist korrekt bei `ARTEX_SANDBOX=required`.** Auslöser: Inhaber fragte,
  warum MCP/Skills «nicht eingerichtet» aussehen. Befund: Der seeded browser-MCP (`playwright-mcp --headless --browser chromium`,
  `db/browser_mcp.go`) wird bei `ARTEX_SANDBOX=required` NICHT vom Panel gestartet (`server/mcpdiscover.go:71`: «discovery takes
  place in a task»), weil das Panel nicht in der Sandbox läuft. Er startet erst in der abgeschotteten Task (Worker/Runner-Container),
  wo `playwright-mcp` und Chromium vorhanden sind (geprüft in `artex-artex-1`). Regel: Zum Aktivieren reicht Enable + Sichtbarkeit
  für die testenden Agenten (Main/Worker/Penetration Testing); «not connected» im Panel ist Absicht, kein Fehler. Default war aus und
  keinem Agenten sichtbar — darum nutzte ihn niemand. **Nachtrag:** Enable + Sichtbarkeit leben in der VM-DB. Ein VM-Reset auf einen
  älteren Prüfpunkt macht sie rückgängig (ebenso Traffic-Capture) — nach einem Reset neu setzen, falls gebraucht.
- **Das lokale Modell fabriziert `observed`-Befunde — nur `executed-live` zählt, immer am Quellcode gegenprüfen.** Auslöser:
  Pentest 1 gegen PrintShop. `qwen/qwen3.8-27b` erfand in Befund 1 eine Datei `/js/app.js` samt Inhalt (Login-/Rollen-Schema
  `user:{email,pass,role}`, `isAdmin()`, 401/403) — PrintShop hat weder diese Datei (JS heisst `ps-core.js` …) noch ein Login.
  Der PoC war als **`observed` (planner)** markiert = reine Modell-Behauptung. Befund 2 desselben Laufs, als **`executed-live`
  (worker)** mit Zeitstempel, zeigte `/js/app.js → 404` und korrekte Header per `curl`. Regel: Das Unterscheidungsmerkmal ist
  **`observed` (planner) vs. `executed-live` (worker)**, NICHT evidence vs. summary (das Fabrikat stand im evidence-Feld). Nur
  `executed-live`-PoCs zählen; jeden `observed`-Befund am Quellcode (`git grep` in PrintShop_one e76e8a8a) gegenprüfen.
  Beleg: `docs/berichte/2026-12-10-printshop-pentest-1.md`.
- **ARTEX testet den HTTP-Server, nicht die Auslieferungsform.** PrintShop wird beim Inhaber als `file://` ausgeliefert (kein
  Server); der Lab-Container fährt den Dev-Server `serve.py`. Alle Pentest-1-Befunde (Banner, Directory-Listing, Header) sind
  Eigenschaften von `serve.py`, die in der realen `file://`-Auslieferung nicht existieren. Regel: Bei der Bewertung trennen,
  was zur Auslieferungsform gehört und was nur zum Test-Server; sonst erzeugt man Scheinbefunde.
- **LM Studio ist mehr als eine Inferenz-API.** Auslöser: Gegenprobe des Beraters vor «fertig». Fehler: Der LLM-Port 1234 war
  als «nur Inferenz» geplant, beantwortete aus der VM aber auch die WebSocket-Steuerkanäle `/system`, `/repository`, `/plugins`,
  `/files`, `/runtime` (HTTP 101) und `/api/*`. Regel: Einen Dienst, der aus einer Sandbox erreichbar bleibt, nie direkt freigeben;
  immer einen Filter mit Pfad-Freigabeliste davor, fail-closed (portproxy zeigt auf den Filter, nicht auf den Dienst).
  Beleg: `lab/proben/test_llm_filter.py` gegen 10.66.0.1:1234 vorher rot, danach grün.
- **docker-proxy nimmt veröffentlichte Ports über INPUT an.** Auslöser: Ziel-App auf 10.99.0.10:8080. Fehler: Eine INPUT-Sperre
  «alles auf 10.99.0.0/24» hielt auch die veröffentlichte App ab (DNAT-Zähler 0, INPUT-DROP-Zähler stieg). Regel: Bei Docker 26
  mit userland-proxy Ziel-Ports in INPUT ausdrücklich erlauben, Rest sperren. Beleg: ohne Sperre HTTP 200, mit 000.
- **Absender-Sperre ohne conntrack verwirft Antworten.** Fehler: `INPUT -s 10.98.0.0/16 -j DROP` verwarf die Antworten des Ziels an den
  Host. Regel: Sperren gegen «Ziel baut selbst Verbindungen auf» immer mit `-m conntrack --ctstate NEW`.
- **Offline-Docker-Build scheitert an `# syntax=docker/dockerfile:1`.** Die Zeile lädt ein Build-Frontend aus dem Internet. Regel: in
  der VM ohne Internet mit einer Kopie ohne diese Zeile bauen (`grep -v "^# syntax="`). Basisimages mit Digest kommen aus dem Cache.
- **ARTEX-Spracherkennung nahm die zweite Browser-Sprache.** Schweizer Browser (`de-CH, de, fr…`) bekam Französisch, weil Deutsch fehlt.
  Regel (Fork): nur die erste Browser-Sprache zählt, sonst Englisch. Beleg: `web/scripts/i18n.test.mjs` rot (actual 'fr') → 12/12 grün.
- **PowerShell 5.1: native Ausgabe auf stderr bricht mit `ErrorActionPreference = 'Stop'` ab.** `lms server stop 2>$null` war ein
  Abbruch. Regel: native Befehle mit stderr über `cmd /c "... >nul 2>&1"` aufrufen.
- **`Add-LocalGroupMember -Member` nimmt keine SecurityIdentifier.** Regel: SID zuerst in den Kontonamen übersetzen (`Translate([NTAccount])`).
- **cloud.debian.org leitet weiter.** `curl` ohne `-L` lud eine 302-Seite (392 Bytes); erst die Prüfsumme fiel auf. Regel: `-L` und Prüfsumme immer.
- **Flacher Klon verfolgt nur `main`.** Nach `git clone --depth` fehlte `origin/lab`; das gitleaks-Gatter hielt gepushte Commits für
  ungepusht. Regel: nach dem ersten Push `remote.origin.fetch` um den Branch ergänzen und `git branch -u`.
- **gitleaks meldet den WebSocket-Beispielschlüssel aus RFC 6455** (`generic-api-key`). Regel: Beispielwerte zur Laufzeit erzeugen
  (`base64.b64encode(b"the sample nonce")`), nicht als Literal.
- **WSL2 und Docker Desktop sind keine Sandbox gegen Ausbruch.** Alle WSL-Distros teilen VM und Kernel (hier mit ScriptLens), Root kann
  `C:\` wieder einhängen. Regel: harte Grenze ist eine eigene Hyper-V-VM mit eigenem internem Switch.
