<!-- RESUME -->
## RESUME (Stand 2026-12-10, Branch `lab`)

**Goal:** Abgeschottete Pentest-Umgebung, in der ARTEX unsere eigenen Apps prüft und echte Befunde liefert, ohne dass etwas aus der Sandbox ausbricht (Fork Neogenes1s/ARTEX). Meilensteine: `docs/playbook.md` (1–5 ✅, 6 offen: Modell-Qualität an Übungs-App).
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
  - Oberfläche: Gestaltung vor erster Änderung in 6 von 14 Aufträgen, dazu 7 mit Gestaltung früher in der Sitzung (Ziel ≥ 80 %)
  - Gedächtnis: Recall in 427 Aufträgen, passend 300, genutzt 0 (0 %) (nur Beobachtung); gezielte Suche in 3 von 264 Sitzungen
  - Spezialisten: superpowers je Sitzung mit Änderungen ausser Doku 0,6 (Ziel ≥ 1); Skill/Agent 327, davon ohne Zuruf 255
  - Weiche: 82 Hinweise, 43 befolgt (52 %) (Ziel ≥ 80 %)
  - Code-Commits mit Prüfung: 169 von 169 (100 %) (Ziel ≥ 80 %); Doku-Commits: 538

**Nächste Schritte (Meilenstein 6)**
1. Modell-Qualität an einer Übungs-App mit **bekannten** Lücken messen (nicht an PrintShop — zu wenig Angriffsfläche, und ARTEX
   testet nur den Dev-Server). Ziel-App wählt der Inhaber (s. «Offen beim Inhaber»). Ablauf wie Pentest 1: App als Container ins
   Ziel-Netz (10.98.0.0/16 → 10.99.0.10:808x), Auftrag anlegen, zwei Freigaben, begleiten, Befunde gegen die bekannten Lücken messen.
2. Beim nächsten Auftrag: in System-Einstellungen «Traffic capture» einschalten und den browser-MCP neu freigeben (beide durch den
   Reset wieder aus); dann greifen echte Browser-/DOM-Tests. Beobachtung: nur `executed-live`-Befunde zählen (`docs/fallen.md`).
3. Filter nach Neustart: erledigt (startet selbst). Offen nur noch die Entscheidung, ob die Anmelde-Task auch das Modell laden soll
   (`lms load`, ~17 GB VRAM je Login auf dem Comfy-Rechner) oder bei Bedarf manuell — s. «Offen beim Inhaber».

**Offen beim Inhaber:**
- Meilenstein 6: (a) Welche Übungs-App mit bekannten Lücken fürs Qualitäts-Messen? (Empfehlung: eine kleine, offline lauffähige
  wie «Juice Shop» oder ein eigenes Mini-Vuln-Beispiel.) (b) Soll die Filter-Anmelde-Task das Modell automatisch laden (17 GB VRAM
  je Login, teilt sich den Rechner mit Comfy) oder bei Bedarf manuell (Empfehlung: bei Bedarf)? Datum 2026-12-10.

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
