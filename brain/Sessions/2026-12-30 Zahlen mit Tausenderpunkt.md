---
type: session
datum: 2026-12-30
agent: Claude Code (Cloud)
prs: []
tags: [session]
---
# 2026-12-30 – Zahlen mit Tausenderpunkt

## Erledigt
- „1.200“ beim Ausgleich war 1,20 €, jetzt 1.200 €. Neue gemeinsame Funktion `parseGermanNumber` (`app/lib/core/services/german_number.dart`) für alle Eingabefelder mit Zahlen.
- Gleicher Fehler behoben: Menge beim Aufteilen (g, ml, Stück), Preis bei „Gibt's hier“, „1.500 g Mehl“ in der Liste.
- Coupon von Hand: „12,50“ € Mindestwert wurde zu 0, das Komma gilt jetzt.
- Uneindeutiges wie „1,200.50“ wird abgelehnt statt geraten.
- Branch `claude/nacht-betrag-mit-tausenderpunkt`, Tests in `app/test/german_number_test.dart`

## Offen
- Bon-Scan (`app/web/bon/parse.js`): „1.200,50“ auf dem Bon wird als 200,50 € gelesen.

## Gelernt
- kg, Liter und Spritpreis haben drei Nachkommastellen („1.799“ €/l). Dort `threeDecimals: true`, der Punkt bleibt ein Dezimalpunkt.
- Neue Zahlenfelder immer über `parseGermanNumber`, nie `double.tryParse` direkt.
