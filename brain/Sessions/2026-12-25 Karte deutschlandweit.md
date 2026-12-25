---
type: session
datum: 2026-12-25
agent: Claude Code (Opus 5.5)
prs: []
tags: [session, karte]
---
# 2026-12-25 – Karte deutschlandweit, ohne Zusammenfassen

## Erledigt
- Läden für **ganz Deutschland** aus OSM: 41.343 Läden, 16 Bundesländer, 225 Kacheln zu 0,5° × 0,5° unter [app/assets/stores/](../../app/assets/stores/) (größte Kachel Berlin ~200 KB). Export [scrapers/osm_stores.js](../../scrapers/osm_stores.js) je Bundesland, `--raw-dir` zum Fortsetzen. Alte `stores_osm.json` (RLP + Vorpommern-Greifswald) entfernt
- App lädt nur den Ausschnitt plus 20 % Rand (`StoreDirectory.loadArea`), 250 ms nach Schieben/Zoomen, Kacheln im Speicher (max. 120) und offline über den Cache-Worker. Optimierer, „Wo gibt es …?“ und „Meine Märkte“ laden den Umkreis (`ensureAround`, Arbeitsweg `ensureBetween`)
- **Zusammenfassen zu Kreisen entfernt** (`store_clustering.dart`, Test, Gruppenmarker; war kein Paket). Gebietsfilter (Bundesland/Landkreis) entfernt, Filterleiste heißt jetzt `map_filter_bar.dart`
- Gestaffelt nach Zoom ([map_zoom.dart](../../app/lib/features/stores_map/map_zoom.dart), alle Werte dort): unter 11 nur Hinweis „Zum Anzeigen der Läden heranzoomen“, ab 11 bevorzugte + große, ab 12 mittlere (auch ohne Größe), ab 13 alle. Rauszoomen blendet in umgekehrter Reihenfolge sanft aus. Vorliebe = selbst gewählte Ketten (`UserPreferences.chosenChains`; Voreinstellung zählt nicht)
- Ladengröße S/M/L aus OSM (Format im Namen, Kette, Ladentyp, Umrissbox des Gebäudes), sonst leer = mittel: [[Ladenkacheln und Ladengröße aus OSM]]
- Marker je Kette mit Farbe und Namen (REWE, Lidl, ALDI SÜD dunkelblau/orange, ALDI Nord hellblau), unbekannte Ketten grau mit eigenem Namen. Höherer Rang liegt oben
- Ohne Standort: Deutschlandübersicht statt Bingen, keine Wegzeiten vom Ersatzort. Fehlende Daten werden angezeigt („keine Läden erfasst“, „konnten nicht geladen werden“, „Öffnungszeiten unbekannt“)
- Tests: 330 Flutter-Tests grün (neu `map_zoom_test.dart`), Backend-Tests grün (`test_osm_stores.js` neu). Browser-Test (Chrome, 500 px breit): Deutschlandansicht lädt keine Kachel, Berlin (Großstadt) Stufen 11/12/13, Bingen/Rüdesheim (Kleinstadt), Ausblenden beim Rauszoomen sichtbar

## Offen
- **Test in Safari auf dem iPhone** nach dem Deploy (hier nur Chrome mit Handybreite möglich)
- Berlin bei Zoom 12 sehr voll (viele mittlere bzw. Läden ohne Größe). Falls störend: `kMediumZoom` anheben oder Überlappung ausdünnen
- Optimierer nutzt weiter Bingen als Ersatzstandort, wenn kein Standort da ist
- `scrapers/data/legacy_store_ids.json`: 36 von 49 alten IDs finden keinen Laden mehr (wie vorher)

## Gelernt
- Siehe [[Stolperfallen]]: Git Bash verbiegt `--base-href /…/`, Overpass-Syntax für getrennte Ausgabe
