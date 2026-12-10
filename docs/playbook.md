# Playbook — ARTEX (Branch `lab`)

**Goal:** Abgeschottete Pentest-Umgebung, in der ARTEX unsere eigenen Apps prüft und echte Befunde liefert, ohne dass etwas aus der Sandbox ausbricht.

Quelle des Goals: RESUME in `HANDOFF.md` und `lab/PLAN.md` (Auftrag des Inhabers 10.12.). Angelegt am 10.12.2026 auf Verlangen des Start-Hooks, ohne Fragerunde; Meilensteine 1–3 aus den Belegen in `lab/PLAN.md` übernommen.

Regeln: Jede Abschottung wird mit der Ausbruchsprobe gemessen (0 Lücken), nie nur gelesen. Ein Befund von ARTEX gilt erst, wenn er am Quellcode des Ziels bestätigt ist. Prüfbefehle: `bash lab/proben/skripte.sh`, `python -I lab/proben/test_llm_filter.py`, in der VM `bash ~/04-ausbruchsprobe.sh 10.143.237.129 10.143.237.126`.

## Meilensteine

1. ✅ (10.12.2026) VM mit ARTEX steht abgeschottet
   - Massstab: Ausbruchsprobe VM und Container 0 Lücken; Panel vom Host HTTP 200; Kaltstart der VM ohne Abweichung. Beleg: `lab/PLAN.md`, Stand.
2. ✅ (10.12.2026) LLM lokal nur über den Filter, fail-closed
   - Massstab: `test_llm_filter.py` 12/12 auch gegen 10.66.0.1:1234; Filter gestoppt → aus der VM keine Verbindung (curl 000); echte Completion aus der VM mit Tool-Aufruf.
3. ✅ (10.12.2026) Erstes Ziel PrintShop im Ziel-Netz
   - Massstab: Probe Ziel-Netz 0 Lücken; ARTEX-Egress-Proxy ohne Scope 403, mit Scope `10.99.0.10/32` App 200; Prüfpunkt `sauber 2026-12-10 10:41`.
4. ✅ (10.12.2026) Erster ARTEX-Auftrag gegen PrintShop gelaufen
   - Massstab: Auftrag in ARTEX abgeschlossen; Beobachter und Filter-Protokoll während des Laufs ohne Ablehnung, die auf einen Ausbruchsversuch deutet.
   - Stand 10.12. ✅: Auftrag «PrintShop Pentest 1» ~2,5 h gelaufen, dann vom Inhaber abgeschlossen. Zwei Freigaben (Egress + Scope)
     durch die Leitung. 0 Egress-/Filter-Ablehnungen über den ganzen Lauf — Abschottung hielt. 2 Befunde (beide low), geprüft.
5. ✅ (10.12.2026) Befunde bestätigt und berichtet
   - Massstab: jeder ARTEX-Befund am Quellcode von `C:\Dev\PrintShop_one` (Stand e76e8a8a) als echt oder falsch eingestuft; Bericht als Artefakt; Ergebnisse exportiert; VM auf den Prüfpunkt zurückgesetzt und Probe 0 Lücken.
   - Stand 10.12. ✅: Beide Befunde geprüft und berichtet (`docs/berichte/2026-12-10-printshop-pentest-1.md`): kein echter Mangel,
     beide nur Dev-Server (`serve.py`); Befund 1 mit halluziniertem Auth-Schema (PrintShop hat kein Login). Befunde exportiert
     (`docs/berichte/2026-12-10-printshop-befunde-roh.txt`). VM auf Prüfpunkt `sauber 2026-12-10 10:41` zurückgesetzt,
     Ausbruchsprobe (neues Netz 192.168.1.x) 0 Lücken.
   - Zuteilung: Leitung (Sonnet 5.5) prüft Befunde, 1 Prüfer `sonnet`/`medium` liest den Bericht gegen. Skills: `verification-before-completion`.
6. Ungemessenes nachgeholt (teils erledigt)
   - Massstab: (a) Filter startet nach einem Windows-Neustart von selbst — **✅ gemessen 10.12.**: LastBoot 16:27, Filter-Prozess
     16:28 über die Anmelde-Task. Modell lädt die Task nicht (bekannt); ob sie es tun soll, entscheidet der Inhaber (17 GB VRAM je
     Login). (b) **Offen:** LLM-Qualität von `qwen3.8-27b` an einer Übungs-App mit **bekannten** Lücken gemessen (Trefferzahl gegen
     die bekannte Lückenliste). Ziel-App wählt der Inhaber.
   - Zuteilung: Leitung (Sonnet 5.5). Dauer geschätzt: 1–2 h für den Übungs-Lauf.
