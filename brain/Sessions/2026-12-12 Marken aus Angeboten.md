---
type: session
datum: 2026-12-12
modell: Opus
status: erledigt
---
# Marken aus Angeboten (Produktauswahl Schritt 5 A)

## Erledigt
- Übernommene Angebote ohne Katalog-Zuordnung erweitern „Anpassen“ um Marken/Sorten ([[Produktauswahl mit Anpassen]])
- Optimierer rechnet mit dem Angebotspreis; abgelaufen → günstigstes der Warengruppe
- Tests: `product_facets_test.dart` (Marken aus Angeboten, Ablauf, Markenerkennung), 308 Flutter-Tests grün

- Teil C: Markenliste aus Open Food Facts (Ausnahme robots.txt, Freigabe Magnus), `brand_directory.dart`, Quelle unter Rechtliches

## Offen
- Markenliste etwa halbjährlich neu erzeugen; Open Food Facts antwortet oft mit 503, dann `--nachholen`
- Schokolade, Speck, Falafel u. a. fehlen in der Liste (am 12.12. dauerhaft 503): beim nächsten Lauf `node scrapers/off_brands.js --nachholen`
- Ausgeschlossen (Suche findet Fertigprodukte): Paprika, Zucker, Ingwer, Butter, Gurke, Öl, Salat, Erdbeeren, Knoblauch, Tomaten, Avocado

## Gelernt
- Suche bei Open Food Facts ist unscharf ("Butter" → Erdnussbutter): Marke nur in der typischen Kategorie der wortgenauen Treffer zählen
- Patch-Skripte über Bash-Heredoc + JS-Template verlieren Escapes (\n, \b): solche Zeilen mit dem Edit-Werkzeug schreiben
- In `product_facets_test.dart` ist `group` eine Hilfsfunktion; Testgruppen dort mit `ft.group`

## PR/Branch
- Teil A: PR #71 (gemergt), Teil C: PR #72, Branch `claude/loop-off-marken`
