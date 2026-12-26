---
type: entscheidung
status: gilt
datum: 2026-12-25
tags: [entscheidung, karte]
---
# Ladenkacheln und Ladengröße aus OSM

**Kontext:** Die Karte soll ganz Deutschland zeigen (~41.000 Läden), aber nur den sichtbaren Ausschnitt laden. Bisher lag eine Liste (RLP + Vorpommern-Greifswald) komplett im Speicher. Für das gestaffelte Einblenden braucht jeder Laden eine Größe; OSM hat keine Verkaufsfläche.

**Entscheidung:**
- Statische Kacheln 0,5° × 0,5° als Flutter-Assets ([app/assets/stores/](../../app/assets/stores/)), dazu `index.json`. Kein Server nötig, läuft im Demo-Modus und offline; Supabase/PostGIS erst, wenn Filialen auf den Server ziehen
- Größe: L = SB-Warenhaus-Ketten/-Formate (Kaufland, Globus, E-Center, Marktkauf, REWE Center …) oder Gebäude-Umrissbox ≥ 7.000 m²; S = Nahversorger-Formate (nahkauf, REWE To Go, xpress …), Kleinläden (convenience, deli …) oder Box < 700 m²; sonst M. Ohne Anhaltspunkt leer → App behandelt als mittel. Die Box ist größer als die Grundfläche, darum großzügige Schwellen
- ALDI ohne Angabe in NRW/Hessen: Mehrheit der 7 nächsten eindeutig erkannten ALDI-Filialen

**Folgen:** Kein Gebietsfilter mehr. `StoreDirectory.all` enthält nur Geladenes; wer Läden braucht, lädt vorher den Umkreis (`ensureAround`). Neue Daten: `node scrapers/osm_stores.js --raw-dir <ordner>` (~16 Overpass-Abfragen). Ersetzt die Liste aus [[Store-Datensatz bleibt Dart-Konstante]] endgültig.
