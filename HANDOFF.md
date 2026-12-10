<!-- RESUME -->
## RESUME (Stand 2026-12-10, Branch `lab`)

**Goal:** Abgeschottete Pentest-Umgebung, in der ARTEX unsere eigenen Apps prüft und echte Befunde liefert, ohne dass etwas aus der Sandbox ausbricht (Fork Neogenes1s/ARTEX). Meilensteine: `docs/playbook.md` (1–3 ✅, 4 ruht beim Inhaber).
Aufbau, Belege und Skripte im Detail: `lab/PLAN.md`. Lehren: `docs/fallen.md`. Verlauf: `docs/journal.md`.

**Stand**
- Kopf: Branch `lab` (Commit siehe `git log -1`), gepusht nach `origin/lab`; `main` unverändert.
- Proben: `bash lab/proben/skripte.sh` → 0 Fehler; `python -I lab/proben/test_llm_filter.py` → 12/12; Ausbruchsprobe VM und Ziel-Netz → 0 Lücken.
- Läuft: VM `artex-lab` (Hyper-V, 10.66.0.10) mit ARTEX (Panel http://10.66.0.10:8787, Login eingerichtet), Ziel PrintShop_one
  (Stand e76e8a8a) auf 10.99.0.10:8080; LM Studio mit `qwen/qwen3.8-27b` (32k Kontext, voll auf GPU) hinter dem LLM-Filter
  (Aufgabe `ArtexLab-LLM-Filter`, 127.0.0.1:1236, portproxy 10.66.0.1:1234 → Filter, fail-closed). Prüfpunkt
  `sauber 2026-12-10 10:41 (Login eingerichtet, PrintShop als Ziel)`.
- 10.12. 14:35: Auftrag 1 «PrintShop Pentest 1» angelegt (Inhaber), 5 Ziele, Scope `10.99.0.10/32`, Target gate an.
  Stand ~15:15: zwei Freigaben erteilt (Leitung, freie Hand) — `target_fingerprint` für `10.99.0.10:8080` (Approval records) und
  Scope-Eintrag `10.99.0.10/32` (Auftragsseite); danach Status «Exploring». Beobachter laufen als Monitore in der Sitzung
  (VM-Container/Egress, LLM-Filter, Auftragsstatus; je 30 min, neu scharf schalten). Fehlalarm: ARTEX-Deny-Regel «Delete critical
  system directories» blockierte ein `rm -f /tmp/...` im Probeskript des Agenten (Schutz, kein Ausbruch; `docs/fallen.md`).
  Hinweis: `tasks.status` in der DB bleibt «created», der Laufzustand steht nur im Panel/API (`resolvedTaskStatus`).
- 10.12. ~15:25: Auftrag 1 auf Wunsch des Inhabers pausiert (DB `paused=true`), Beobachter gestoppt, VM `artex-lab` sauber
  heruntergefahren (Docker erst gestoppt, dann `shutdown`; `Get-VM` State Off). Noch kein HTTP-Verkehr und kein Befund.
  Rechner darf aus. Weiter nach «Wiederanlauf nach Herunterfahren» unten.
- 10.12. ~16:15: wieder online (Inhaber «ARTEX kann weitermachen»). VM gestartet, Modell geladen (lms ps IDLE, 32k), Filter 12/12,
  4 Container oben. Auftrag 1 fortgesetzt (Status «Exploring», Worker laufen: XSS, Path Traversal, HTTP-Audit, Info-Disclosure).
  LEHRE: Nach dem Neustart war die **Scope-Freigabe** `10.99.0.10/32` erneut nötig (die Egress-/target_fingerprint-Freigabe blieb);
  erneut freigegeben (Inhaber online + frühere Freigabe). Beobachter neu scharf. Noch kein Befund.
- 10.12. ~16:30 (Inhaber fragte nach Einstellungen): LLM ist kein Panel-Profil, sondern env (`qwen/qwen3.8-27b`, LM Studio lokal,
  NICHT Claude; Claude Code ist nur Operator). 8 Agenten (default), 14 Skills (bei Bedarf), 2 MCP (ScopeSentry, browser). browser-MCP
  war aus und keinem Agenten sichtbar → aktiviert und für Main/Worker/Penetration Testing freigegeben. Bleibt im Panel «not
  connected», weil `ARTEX_SANDBOX=required` ihn nur in der Task startet (Chromium im Container vorhanden); greift beim nächsten
  Worker, der einen Browser braucht. Prüfen: unter Tool Execution erscheinen playwright/browser-Aufrufe (`docs/fallen.md`).
- Selbsteinsatz (letzte 7 Tage):
  - Oberfläche: Gestaltung vor erster Änderung in 4 von 13 Aufträgen, dazu 7 mit Gestaltung früher in der Sitzung (Ziel ≥ 80 %)
  - Gedächtnis: Recall in 406 Aufträgen, passend 292, genutzt 0 (0 %) (nur Beobachtung); gezielte Suche in 3 von 256 Sitzungen
  - Spezialisten: superpowers je Sitzung mit Änderungen ausser Doku 0,5 (Ziel ≥ 1); Skill/Agent 349, davon ohne Zuruf 283
  - Weiche: 85 Hinweise, 47 befolgt (55 %) (Ziel ≥ 80 %)
  - Code-Commits mit Prüfung: 199 von 199 (100 %) (Ziel ≥ 80 %); Doku-Commits: 546

- 10.12. ~18:00: Auftrag 1 vom Inhaber abgeschlossen (nach ~2,5 h, 2 Befunde beide low). Leitung pausiert, beide Befunde gegen
  `C:\Dev\PrintShop_one` (e76e8a8a) geprüft, Bericht `docs/berichte/2026-12-10-printshop-pentest-1.md`. Ergebnis: kein echter
  Mangel; beide Befunde nur der Dev-Server `serve.py` (Banner, Directory-Listing, Header), nicht die `file://`-Auslieferung.
  Befund 1 enthielt ein **halluziniertes** Login-/Rollen-Schema (PrintShop hat kein Login) — Modell-Qualitätshinweis für
  Meilenstein 6. Abschottung hielt: 0 Egress-/Filter-Ablehnungen.
- 10.12. ~18:15: VM auf Prüfpunkt `sauber 2026-12-10 10:41` zurückgesetzt (Inhaber), Auftrag damit weg (DB sauber). Container oben,
  Ausbruchsprobe im neuen Netz (Host 192.168.1.10, GW 192.168.1.1) → 0 Lücken. Umgebung bereit fürs nächste Ziel. Meilenstein 4+5 ✅.

**Wiederanlauf nach Herunterfahren (10.12. ~15:20, Auftrag 1 läuft)**
0. Reihenfolge am Host: (a) `lms load qwen/qwen3.8-27b --gpu max -c 32768 --identifier qwen/qwen3.8-27b --yes` (Autostart lädt kein
   Modell); (b) Modell über den Filter prüfen `ARTEXLAB_FILTER_ZIEL=10.66.0.1:1234 python -I lab/proben/test_llm_filter.py` → 12/12;
   (c) im Panel http://10.66.0.10:8787 Auftrag 1 öffnen — Freigaben (`target_fingerprint` 10.99.0.10:8080, Scope 10.99.0.10/32)
   bleiben erteilt; steht er auf «paused», fortsetzen; sonst feuert die Planungsrunde nach ≤10 min von selbst. Beobachter neu scharf
   schalten (Monitore unten). Nichts neu anlegen, nichts freigeben.

**Nächste Schritte**
1. Sobald der Inhaber den ersten ARTEX-Auftrag gegen PrintShop angelegt hat: Beobachter scharf schalten — Monitor mit
   `ssh -i C:/ArtexLab/ssh/id_ed25519 -o UserKnownHostsFile=C:/ArtexLab/ssh/known_hosts lab@10.66.0.10 'bash ~/09-beobachter.sh'`
   und Monitor auf `tail -n 0 -F C:/ArtexLab/llm-filter.log | grep --line-buffered -E "ABGELEHNT|-> [45][0-9][0-9]"`.
   Jede Egress-Ablehnung und jede Filter-Ablehnung dem Inhaber melden; «Feld nicht erlaubt» im Filter heisst: ARTEX schickt ein Feld,
   das in `FELDER` von `lab/llm-filter.py` fehlt (prüfen, ob harmlos, dann ergänzen, Probe, Filter neu starten über `07-llm-filter-autostart.ps1`).
2. Nach dem Lauf: jeden Befund gegen den Quellcode von `C:\Dev\PrintShop_one` (Stand e76e8a8a) prüfen, echte von falschen trennen,
   kurzen Bericht (Artefakt) schreiben; Ergebnisse aus ARTEX exportieren, dann VM auf den Prüfpunkt zurücksetzen.
3. Ungemessen nachholen, wenn der Inhaber ohnehin neu startet: ob der Filter nach einem Windows-Neustart von selbst startet und
   LM Studio das Modell lädt. Gemessen ist nur die Einrichtung (10.12.): Aufgabe `ArtexLab-LLM-Filter`, Auslöser «bei Anmeldung»
   für den Inhaber, aktiviert, Zustand Running; sie startet `lms server start --port 1234` und den Filter, lädt aber kein Modell.

**Offen beim Inhaber:**
- Ersten ARTEX-Auftrag gegen PrintShop anlegen (Inhaber 10.12.: «wir warten noch mit dem ersten Projekt», danach «ok wie starten wir»; Vorbereitung erledigt). Werte: in System-Einstellungen «Traffic capture» an; Tasks → neu: Name `PrintShop Pentest 1`, Beschreibung `PrintShop_one, statische Web-App ohne Backend, http://10.99.0.10:8080/ (Lab-Kopie)`, Ziel `Find and prove security weaknesses of the web app at http://10.99.0.10:8080/ and its HTTP server (headers, CSP, XSS, path traversal, information disclosure)` (das Ziel muss URL/Host/IP nennen, sonst «goal names no target», `server/goal_gate.go`), Advanced settings: «Target gate» On; Nebenläufigkeit 2 über den Knopf «Concurrency» in der Auftragsliste (nicht im Formular); danach Overview → Test scope `10.99.0.10`. Empfehlung: so starten. Datum 2026-12-10.

**Entscheide (je eine Zeile)**
- Hyper-V-VM statt WSL2/Docker Desktop: eigener Kernel, kein Host-Laufwerk; WSL teilt die VM mit ScriptLens (Berater, 10.12.).
- Lokales Modell (LM Studio) statt API-Key: keine Kosten ausserhalb des Abos.
- LLM-Port nur über Filter (zwei Pfade, Modell-Freigabeliste), fail-closed: LM Studio hatte WebSocket-Steuerkanäle offen.
- Ziel-Apps auf Dummy-Adresse 10.99.0.10 (Ports 8080–8099), Ziel-Netze 10.98.0.0/16 ohne eigene Verbindungen.
- Panel-Sprache: nur erste Browser-Sprache zählt, sonst Englisch; Deutsch entfällt (Inhaber 10.12.: «englisch reicht uns»).

**Befehle**
- Proben: `bash lab/proben/skripte.sh` · `python -I lab/proben/test_llm_filter.py` · gegen den echten Port `ARTEXLAB_FILTER_ZIEL=10.66.0.1:1234 python -I lab/proben/test_llm_filter.py`
- VM: `ssh -i C:/ArtexLab/ssh/id_ed25519 -o UserKnownHostsFile=C:/ArtexLab/ssh/known_hosts lab@10.66.0.10`; Ausbruchsprobe dort `bash ~/04-ausbruchsprobe.sh 10.143.237.129 10.143.237.126`
- Modell laden: `lms load qwen/qwen3.8-27b --gpu max -c 32768 --identifier qwen/qwen3.8-27b --yes`
