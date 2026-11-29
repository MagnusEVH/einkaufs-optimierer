---
type: entscheidung
status: gilt
datum: 2026-11-29
tags: [entscheidung]
---
# Namensnennung auf der Karte: ⓘ statt Zeile

## Kontext
Magnus wollte die Copyright-Zeile unten auf der Karte ganz entfernen und die Angaben in die AGB schreiben. Die Lizenzen der Datenquellen verlangen aber eine Namensnennung **an der Karte**: OpenStreetMap (ODbL, Richtlinie der OSMF), CARTO (Kartenkacheln), Esri (Luftbilder). Nur in den AGB reicht nicht.

## Entscheidung
- Auf der Karte ein kleines ⓘ unten links (flutter_map `RichAttributionWidget`). Beim Öffnen 4 Sekunden aufgeklappt, dann eingeklappt. Das lässt die OSM-Richtlinie für Mobilgeräte ausdrücklich zu.
- Vollständige Angaben mit Links unter Profil → „Rechtliches & Lizenzen“, später auch im Impressum.

## Folgen
- Kartenbild fast frei, Lizenzen erfüllt.
- Neue Kartenquelle → Eintrag in `tileCreditsFor` (map_tile_style.dart) und in `legal_screen.dart`.
