---
type: session
datum: 2026-12-30
agent: Claude Code
prs: []
tags: [session, preise]
---
# 2026-12-30 – Zwei Ketten namens Netto

Branch `claude/nacht-netto-zwei-ketten`

## Erledigt
- Open Prices: Preise zählen nur noch für Netto Marken-Discount, wenn der Laden in OSM auch so heißt (oder „Netto City“). Nur „Netto“ = dänische Kette oder unklar, Preis fällt weg (`tools/offene-preise/ketten.mjs`).
- „frija“ und „La Campagna“ sind Eigenmarken der dänischen Kette, nicht mehr in der Eigenmarkenliste (`price_match.dart`, `matcherVersion` 2).
- Tests: Schreibweisen und Gegenprobe mit allen Netto-Läden der Karte.

## Offen
- Wirkt nach dem Mergen erst mit der nächsten Tagesdatei (Workflow `angebotsmelder.yml`). Danach in der Tagesdatei prüfen: keine Strichcodes 571287… mehr.

## Gelernt
- In OSM heißen alle 334 Läden der dänischen Kette in Deutschland nur „Netto“, bei Marken-Discount nur rund 20 von über 4.300.
- Strichcodes mit 571287 gehören zu Eigenmarken der dänischen Kette.
- Die Funktion `offene-preise` lehnt Dateien ab, die um mehr als 30 % schrumpfen. Bei strengeren Regeln vorher nachrechnen.
