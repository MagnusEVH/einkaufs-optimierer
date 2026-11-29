---
type: session
datum: 2026-11-29
agent: Claude Code (Opus 5.5), Methode unlazy (10 Gates)
prs: []
tags: [session]
---
# 2026-11-29 – Vorpommern-Greifswald und Zusammenfassen beim Zoomen

## Erledigt
- Export umgebaut: [osm_stores.js](../../scrapers/osm_stores.js) (vorher `osm_stores_rlp.js`) mit Liste `REGIONS`: ganz RLP und Landkreis Vorpommern-Greifswald (Regionalschlüssel 13075). Neue Region = ein Eintrag
- Ladenliste [stores_osm.json](../../app/assets/stores_osm.json) (vorher `stores_rlp_osm.json`), neues Feld `region`: 2.017 Läden, davon 1.866 RLP und 151 Vorpommern-Greifswald
- ALDI ohne eindeutige Angabe: in RLP ALDI SÜD, in Vorpommern ALDI Nord (16 Filialen)
- Spezialläden: polnische/russische Läden (`sklep`, `Mixmarkt`, Kyrillisch), Bioläden auch als Kleinladen (`organic=only`, „Bioladen“, Reformhaus). Dadurch +70 Bioläden in RLP
- Karte: Läden werden zusammengefasst wie bei Google Maps ([store_clustering.dart](../../app/lib/features/stores_map/store_clustering.dart)). Kreis mit Anzahl, Antippen zoomt hinein, ab Zoom 16 jeder Laden einzeln. Radius 60 px, dichteste Stelle zuerst, zu nahe Gruppen werden zusammengelegt. Ersetzt die Punkte-Ansicht
- Auswahl „Landkreis“ nach Bundesland gegliedert, „Ganz Rheinland-Pfalz“ wählbar, Karte bis Zoom 5
- Tests: 9 neue Flutter-Tests zum Zusammenfassen, Filtertest für beide Regionen, Backend-Test für Regionen/ALDI/Bioläden. Unabhängige Overpass-Gegenprüfung: alle Supermärkte im Kreis gefunden, alle Asia/Bio-Läden richtig eingeordnet

## Offen
- Im Kreis kennt OSM nur 1 Asia-Laden (Greifswald) und keinen internationalen Laden. Fehlende Läden in OSM eintragen oder später über „Gibt's hier“ melden
- Liste etwa monatlich neu: `node scrapers/osm_stores.js`

## Gelernt
- Overpass ist abends oft überlastet (502/504). Skript weicht auf Spiegel aus, Läden und Kreisgrenzen getrennt abfragen. Mehrere Namens-Regex-Zeilen über ganz RLP reißen das Zeitlimit → in eine Zeile zusammenfassen
- Schwerpunkte von Gruppen können näher rücken als ihre Kerne (gemessen 26 px bei Zoom 7) → Gruppen unter halbem Radius zusammenlegen
