---
type: session
datum: 2026-11-29
agent: Claude Code (Opus 5.5)
prs: []
tags: [session]
---
# 2026-11-29 – Kartenkopf für die Handy-Ansicht

## Erledigt
- Wunsch Magnus: Kopf der Karte zu voll, Copyright unten weg, „CartoDB Voyager“ und Ladenzahl weg; „Wo gibt es“, Kartenstil und Meine Märkte behalten
- Kopf wie bei Google Maps: Titel „Karte“ + 3 Symbole (Meine Märkte, Kartenstil, Karte/Liste), darunter Suchfeld „Wo gibt es …?“ und **eine** wischbare Chip-Zeile (Gebiet + Kategorien) statt zwei Zeilen
- Kategorie nochmal antippen = Filter aus (kein „Alle“-Chip mehr). „Cluster (<500m)“ heißt jetzt „Mehrere an einem Ort“
- Kartenstil heißt „Standard“ statt „CartoDB Voyager“, Haken am aktiven Stil
- Ladenzahl nur noch im Entwickler-Build (`kDebugMode`), auch in der Gebietsauswahl
- Namensnennung: kleines ⓘ unten links, beim Öffnen 4 s aufgeklappt, Links zu den Lizenzen. Vollständig: Profil → „Rechtliches & Lizenzen“ ([legal_screen.dart](../../app/lib/features/profile/legal_screen.dart)). Siehe [[Namensnennung Karte]]
- Tests: [map_header_test.dart](../../app/test/map_header_test.dart) (Suchfeld, keine Ladenzahl, Chip ab-/anwählen, 390 px ohne Überlauf, Rechtliches). In 390×720 im Browser angesehen

## Offen
- Impressum und Datenschutzerklärung (Phase 5) – dann „Rechtliches“ dort einhängen

## Gelernt
- Chrome-Fenster der Erweiterung lässt sich nicht verkleinern → Testseite mit `<iframe style="width:390px">` im Build-Ordner
- flutter_map `TextSourceAttribution` setzt selbst ein © davor (`prependCopyright: false`, wenn der Text es schon hat)
