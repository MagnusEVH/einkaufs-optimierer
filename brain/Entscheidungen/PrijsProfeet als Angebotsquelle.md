---
type: entscheidung
status: gilt
datum: 2026-12-18
tags: [entscheidung, daten]
---
# PrijsProfeet als Angebotsquelle

**Kontext:** Händler blocken Server-Abrufe ([[2026-12-12 Angebotsquellen Testlauf]]), marktguru und kaufDA nur inoffiziell oder per Partnervertrag. Gesucht: automatische, legale Angebotsdaten.

**Entscheidung:** Prospekt-Angebote ganzer Ketten aus der [PrijsProfeet-API](https://www.prijsprofeet.de/en/api). Gratis-Plan erlaubt kommerzielle Nutzung mit Namensnennung. Ohne Key ALDI Süd, mit kostenlosem Key zusätzlich ALDI Nord, Penny, Netto (Nord), Denns. Nur Angebote, keine Regalpreise.

**Folgen:**
- Link „PrijsProfeet“ überall, wo die Daten erscheinen (Pflicht)
- Höchstens 24 h speichern: Funktion ersetzt jede Nacht, Policy zeigt nichts Älteres
- Kein öffentlicher Feed: Lesen nur mit Konto
- Key nur als Supabase-Secret
- „Netto (Scottie)“ ist Netto Nord, nicht Netto Marken-Discount (`netto`)
