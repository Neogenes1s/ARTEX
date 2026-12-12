<!-- RESUME -->
## RESUME (Stand 2026-12-10, Branch `lab`)

**Goal:** Abgeschottete Pentest-Umgebung, in der ARTEX unsere eigenen Apps prüft und echte Befunde liefert, ohne dass etwas aus der Sandbox ausbricht (Fork Neogenes1s/ARTEX). Meilensteine: `docs/playbook.md` (1–5 ✅, 6 in Arbeit: Modell-Qualität an OWASP Juice Shop).
Aufbau, Belege und Skripte im Detail: `lab/PLAN.md`. Lehren: `docs/fallen.md`. Verlauf: `docs/journal.md`.

**Stand**
- Kopf: Branch `lab` (Commit siehe `git log -1`), gepusht nach `origin/lab`; `main` unverändert.
- Proben: `bash lab/proben/skripte.sh` → 0 Fehler; `python -I lab/proben/test_llm_filter.py` → 12/12 (lokale Mock); gegen den
  echten Port (`ARTEXLAB_FILTER_ZIEL=10.66.0.1:1234`) → 12 getestet, 7 übersprungen (brauchen die Mock); Ausbruchsprobe VM und Ziel-Netz → 0 Lücken.
- Stand nach Pentest 1 (Verlauf in `docs/journal.md`): VM `artex-lab` (Hyper-V, 10.66.0.10) auf Prüfpunkt
  `sauber 2026-12-10 10:41` zurückgesetzt — **kein Auftrag** (DB sauber), Login eingerichtet, 4 Container oben (ARTEX-Panel
  http://10.66.0.10:8787, Ziel PrintShop_one e76e8a8a auf 10.99.0.10:8080). LM Studio `qwen/qwen3.8-27b` (32k, GPU) geladen, hinter
  dem LLM-Filter (`ArtexLab-LLM-Filter`, 127.0.0.1:1236, portproxy 10.66.0.1:1234, fail-closed). **Filter-Autostart nach Neustart
  gemessen (startet selbst; lädt kein Modell).** Durch den Reset wieder AUS: browser-MCP-Freigabe und Traffic-Capture (bei neuem
  Auftrag neu setzen). Host-LAN jetzt 192.168.1.10 / GW 192.168.1.1.
- **Aufbruch 11.12.:** VM `artex-lab` heruntergefahren (State Off). **Bei Ankunft:** VM starten (`Start-VM -Name artex-lab`),
  warten bis SSH/Docker oben (Container starten von selbst), Modell laden (`lms load qwen/qwen3.8-27b --gpu max -c 32768
  --identifier qwen/qwen3.8-27b --yes`), Filter-Probe gegen den echten Port. Erst dann ist die Umgebung wieder einsatzbereit.
- Selbsteinsatz (letzte 7 Tage):
  - Oberfläche: Gestaltung vor erster Änderung in 6 von 16 Aufträgen, dazu 7 mit Gestaltung früher in der Sitzung (Ziel ≥ 80 %)
  - Gedächtnis: Recall in 438 Aufträgen, passend 306, genutzt 0 (0 %) (nur Beobachtung); gezielte Suche in 6 von 251 Sitzungen
  - Spezialisten: superpowers je Sitzung mit Änderungen ausser Doku 0,7 (Ziel ≥ 1); Skill/Agent 362, davon ohne Zuruf 283
  - Weiche: 102 Hinweise, 53 befolgt (52 %) (Ziel ≥ 80 %)
  - Code-Commits mit Prüfung: 171 von 171 (100 %) (Ziel ≥ 80 %); Doku-Commits: 604

**Nächste Schritte (Meilenstein 6) — Ziel entschieden: OWASP Juice Shop**
1. **Vor dem Bau:** advisor-Gegenprüfung des Ansatzes (Stufe-3-Entscheid, von der frischen Sitzung zu holen — in dieser Sitzung
   wegen Handoff-Schwelle übersprungen). Dann Juice-Shop-**Docker-Image offline** beschaffen: auf dem Host (hat Internet)
   `docker pull bkimminich/juice-shop`, `docker save` → per scp in die VM → `docker load` (die VM hat kein Internet). App ins
   Ziel-Netz (10.98.0.0/16) bringen, Port auf **10.99.0.10:8081** veröffentlichen (8080 ist PrintShop), Setup-Skript analog
   `lab/08-ziel-printshop.sh` als `lab/10-ziel-juiceshop.sh`. Ziel-Netz-Regeln und Proben wie bei PrintShop wiederholen (0 Lücken).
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

**Offen beim Inhaber: keine** (die zwei MS6-Entscheide sind als Annahmen getroffen, Veto möglich).

**Entscheide (je eine Zeile)**
- Hyper-V-VM statt WSL2/Docker Desktop: eigener Kernel, kein Host-Laufwerk; WSL teilt die VM mit ScriptLens (Berater, 10.12.).
- Lokales Modell (LM Studio) statt API-Key: keine Kosten ausserhalb des Abos.
- LLM-Port nur über Filter (zwei Pfade, Modell-Freigabeliste), fail-closed: LM Studio hatte WebSocket-Steuerkanäle offen.
- Ziel-Apps auf Dummy-Adresse 10.99.0.10 (Ports 8080–8099), Ziel-Netze 10.98.0.0/16 ohne eigene Verbindungen.
- Panel-Sprache: nur erste Browser-Sprache zählt, sonst Englisch; Deutsch entfällt (Inhaber 10.12.: «englisch reicht uns»).

**Befehle**
- Proben: `bash lab/proben/skripte.sh` · `python -I lab/proben/test_llm_filter.py` · gegen den echten Port `ARTEXLAB_FILTER_ZIEL=10.66.0.1:1234 python -I lab/proben/test_llm_filter.py`
- VM: `ssh -i C:/ArtexLab/ssh/id_ed25519 -o UserKnownHostsFile=C:/ArtexLab/ssh/known_hosts lab@10.66.0.10`; Ausbruchsprobe dort `bash ~/04-ausbruchsprobe.sh <Host-LAN-IP> <Gateway>` — die beiden Argumente sind die aktuelle Host-LAN-IP und ihr Gateway (zuletzt 192.168.1.10 / 192.168.1.1; wechselt mit dem Netz, per `Get-NetRoute 0.0.0.0/0` ermitteln).
- Modell laden: `lms load qwen/qwen3.8-27b --gpu max -c 32768 --identifier qwen/qwen3.8-27b --yes`
