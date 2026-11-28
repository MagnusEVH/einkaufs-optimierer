---
type: session
datum: 2026-11-28
modell: opus
status: erledigt
---

# 2026-11-28 Alltagsartikel wie bei Bring!

## Erledigt
- Wunsch Magnus: Produkte wie bei Bring!, Ablauf bleibt, rote Einträge („Bitte prüfen“) weg
- `app/lib/core/services/grundartikel.dart`
  - Rund 290 Alltagsartikel mit vielen Synonymen: Name, Icon, Warengruppe
  - Erkennt Mehrzahl, ae/oe/ue, „Bio …“ und zusammengesetzte Wörter (Salatgurke → Gurke)
- Neue Warengruppen nur für die Liste: Tiefkühl, Gewürze & Backen, Baby, Tierbedarf. Gespeicherte Reihenfolgen je Markt hängen sie hinten an
- `itemNeedsCheck`: nur noch echte Widersprüche, wenn Text und zugeordnetes Produkt zu verschiedenen Warengruppen des Preis-Katalogs gehören. Ohne Preis zählt unten weiter „… ohne Preis“
- Vorschläge beim Tippen enthalten die Alltagsartikel (`suggestion_<Name>`)
- Tests: Flutter 181 grün (neu: `grundartikel_test.dart`)

## Gelernt
- Wortweise Erkennung in Mehrwort-Produktnamen ist falsch („Skyr Erdbeere“ wäre Obst). Der Katalog greift nur, wenn der ganze Eintrag ein Alltagsartikel ist oder bei einem einzelnen zusammengesetzten Wort
