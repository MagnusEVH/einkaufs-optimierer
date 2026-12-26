---
type: entscheidung
status: gilt
datum: 2026-12-26
tags: [entscheidung]
---
# Preise kompakt speichern

**Kontext:** Der tägliche Preislauf soll auf Supabase Free passen. Die API von Open Prices ist für automatische Abrufer gesperrt (robots.txt), der offizielle Tages-Dump ist erlaubt (ODbL).

**Entscheidung:** GitHub Action baut aus dem Dump eine kompakte Tagesdatei (Branch `preisdaten`). Die Datenbank speichert je EAN und Kette den aktuellen Median und nur Änderungen als Verlauf, im eigenen Schema `open_data`. Die App lädt Preise nur bei neuer Version.

**Folgen:** Modellrechnung für 5.000 Produkte × 8 Ketten, Verlauf 1 Jahr: 16,8 MB statt 2.424 MB bei täglicher Komplettkopie. Mit den heutigen kleinen Daten braucht es etwas mehr Platz als vorher (rund 1 MB), dafür 180 statt 30 Tage. Open Prices nie mit Nutzerdaten mischen (Lizenz).
