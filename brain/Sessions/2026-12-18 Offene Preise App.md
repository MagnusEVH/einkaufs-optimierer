---
type: session
datum: 2026-12-18
modell: opus
status: erledigt
---
# Offene Preise in der App

## Erledigt
- `OpenPriceService`: lädt `open_prices`, ordnet nur sichere Treffer dem Katalog zu, Median je Produkt und Kette (ohne Angebotspreise, 30 Tage)
- Optimierer: eigener Bon > Gemeinschaftspreis > Open Prices > Katalog
- Rechtliches: Namensnennung Open Prices (ODbL) und PrijsProfeet
- Probe mit 464 echten Zeilen: erst mit lockerer Regel Fehltreffer (Zartbitter → Vollmilchschokolade, Pizzamehl → Type 405), deshalb streng: gleiche Kernwörter, Größe ±5 %. Danach 16 sichere Zeilen, 9 Produkt-Ketten-Preise

## Offen
- Mehr Treffer über EAN: Katalog hat keine EAN. Idee: EAN-Liste je Katalogprodukt aus Open Food Facts
- Anzeige der Quelle beim Preis („Open Prices, 2 Meldungen“)

## Gelernt
- Open-Prices-Namen sind uneinheitlich; Wortzuordnung allein trifft zu oft die falsche Sorte

## PR
- PR #83, Branch `claude/loop-offene-preise-app`, am 26.12. auf den Stand von main gebracht und gemergt (382 Tests grün)
