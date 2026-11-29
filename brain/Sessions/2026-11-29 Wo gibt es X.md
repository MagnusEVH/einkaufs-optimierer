---
type: session
datum: 2026-11-29
agent: Claude Code (Opus 5.5), Methode unlazy (9 Gates)
prs: []
tags: [session]
---
# 2026-11-29 – Wo gibt es Produkt X? (Schritt 4)

## Erledigt
- Suche „Wo gibt es …?“ (Symbol oben in der Karte): Produkt eingeben → Läden in 50 km, sortiert **gemeldet → vermutlich → vielleicht**, darin nach Entfernung oder – mit Zuhause/Arbeit – nach Umweg auf dem Arbeitsweg. Antippen zeigt den Laden auf der Karte
- „Vermutlich“: [specialty_items.dart](../../app/lib/core/services/specialty_items.dart) mit 100 Spezialartikeln (asiatisch, indisch, türkisch, osteuropäisch, afrikanisch, Balkan, Lateinamerika, Bioladen). Passt der Ladenname zur Küche (z. B. „Polski Sklep“ bei Pelmeni), steht er vorne; sonst „vielleicht“
- „Gemeldet“: Migration `20261129000001_wo_gibt_es.sql`, Tabelle `product_reports`, nur über Funktionen. Alle Konten sehen Meldungen gebündelt (Anzahl, Datum, letzter Preis), aber nicht, wer gemeldet hat. Ab 60 Tagen blass, ab 180 Tagen weg. 30 Meldungen pro Tag
- Melden: im Laden-Detail („Gibt's hier melden“, eigene Meldung antippen = zurückziehen) und im Einkaufsmodus (Menü → abgehakte Artikel auswählen)
- Für Ketten: gemerkte Angebote aus dem Angebotsmelder, die zum Suchwort passen
- Tests: 22 RLS-Prüfungen in einem Test (anon, fremde Zeilen, Limit, Eingaben), 22 Flutter-Tests (Merkmale, Rangfolge, Umweg, Widget-Tests)

## Offen
- Praxistest mit Konto: im Laden „Gibt's hier“ melden, danach suchen (Migration ist live seit 29.11. nachts, per SQL-Editor, Rechte nachgeprüft)
- Bon-Scan erzeugt noch keine Meldungen: Bonpreise kennen nur die Kette, nicht die Filiale
- Grundartikel: „Buchweizen“ wird als Bier erkannt (Synonym „weizen“), schon vorher so

## Gelernt
- `FocusScope.of(context)` nicht in `initState` aufrufen: der Widget-Test hat den Absturz beim Öffnen mit Suchwort gefunden
- Ein voller Testlauf war einmal rot und danach 13-mal grün, Ursache nicht gefunden
