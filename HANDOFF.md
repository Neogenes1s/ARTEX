<!-- RESUME -->
## RESUME (Stand 2026-12-24, Branch `lab`)

**Goal:** Abgeschottete Pentest-Umgebung, in der ARTEX unsere eigenen Apps prüft und echte Befunde liefert, ohne dass etwas aus der Sandbox ausbricht (Fork Neogenes1s/ARTEX). Meilensteine: `docs/playbook.md` (1–5 ✅, 6 in Arbeit: Modell-Qualität an OWASP Juice Shop).
Aufbau, Belege und Skripte im Detail: `lab/PLAN.md`. Lehren: `docs/fallen.md`. Verlauf: `docs/journal.md`.

**Stand**
- Kopf: Branch `lab` (Commit siehe `git log -1`), gepusht nach `origin/lab`; `main` unverändert.
- Proben: `bash lab/proben/skripte.sh` → 0 Fehler; `python -I lab/proben/test_llm_filter.py` → 12/12 (lokale Mock); gegen den
  echten Port (`ARTEXLAB_FILTER_ZIEL=10.66.0.1:1234`) → 12 getestet, 7 übersprungen (brauchen die Mock); Ausbruchsprobe VM und Ziel-Netz → 0 Lücken.
- Stand nach Pentest 1 (Verlauf in `docs/journal.md`): VM `artex-lab` (Hyper-V, 10.66.0.10) auf Prüfpunkt
  `sauber 2026-12-10 10:41` zurückgesetzt — **kein Auftrag** (DB sauber), Login eingerichtet, VM aus (nach dem Start 4 Container: ARTEX-Panel
  http://10.66.0.10:8787, Ziel PrintShop_one e76e8a8a auf 10.99.0.10:8080). LM Studio `qwen/qwen3.8-27b` (32k, GPU), derzeit nicht als geladen geprüft, hinter
  dem LLM-Filter (`ArtexLab-LLM-Filter`, 127.0.0.1:1236, portproxy 10.66.0.1:1234, fail-closed). **Filter-Autostart nach Neustart
  gemessen (startet selbst; lädt kein Modell).** Durch den Reset wieder AUS: browser-MCP-Freigabe und Traffic-Capture (bei neuem
  Auftrag neu setzen). Host-LAN jetzt 192.168.1.10 / GW 192.168.1.1.
- **Projektablage ab 22.12.:** aktive Projekte unter `D:/Dev/<Projekt>`; ARTEX ist `D:/Dev/ARTEX`, Lab-Daten (SSH-Schlüssel,
  Logs) unter `D:/Dev/ARTEX/data/ArtexLab`. Pfade C:/→D:/ in `lab/*` und RESUME umgestellt (23.12. mit-committet).
- **23.12. Sicherheits-Fix (Auftrag Sicherheitslage-Sitzung):** es-toolkit im web-Lockfile 1.49.0 → 1.53.1
  (CVE-2026-144776 / GHSA-mc5p-3gj7-h877, CVSS 8.1, nur Lockfile). Probe `web/scripts/lockfile-security.test.mjs` (vorher rot,
  nachher grün), als `test:lockfile-security` in `ci.yml`. Prüfer sonnet ohne HIGH. Commits 0a5bba0, f1437b2 auf origin/lab.
- **24.12. gemessen:** Rechner neu gestartet (Boot 23.12. 15:44), VM `artex-lab` aus, Aufgabe `ArtexLab-LLM-Filter` läuft mit D:-Pfaden.
  Nach dem Umzug nach D: gemessen (VM danach wieder aus): VM-Start SSH nach 78 s, 4 Container, Panel 200; Ausbruchsprobe VM und
  Ziel-Netz 0 Lücken; Filter-Probe 12/12 (Mock) und am echten Port 5 grün, 7 übersprungen. Modell nicht geladen (GPU bei Comfy).
  **Für den Lauf:** VM starten (`Start-VM -Name artex-lab`), warten bis SSH/Docker oben, Modell laden
  (`lms load qwen/qwen3.8-27b --gpu max -c 32768 --identifier qwen/qwen3.8-27b --yes`), Filter-Probe. Dann Meilenstein 6 (Juice Shop).
- Selbsteinsatz (letzte 7 Tage):
  - Oberfläche: Gestaltung vor erster Änderung in 8 von 28 Aufträgen, dazu 15 mit Gestaltung früher in der Sitzung (Ziel ≥ 80 %)
  - Gedächtnis: Recall in 374 Aufträgen, passend 213, genutzt 0 (0 %) (nur Beobachtung); gezielte Suche in 3 von 142 Sitzungen
  - Spezialisten: superpowers je Sitzung mit Änderungen ausser Doku 0,4 (Ziel ≥ 1); Skill/Agent 379, davon ohne Zuruf 335
  - Weiche: 117 Hinweise, 55 befolgt (47 %) (Ziel ≥ 80 %)
  - Code-Commits mit Prüfung: 104 von 105 (99 %) (Ziel ≥ 80 %); Doku-Commits: 361

**Nächste Schritte (Meilenstein 6) — Ziel entschieden: OWASP Juice Shop**
1. **Vor dem Bau:** advisor-Gegenprüfung des Ansatzes nachholen (Sparstufe, Woche 84 % am 24.12., Reset 27.12. 10:00). Codex: Limit-Bremse
   sagt gesperrt, `arbeitsweise.md` sagt frei seit 19.12.; bis zur Klärung durch die Leitung nicht nutzen. **Skript vorbereitet (24.12.):**
   `bash lab/10-ziel-juiceshop.sh` mit `lab/ziele/juiceshop/compose.yml` (v20.5.0, Digest fest, 10.99.0.10:8081, Netz 10.98.20.0/24).
   Der Host hat kein Docker, darum lädt `crane` (17 MB, Prüfsumme fest) das Image (119 MB); beides noch nicht geladen. Gemessen: shellcheck,
   Abbruch bei ausgeschalteter VM ohne Download. **Ungemessen:** Download, `docker load`, Start der App. Danach Proben VM und Ziel-Netz (0 Lücken).
   **Für den advisor:** (a) Juice Shop listet seine Lücken selbst unter `/api/Challenges`; liest ARTEX das, misst der Lauf Abschreiben statt
   Finden. (b) 15 von 118 Challenges sind unter Docker abgeschaltet (`disabledEnv`, `safetyMode: auto`), messbar sind also höchstens 103.
2. VM nur für den Lauf hochfahren (Leitung 12.12.: nicht im Leerlauf laufen lassen): `Start-VM`, Modell laden, Filter-Probe. Im
   Panel «Traffic capture» ein, browser-MCP neu freigeben (beide durch den Reset aus). Auftrag anlegen (Goal nennt die URL), zwei
   Freigaben (Egress + Scope), begleiten. Nur `executed-live`-Befunde zählen (`docs/fallen.md`).
3. **Messen:** Juice-Shop-Challenges sind dokumentiert (eingebautes Scoreboard). Trefferquote von `qwen3.8-27b` = wie viele der
   bekannten Lücken ARTEX echt belegt vs. erfindet. Bericht wie Pentest 1, dann VM auf Prüfpunkt zurück.

**Annahmen (Berater/Leitung, Veto des Inhabers möglich):**
- **Übungs-App = OWASP Juice Shop** (Leitung 12.12. delegierte den Entscheid). Grund: umfangreiche dokumentierte Lückenliste mit
  Challenge-Scoreboard (ideal zum Messen der Trefferquote), offline als Docker-Image in die abgeschottete VM bringbar, echtes
  HTTP-Backend (Node) — anders als PrintShop (`file://`), das ARTEX nicht sinnvoll testen kann. Alternative DVWA verworfen (kein
  Scoreboard, älter). advisor soll dies vor dem Bau bestätigen.
- **Modell-Autoload = nein (bei Bedarf manuell)** (Leitung 12.12. bestätigt). Grund: 17 GB VRAM je Login würden Comfy auf demselben
  Rechner behindern; die VM läuft ohnehin nur bei einem Auftrag, das Modell wird dann manuell geladen. Kein Änderungsbedarf am
  Autostart-Skript.

**Offen beim Inhaber:**
- Zum Lesen, 24.12.: `docs/berichte/2026-12-24-stand-fuer-inhaber.md` (Antwort auf «Besteht Handlungsbedarf?», zwei Annahmen zu MS6 mit Veto,
  Widerspruch bei der Codex-Freigabe). Empfehlung: Annahmen so lassen.

**Entscheide (je eine Zeile)**
- Hyper-V-VM statt WSL2/Docker Desktop: eigener Kernel, kein Host-Laufwerk; WSL teilt die VM mit ScriptLens (Berater, 10.12.).
- Lokales Modell (LM Studio) statt API-Key: keine Kosten ausserhalb des Abos.
- LLM-Port nur über Filter (zwei Pfade, Modell-Freigabeliste), fail-closed: LM Studio hatte WebSocket-Steuerkanäle offen.
- Ziel-Apps auf Dummy-Adresse 10.99.0.10 (Ports 8080–8099), Ziel-Netze 10.98.0.0/16 ohne eigene Verbindungen.
- Panel-Sprache: nur erste Browser-Sprache zählt, sonst Englisch; Deutsch entfällt (Inhaber 10.12.: «englisch reicht uns»).

**Befehle**
- Proben: `bash lab/proben/skripte.sh` · `python -I lab/proben/test_llm_filter.py` · gegen den echten Port `ARTEXLAB_FILTER_ZIEL=10.66.0.1:1234 python -I lab/proben/test_llm_filter.py`
- VM: `ssh -i D:/Dev/ARTEX/data/ArtexLab/ssh/id_ed25519 -o UserKnownHostsFile=D:/Dev/ARTEX/data/ArtexLab/ssh/known_hosts lab@10.66.0.10`; Ausbruchsprobe dort `bash ~/04-ausbruchsprobe.sh <Host-LAN-IP> <Gateway>` — die beiden Argumente sind die aktuelle Host-LAN-IP und ihr Gateway (zuletzt 192.168.1.10 / 192.168.1.1; wechselt mit dem Netz, per `Get-NetRoute 0.0.0.0/0` ermitteln).
- Modell laden: `lms load qwen/qwen3.8-27b --gpu max -c 32768 --identifier qwen/qwen3.8-27b --yes`
