---
type: session
datum: 2026-12-30
agent: Claude Code
prs: []
tags: [session]
---
# 2026-12-30 – Offene Preise nur aus 30 Tagen

## Erledigt
- Median je Katalogprodukt und Kette nur noch aus den 30 Tagen bis zur neuesten Meldung (`open_price_service.dart`). Vorher ergab 0,99 € vom Juli und 0,79 € vom November „0,89 €“ mit Novemberdatum.
- Gleiche Grenze wie `ingest_open_prices` auf dem Server: 29 Tage davor zählt, 30 nicht, gerechnet in Kalendertagen.
- Gespeicherte Ergebnisse der alten Regel werden einmal neu geholt.

## Offen
- Der Server liefert je Strichcode schon einen Median mit dem Datum der jüngsten Meldung. Einzelne Meldungen dahinter können bis zu 29 Tage älter sein.

## Gelernt
- Die App speichert das fertige Ergebnis und fragt nur nach der Version. Ändert sich die Berechnung, `_medianVersion` erhöhen, sonst bleibt der alte Preis bis zur nächsten Serverversion.
