---
type: session
datum: 2026-12-18
agent: Claude Code (Loop)
prs: []
tags: [session, daten]
---
# 2026-12-18 – Kettenangebote in der App

## Erledigt
- Abschnitt „Prospekte“ im Angebote-Tab unter dem Angebotsmelder: Kettenfilter, Suche, laufende vor kommenden Angeboten, Streichpreis, Link zum Produkt
- Pflicht-Namensnennung „Angebote via PrijsProfeet“ als Link ([[PrijsProfeet als Angebotsquelle]])
- Ohne Konto, im Demo-Modus oder ohne eingespielte Tabelle bleibt der Abschnitt weg
- 5 Tests (`app/test/chain_offers_test.dart`)

## Offen
- Braucht den Server-Teil ([[2026-12-18 Kettenangebote PrijsProfeet]]) live
- Zuordnung zum Katalog, damit der Optimierer die Preise nutzt
