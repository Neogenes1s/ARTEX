## ArtexLab — Aufbau und Belege (Detail; der RESUME steht in `HANDOFF.md`)

**Ziel:** Abgeschottete Pentest-Umgebung für unsere eigenen Apps mit ARTEX. Aus der Sandbox darf nichts ausbrechen.

**Entscheid (Berater, 10.12.):** eigene Hyper-V-VM (Debian 13), nicht WSL2 oder Docker Desktop. WSL2 teilt Kernel und VM mit
ScriptLens, Root kann `C:\` wieder einhängen, und ARTEX nennt Desktop/WSL «nicht qualifiziert».

**Aufbau**
- VM `artex-lab`, Gen2, Secure Boot, 8 vCPU, 16 GB RAM. Ohne geteilte Ordner, ohne Gastdienst-Schnittstelle (Dateikopie), ohne KVP/VSS.
- Netz `ArtexLab` (interner Switch): Host 10.66.0.1, VM 10.66.0.10. Kein NAT, keine Weiterleitung, IPv6 und SMB auf der Karte aus.
- Windows-Firewall auf `vEthernet (ArtexLab)`: aus der VM nur TCP 1234 (portproxy auf den LLM-Filter). Host → VM bleibt offen (Panel, SSH).
- Switch-Port-ACL der VM-Karte: alles gesperrt ausser VM → 10.66.0.1:1234 und Host → VM 22/8787; MAC-Spoofing aus, Router- und DHCP-Guard an.
- LLM-Filter `lab/llm-filter.py` (Aufgabe `ArtexLab-LLM-Filter`, bei Anmeldung): lässt nur `GET /v1/models` und
  `POST /v1/chat/completions` mit `qwen/qwen3.8-27b` durch, schreibt den Inhalt neu (Feld-Freigabeliste), max. 4 Verbindungen,
  Fristen. Protokoll `D:\Dev\ARTEX\data\ArtexLab\llm-filter.log`.
  - **Stand seit 10.12. 08:32 (fail-closed):** portproxy 10.66.0.1:1234 → 127.0.0.1:1236 = Filter; LM Studio auf 127.0.0.1:1234
    (Standardport). Gemessen: Filter gestoppt → aus der VM keine Verbindung (curl 000), auch nicht zu `/system`.
  - Übergangsvariante (ohne Admin, fail-open) war Filter 1234 / LM Studio 1237; nicht mehr in Gebrauch.
- LLM lokal: LM Studio, `qwen/qwen3.8-27b` auf der RTX 5090. Kein API-Key (Kosten ausserhalb des Abos).
- Einrichten mit zweiter Karte am «Default Switch» (Internet), danach Karte entfernen, Prüfpunkt.
- Ziel-Apps laufen als Container in der VM; nur ihr Netz kommt in den ARTEX-Scope. ARTEX-Docker-Sandbox bleibt zweite Schicht.
  **Regel:** Ziel-Netze nur `internal: true` (ein normales Docker-Netz erreicht den LLM-Port).

**Stand**
- [x] Repo-Fork geklont, Branch `lab`
- [x] Debian-13-Cloud-Image `D:\Dev\ARTEX\data\ArtexLab\download\debian-13-generic-amd64.tar.xz` (SHA512 gegen cloud.debian.org geprüft)
- [x] Phase 1 (Admin): Hyper-V aktiviert, Benutzer in Hyper-V-Administratoren, Aufgabe `ArtexLab-Phase2` (SYSTEM, beim Start)
- [x] Prüfer (sonnet) über 01/02: Befunde umgesetzt (Ergebnisprüfung, Wiederholung, weitere Protokolle gesperrt, Switch-Port-ACL)
- [x] Neustart 10.12.; Phase 2 beim ersten Versuch fertig und selbst geprüft (`C:\ProgramData\ArtexLab\phase2.log`)
- [x] VM `artex-lab` gebaut (VHDX 150 GB, Docker 26.1.5, Compose 2.26.1); ACL, Guards, Gastdienst/KVP/VSS aus gemessen
- [x] ARTEX in der VM gebaut (`D:\Dev\ARTEX\data\ArtexLab\artex-build.log`): Isolations-Selbsttest bestanden, Runner verbunden, Panel http://10.66.0.10:8787 vom Host HTTP 200
- [x] Ausbruchsprobe offen: 7 Lücken. Nach `06-abschotten.ps1`: VM und Container (artex-worker) 0 Lücken. Der Host lauscht auf
      22/135/445/3389 auf allen Adressen, also misst «dicht» die Sperre und nicht einen leeren Port.
- [x] Berater-Gegenprobe vor «fertig»: LM Studio beantwortete aus der VM auch WebSocket-Steuerkanäle (`/system`, `/repository`,
      `/plugins`, `/files`, `/runtime`: HTTP 101) und `/api/*`. Probe `proben/test_llm_filter.py` gegen 10.66.0.1:1234 war rot,
      nach dem Filter grün (Sperren auch aus der VM: 403).
- [x] Python-Prüfer (sonnet) über den Filter: kein CRITICAL; HIGH (Slowloris) und MEDIUM (JSON neu schreiben, Feld- und
      Kopf-Freigabeliste, Log-Grenze, Nagle) umgesetzt, Proben dafür ergänzt (12 Tests grün)
- [x] Echte Completion aus der VM über den Filter: `qwen/qwen3.8-27b` liefert korrekten Tool-Aufruf (finish `tool_calls`)
- [x] Umleitung fail-closed (Admin 10.12. 08:32): Sperren am echten Port grün, gestreamte Completion aus der VM (193 SSE-Stücke), Probe 0 Lücken
- [x] Kaltstart der VM: lab0 10.66.0.10, SSH-Hostkey gleich, cloud-init `disabled`, 3 Container oben, Probe VM und Container 0 Lücken
- [x] Erstes Ziel PrintShop_one (Inhaber 10.12.): `08-ziel-printshop.sh` bringt den committeten Stand (`git archive HEAD app serve.py`,
      Stand e76e8a8a) in die VM; Container aus `artex-worker:local` (Python), read-only, ohne Capabilities, Nutzer 65534,
      projekt-eigenes `serve.py` (CSP, nosniff). Erreichbar nur über **10.99.0.10:8080** (Dummy-Karte `ziel0`).
- [x] Ziel-Netz `artexlab-ziele.service` (vor Docker): Ziel-Netze 10.98.0.0/16 dürfen nichts selbst aufbauen (DOCKER-USER und
      INPUT, nur NEW); auf 10.99.0.0/24 nur Ports 8080–8099. Gemessen:
      - Aus anderem Docker-Netz: App 200; 22, 5355, 8787, 8788, 8081 zu. Vom Windows-Host: App zu.
      - Aus dem Ziel-Netz: LLM, Panel, SSH, eigener Port, Bridge-Gateway, Internet, LAN alle zu; Probe 0 Lücken.
      - Echter ARTEX-Egress-Proxy: ohne Scope alles 403 (rot), mit Scope `10.99.0.10/32` App 200, SSH dort trotzdem zu,
        LLM/Panel/Internet 403.
      - Gemessener Fehler unterwegs: `docker-proxy` nimmt veröffentlichte Ports auf der lokalen Adresse über INPUT an; die erste
        Sperre «alles auf 10.99» hielt darum auch die App ab, die erste Absender-Sperre verwarf Antworten. Beides behoben.
- [x] Kaltstart mit Ziel: Dienst aktiv, ziel0 da, Regeln da, 4 Container oben, Probe VM und Ziel-Netz 0 Lücken
- [x] Prüfpunkt `sauber 2026-12-10 08:48 (PrintShop e76e8a8a als Ziel)` (ersetzt 08:29)
- [x] Panel-Sprache (Inhaber 10.12.: Setup war Französisch): ARTEX hat kein Deutsch; die Erkennung nahm bei `de-CH, de, fr…`
      die erste vorhandene Sprache, also Französisch. Geändert in `web/src/i18n/index.ts`: nur die erste Browser-Sprache zählt,
      sonst Englisch. Test `web/scripts/i18n.test.mjs` war rot (actual 'fr'), danach 12/12 grün; TS-Prüfer (sonnet) ohne Befund.
      Im Browser-Fenster mit `de, de-CH, de-DE, fr-CH` zeigt /setup jetzt Englisch.
- Offline neu bauen in der VM: `grep -v "^# syntax=" Dockerfile > /tmp/Dockerfile.offline`, dann
  `docker build -t artex:local -f /tmp/Dockerfile.offline .` (die Syntax-Zeile lädt sonst ein Frontend aus dem Internet);
  geänderte Dateien vorher per scp nach `~/ARTEX` (die VM hat keinen Zugang zu GitHub).
- Deutsche Übersetzung des Panels: entfällt (Inhaber 10.12.: «englisch reicht uns»)
- [x] Login eingerichtet (Inhaber 10.12.; Panel meldet `initialized: true`); verbrauchte Token-Datei gelöscht
- [x] Prüfpunkt `sauber 2026-12-10 10:41 (Login eingerichtet, PrintShop als Ziel)` (ersetzt 08:48)
- [ ] Erster ARTEX-Auftrag gegen PrintShop **ruht (Inhaber 10.12.: «wir warten noch mit dem ersten Projekt»)**.
      Dann: Ziel `http://10.99.0.10:8080/`, Test-Scope `10.99.0.10` (sonst lehnt der Proxy ab).
      Hinweis: PrintShop ist eine reine Browser-App ohne Backend; die Angriffsfläche ist der statische Server und der Browser-Teil.
- Neue Ziele: eigenes Docker-Netz aus 10.98.0.0/16, Port auf 10.99.0.10:8080–8099 veröffentlichen, Proben wiederholen.
- [ ] Erster ARTEX-Auftrag: Filter-Protokoll auf «Feld nicht erlaubt» prüfen (welche Felder ARTEX schickt, ist nicht vollständig bekannt)
- [ ] LLM-Qualität mit `qwen3.8-27b` an einer Übungs-App messen (ungemessen)
- Hinweis: ARTEX meldet «EGRESS ENFORCEMENT IS OFF» (optionales Linux-Overlay `docker-compose.egress.yml`). Hier ersetzt die
  VM-Abschottung diese Schicht; die Egress-Proxys je Auftrag laufen trotzdem.
- Ungemessen: Host-Firewall und Switch-Port-ACL je für sich (gemessen ist nur beide zusammen); UDP- und IPv6-Wege ausser DNS 53.
- Host-LAN beim Messen: WLAN 10.143.237.129, Gateway 10.143.237.126 (Argumente für `04-ausbruchsprobe.sh`)

**Befehle**
- Proben auf dem Host: `bash lab/proben/skripte.sh`, `python -I lab/proben/test_llm_filter.py`,
  gegen den echten Port `ARTEXLAB_FILTER_ZIEL=10.66.0.1:1234 python -I lab/proben/test_llm_filter.py`
- In der VM (`ssh -i D:/Dev/ARTEX/data/ArtexLab/ssh/id_ed25519 lab@10.66.0.10`): `bash ~/04-ausbruchsprobe.sh 10.143.237.129 10.143.237.126`

**Grenzen (ehrlich):** Eine VM ist keine absolute Grenze (Hypervisor-Lücken). Bewusst offen: der LLM-Port 1234, nur noch zwei
Pfade über den Filter; die Inferenz in LM Studio bleibt Angriffsfläche.

**Offen beim Inhaber**
- Startzeichen für den ersten Auftrag gegen PrintShop.
- Ungemessen: ob der Filter nach einem Windows-Neustart von selbst startet (Aufgabe bei Anmeldung); falls nicht, ist das LLM aus der VM weg (fail-closed).
