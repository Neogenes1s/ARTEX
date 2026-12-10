<!-- RESUME -->
## RESUME (Stand 2026-12-10, Branch `lab`)

**Ziel:** Abgeschottete Pentest-Umgebung für unsere eigenen Apps mit ARTEX. Aus der Sandbox darf nichts ausbrechen.

**Entscheid (Berater, 10.12.):** eigene Hyper-V-VM (Debian 13), nicht WSL2 oder Docker Desktop. WSL2 teilt Kernel und VM mit
ScriptLens, Root kann `C:\` wieder einhängen, und ARTEX nennt Desktop/WSL «nicht qualifiziert».

**Aufbau**
- VM `artex-lab`, Gen2, Secure Boot, 8 vCPU, 16 GB RAM. Ohne geteilte Ordner, ohne Gastdienst-Schnittstelle (Dateikopie), ohne KVP/VSS.
- Netz `ArtexLab` (interner Switch): Host 10.66.0.1, VM 10.66.0.10. Kein NAT, keine Weiterleitung, IPv6 und SMB auf der Karte aus.
- Windows-Firewall auf `vEthernet (ArtexLab)`: aus der VM nur TCP 1234 (LM Studio über portproxy auf 127.0.0.1:1234). Host → VM bleibt offen (Panel, SSH).
- LLM lokal: LM Studio, `qwen/qwen3.8-27b` auf der RTX 5090. Kein API-Key (Kosten ausserhalb des Abos).
- Einrichten mit zweiter Karte am «Default Switch» (Internet), danach Karte entfernen, Prüfpunkt `sauber`.
- Ziel-Apps laufen als Container in der VM; nur ihr Netz kommt in den ARTEX-Scope. ARTEX-Docker-Sandbox bleibt zweite Schicht.

**Stand**
- [x] Repo-Fork geklont, Branch `lab`
- [x] Debian-13-Cloud-Image `C:\ArtexLab\download\debian-13-generic-amd64.tar.xz` (SHA512 gegen cloud.debian.org geprüft)
- [x] Phase 1 (Admin): Hyper-V aktiviert, Benutzer in Hyper-V-Administratoren, Aufgabe `ArtexLab-Phase2` (SYSTEM, beim Start, 1 Min. Verzögerung, auch im Akkubetrieb)
- [x] Prüfer (sonnet) über 01/02: Befunde umgesetzt (Ergebnisprüfung vor «fertig», Wiederholung, weitere Protokolle gesperrt, Switch-Port-ACL und Guards in 03); Kopie in ProgramData per SHA256 gleich
- [x] Skripte 03 (VM bauen, VHD-Footer an 3-GB-Datei getestet), 04 (Ausbruchsprobe), 05 (ARTEX in der VM), 06 (abschotten) geschrieben; 03–06 ungetestet bis nach dem Neustart
- Host-LAN beim Schreiben: WLAN 10.143.237.129, Gateway 10.143.237.126 (für 04 als Argumente)
- [ ] Neustart; danach `C:\ProgramData\ArtexLab\phase2.log` und `phase2.ok` prüfen (Switch, Firewall, portproxy)
- [ ] `03-vm-bauen.ps1`: raw → VHD (Footer) → VHDX 150 GB, cloud-init-Seed-ISO (`cidata`), VM anlegen, SSH-Schlüssel `C:\ArtexLab\ssh`
- [ ] In der VM: Docker, ARTEX aus dem Fork bauen, `.env` mit Zufallswerten, `ARTEX_BIND_ADDR=10.66.0.10`, LLM `http://10.66.0.1:1234/v1`
- [ ] Ausbruchsprobe vor dem Abschotten (muss Treffer zeigen), dann Setup-Karte weg, Probe erneut (muss leer sein), Prüfpunkt `sauber`
- [ ] Erste Ziel-App in die VM kopieren und Scope setzen

**Grenzen (ehrlich):** Eine VM ist keine absolute Grenze (Hypervisor-Lücken). Offene Lücke: der LLM-Port 1234 auf dem Host.

**Offen beim Inhaber**
- Nach dem Neustart diese Sitzung wieder öffnen (ARTEX-Sitzung), damit Phase 3 weiterläuft.
