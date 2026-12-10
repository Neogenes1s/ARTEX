<!-- RESUME -->
## RESUME (Stand 2026-12-10, Branch `lab`)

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
  Fristen. Protokoll `C:\ArtexLab\llm-filter.log`.
  - **Heute (Übergang, ohne Admin):** portproxy → 127.0.0.1:1234 = Filter; LM Studio läuft auf 1237. Nachteil: Startet LM Studio
    vor dem Filter auf 1234, ist der Filter umgangen (fail-open).
  - **Ziel (ein Admin-Klick):** `02-host-netz.ps1` neu anwenden (portproxy → 1236), danach
    `07-llm-filter-autostart.ps1 -FilterPort 1236 -LmStudioPort 1234`. Dann fail-closed. Der Admin-Klick am 10.12. wurde abgebrochen.
    Achtung: Wird 02 allein neu angewendet, zeigt der portproxy auf 1236, wo noch nichts lauscht (fail-closed, LLM aus der VM weg).
- LLM lokal: LM Studio, `qwen/qwen3.8-27b` auf der RTX 5090. Kein API-Key (Kosten ausserhalb des Abos).
- Einrichten mit zweiter Karte am «Default Switch» (Internet), danach Karte entfernen, Prüfpunkt.
- Ziel-Apps laufen als Container in der VM; nur ihr Netz kommt in den ARTEX-Scope. ARTEX-Docker-Sandbox bleibt zweite Schicht.
  **Regel:** Ziel-Netze nur `internal: true` (ein normales Docker-Netz erreicht den LLM-Port).

**Stand**
- [x] Repo-Fork geklont, Branch `lab`
- [x] Debian-13-Cloud-Image `C:\ArtexLab\download\debian-13-generic-amd64.tar.xz` (SHA512 gegen cloud.debian.org geprüft)
- [x] Phase 1 (Admin): Hyper-V aktiviert, Benutzer in Hyper-V-Administratoren, Aufgabe `ArtexLab-Phase2` (SYSTEM, beim Start)
- [x] Prüfer (sonnet) über 01/02: Befunde umgesetzt (Ergebnisprüfung, Wiederholung, weitere Protokolle gesperrt, Switch-Port-ACL)
- [x] Neustart 10.12.; Phase 2 beim ersten Versuch fertig und selbst geprüft (`C:\ProgramData\ArtexLab\phase2.log`)
- [x] VM `artex-lab` gebaut (VHDX 150 GB, Docker 26.1.5, Compose 2.26.1); ACL, Guards, Gastdienst/KVP/VSS aus gemessen
- [x] ARTEX in der VM gebaut (`C:\ArtexLab\artex-build.log`): Isolations-Selbsttest bestanden, Runner verbunden, Panel http://10.66.0.10:8787 vom Host HTTP 200
- [x] Ausbruchsprobe offen: 7 Lücken. Nach `06-abschotten.ps1`: VM und Container (artex-worker) 0 Lücken. Der Host lauscht auf
      22/135/445/3389 auf allen Adressen, also misst «dicht» die Sperre und nicht einen leeren Port.
- [x] Berater-Gegenprobe vor «fertig»: LM Studio beantwortete aus der VM auch WebSocket-Steuerkanäle (`/system`, `/repository`,
      `/plugins`, `/files`, `/runtime`: HTTP 101) und `/api/*`. Probe `proben/test_llm_filter.py` gegen 10.66.0.1:1234 war rot,
      nach dem Filter grün (Sperren auch aus der VM: 403).
- [x] Python-Prüfer (sonnet) über den Filter: kein CRITICAL; HIGH (Slowloris) und MEDIUM (JSON neu schreiben, Feld- und
      Kopf-Freigabeliste, Log-Grenze, Nagle) umgesetzt, Proben dafür ergänzt (12 Tests grün)
- [x] Echte Completion aus der VM über den Filter: `qwen/qwen3.8-27b` liefert korrekten Tool-Aufruf (finish `tool_calls`)
- [x] Kaltstart der VM: lab0 10.66.0.10, SSH-Hostkey gleich, cloud-init `disabled`, 3 Container oben, Probe VM und Container 0 Lücken
- [x] Prüfpunkt `sauber 2026-12-10 08:29 (Filter, Kaltstart geprüft)` (ersetzt 08:11); nach Login und erster Ziel-App neu setzen
- [ ] Erster Login im Panel mit dem Einmal-Token (`C:\ArtexLab\setup-token.txt`), Admin-Passwort setzen
- [ ] Erste Ziel-App in die VM kopieren (scp vom Host, Images per `docker save`/`load`, kein Internet mehr), Scope setzen
- [ ] Erster ARTEX-Auftrag: Filter-Protokoll auf «Feld nicht erlaubt» prüfen (welche Felder ARTEX schickt, ist nicht vollständig bekannt)
- [ ] LLM-Qualität mit `qwen3.8-27b` an einer Übungs-App messen (ungemessen)
- Hinweis: ARTEX meldet «EGRESS ENFORCEMENT IS OFF» (optionales Linux-Overlay `docker-compose.egress.yml`). Hier ersetzt die
  VM-Abschottung diese Schicht; die Egress-Proxys je Auftrag laufen trotzdem.
- Ungemessen: Host-Firewall und Switch-Port-ACL je für sich (gemessen ist nur beide zusammen); UDP- und IPv6-Wege ausser DNS 53.
- Host-LAN beim Messen: WLAN 10.143.237.129, Gateway 10.143.237.126 (Argumente für `04-ausbruchsprobe.sh`)

**Befehle**
- Proben auf dem Host: `bash lab/proben/skripte.sh`, `python -I lab/proben/test_llm_filter.py`,
  gegen den echten Port `ARTEXLAB_FILTER_ZIEL=10.66.0.1:1234 python -I lab/proben/test_llm_filter.py`
- In der VM (`ssh -i C:/ArtexLab/ssh/id_ed25519 lab@10.66.0.10`): `bash ~/04-ausbruchsprobe.sh 10.143.237.129 10.143.237.126`

**Grenzen (ehrlich):** Eine VM ist keine absolute Grenze (Hypervisor-Lücken). Bewusst offen: der LLM-Port 1234, nur noch zwei
Pfade über den Filter; die Inferenz in LM Studio bleibt Angriffsfläche.

**Offen beim Inhaber**
- Erster Login im Panel http://10.66.0.10:8787 mit dem Einmal-Token aus `C:\ArtexLab\setup-token.txt`; das Admin-Passwort setzt der Inhaber selbst.
- Welche App zuerst getestet wird.
- Ein Admin-Klick für die fail-closed-Umleitung des LLM-Ports (siehe Aufbau).
- LM Studio läuft lokal jetzt auf Port 1237 (1234 gehört dem Filter).
