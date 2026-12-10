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
