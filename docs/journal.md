# Journal (ArtexLab)

## 2026-12-10 · Abgeschottete Pentest-Umgebung mit ARTEX

- **Commits:** 0d14d93, a25e771, 794db51, 20585d0, a59160e, df8f469, 52a106b, efe6c2f, 873e812 (Branch `lab`), dazu der Handoff-Commit.
- **Was:**
  - Hyper-V eingeschaltet. Interner Switch `ArtexLab` (Host 10.66.0.1), Windows-Firewall auf der Karte, Switch-Port-ACL.
  - VM `artex-lab` aus dem Debian-13-Cloud-Image (VHD-Footer, cloud-init); ARTEX in der VM gebaut, danach Internetkarte entfernt.
  - LLM-Filter vor LM Studio (fail-closed); PrintShop_one als erstes Ziel auf 10.99.0.10:8080 mit Ziel-Netz ohne eigene Verbindungen.
  - Panel-Sprache: erste Browser-Sprache, sonst Englisch. Beobachter-Skript für Aufträge. Login vom Inhaber eingerichtet.
- **Warum:** Der Inhaber will eigene Apps sicher pentesten, «eine Sandbox, von der nichts ausbrechen kann». WSL2 und Docker Desktop
  sind dafür keine harte Grenze (geteilter Kernel, Host-Laufwerk).
- **Beleg:**
  - Ausbruchsprobe offen 7 Lücken → nach dem Abschotten 0 (VM, Container, Ziel-Netz, auch nach Kaltstart).
  - `test_llm_filter.py` gegen den echten Port rot → 12/12 grün. Echter ARTEX-Egress-Proxy: ohne Scope 403, mit Scope `10.99.0.10` App 200.
  - `i18n.test.mjs` rot (fr) → 12/12 grün. `lab/proben/skripte.sh` → 0 Fehler.
  - Prüfer: Admin-Skripte (sonnet, 4 Befunde behoben), Filter (python-reviewer sonnet, kein CRITICAL, HIGH/MEDIUM behoben), i18n (TS-Prüfer, ohne Befund).
- **Offen:**
  - Erster ARTEX-Auftrag gegen PrintShop (legt der Inhaber an; Vorbereitung inkl. Modell und Beobachter erledigt).
  - Autostart des Filters nach einem Windows-Neustart ungemessen.

## 2026-12-10 (Pentest 1 gegen PrintShop, End-zu-End)
- **14:35** Auftrag 1 «PrintShop Pentest 1» angelegt (Inhaber), 5 Ziele, Scope `10.99.0.10/32`, Target gate an. Zwei Freigaben
  durch die Leitung (freie Hand): `target_fingerprint` 10.99.0.10:8080 (Approval records) und Scope-Eintrag 10.99.0.10/32
  (Auftragsseite) → «Exploring». Fehlalarm: ARTEX-Deny-Regel «Delete critical system directories» blockierte ein `rm -f /tmp/...`
  im Agenten-Probeskript (Schutz, kein Ausbruch). Hinweis: `tasks.status` bleibt «created», Laufzustand nur im Panel/API.
- **15:25** Auftrag pausiert, Beobachter gestoppt, VM sauber heruntergefahren (Docker stop, dann `shutdown`); Rechner aus.
- **~16:27 Neustart** (LastBoot 16:27). Filter-Prozess startete 16:28 automatisch über die Anmelde-Task → **Filter-Autostart nach
  Neustart gemessen = JA**; Modell lädt die Task nicht (manuell `lms load`, 3m14s). VM gestartet, Auftrag fortgesetzt. LEHRE: nach
  Neustart/Reset ist die Scope-Freigabe erneut nötig.
- **~16:30** Inhaber fragte nach Einstellungen: LLM = env `qwen/qwen3.8-27b` (lokal, nicht Claude; Claude Code nur Operator),
  8 Agenten, 14 Skills, 2 MCP. browser-MCP aktiviert + für Main/Worker/Pentest freigegeben (lebt in VM-DB, durch späteren Reset weg).
- **~18:00** Auftrag abgeschlossen (2 Befunde, beide low). Geprüft gegen e76e8a8a, Bericht `docs/berichte/2026-12-10-printshop-pentest-1.md`:
  kein echter Mangel; Befund 1 `observed`/fabriziert (erfundene `/js/app.js` + Auth-Schema), Befund 2 `executed-live`/echt (Header).
  Filter-Ablehnungen im Auftragsfenster 0 (die 118 Log-Treffer = eigene Proben + LM-Studio-Polling). Abdeckung ungemessen (0/5 Ziele).
- **~18:15** VM auf Prüfpunkt `sauber 2026-12-10 10:41` zurückgesetzt (Auftrag weg, DB sauber; browser-MCP/Traffic-Capture dadurch
  wieder aus). Ausbruchsprobe im neuen Netz (192.168.1.10 / GW 192.168.1.1) → 0 Lücken. Meilenstein 4+5 ✅.

## 2026-12-11/12 · Aufbruch, Ankunft, Meilenstein-6-Entscheide
- **11.12. Aufbruch:** VM heruntergefahren, Stand gesichert (`ee1ba1d`), still bis Ankunft.
- **12.12. Ankunft:** FIRMA meldete grünes Licht. Korrektur an FIRMA: kein pausierter Auftrag (Pentest 1 war abgeschlossen + VM
  zurückgesetzt); die Ankunft-Annahme «pausierten Auftrag fortsetzen» war veraltet. Lehre: Peer-Ankunft-Annahmen gegen den echten
  RESUME-Stand prüfen, nicht blind übernehmen.
- **12.12. MS6-Entscheide** (Leitung delegierte als Stufe-3-Auswahl, Veto des Inhabers möglich; advisor wegen Handoff-Schwelle
  >500k in dieser Sitzung übersprungen, von der frischen Sitzung vor dem Bau zu holen): (a) Übungs-App = **OWASP Juice Shop**
  (dokumentierte Lückenliste + Scoreboard, offline als Docker-Image, echtes HTTP-Backend); (b) Modell-Autoload = **nein**
  (17 GB VRAM für Comfy). Beide als «Annahmen» im RESUME.

## 2026-12-23 · Pfad-Umstellung D:/, Sicherheits-Fix es-toolkit, Aufbruch
- **Projektablage** auf `D:/Dev/ARTEX` umgezogen (22.12.); Pfade C:/→D:/ in `lab/*` und RESUME mit-committet (Freigabe Inhaber/Leitung «alles committen»).
- **Sicherheits-Fix** (Auftrag Sicherheitslage-Sitzung): es-toolkit im web-Lockfile 1.49.0 → 1.53.1 (CVE-2026-144776 / GHSA-mc5p-3gj7-h877,
  CVSS 8.1, nur Lockfile, passt in ^1.39.3). Integrity von der offiziellen Registry. Probe `web/scripts/lockfile-security.test.mjs`
  vorher rot (1.49.0), nachher grün; als `test:lockfile-security` in `ci.yml`. Prüfer sonnet: Warning, MEDIUM (Probe lief in keinem
  Skript) behoben. Commits 0a5bba0, f1437b2. Kein Codex. An die Sicherheitslage-Sitzung gemeldet.
- **Aufbruch 23.12.:** Rechner-Neustart in ~30 min; gesichert, nicht selbst neu gestartet, VM blieb aus.

## 2026-12-24 · Meilenstein 6 vorbereitet (Juice-Shop-Skript)
- `lab/10-ziel-juiceshop.sh` und `lab/ziele/juiceshop/compose.yml` geschrieben. Der RESUME-Weg `docker pull` auf dem Host ging nicht
  (kein Docker auf dem Host); ersetzt durch `crane` v0.22.1 mit fester Prüfsumme, Image v20.5.0 per amd64-Digest.
- Gemessen: `lab/proben/skripte.sh` 0 Fehler; VM aus → Exit 1 nach 10 s, nichts geladen; Digest und crane-Archiv per HEAD abrufbar (200).
  Ungemessen: Download, Laden in der VM, Start der App. advisor wegen Sparstufe (Woche 84 %) nicht gerufen, VM nicht gestartet.
- Offene Punkte zur Messung im RESUME: `/api/Challenges` verrät die Lücken; 15 von 118 Challenges unter Docker abgeschaltet.
- Prüfer (sonnet): 1 HIGH, behoben. Die Startprüfung per `curl` in der VM brauchte `--interface 10.66.0.10`, sonst verwirft INPUT die
  Antwort an 10.99.0.10. Aus den Regeln abgeleitet, in der VM ungemessen.
- **Nach dem Umzug nach D: gemessen:** `Start-VM` → SSH nach 78 s, 4 Container oben, Panel HTTP 200. Ausbruchsprobe (192.168.1.10 / 192.168.1.1)
  VM 28× dicht, Ziel-Netz 26× dicht, je 0 Lücken. Filter-Probe Mock 12/12, echter Port 5 grün und 7 übersprungen. VM danach heruntergefahren.
- Startprüfung am laufenden PrintShop (Port 8080, gleiche INPUT-Regeln) gemessen: ohne `--interface` 000, mit `--interface 10.66.0.10` 200.
