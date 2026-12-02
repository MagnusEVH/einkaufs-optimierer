---
type: session
datum: 2026-12-02
agent: Claude Code (Opus 5.5)
prs: []
tags: [session]
---
# 2026-12-02 – Zettel-Foto (Stufe B)

## Erledigt
- Knopf „Foto“ im Blatt „Liste einfügen“ ([paste_list_sheet.dart](../../app/lib/features/shopping_list/paste_list_sheet.dart)): Menü „Zettel fotografieren“ (Kamera) / „Foto auswählen“, Fortschrittsbalken, erkannter Text geht in die bestehende Vorschau mit Häkchen. Nur in der Web-App sichtbar
- Texterkennung: `window.eoScanList` in [scan.js](../../app/web/konto/scan.js) (tesseract.js wie Guthaben-Scan), Foto auf max. 2000 px verkleinert und grau. Brücke: [zettel_scanner.dart](../../app/lib/core/services/zettel_scanner.dart)
- Bereinigung `listText`: unsichere Zeilen weg (Zeile < 45, außer ein Wort ≥ 75), Krümel weg, gelesene Kästchen („I“, „HL“, „1“, „0“, „CI“) vorn weg, wenn die meisten Zeilen sie haben, „ı kg“ → „1 kg“
- Echter Lauf in Chrome: gedruckte Kästchenliste 8/8, Spiegelstrich-Liste 7/7 (+ Überschriften, die der Parser verwirft), ~0,7 s je Bild nach dem ersten Laden. Schreibschrift: 3/5 → Handschrift bleibt Live Text
- Tests: `backend_tests/test_zettel_scan.js`, 6 neue Widget-Tests (262 Flutter grün), Release-Build im Browser angesehen

## Offen
- Praxistest auf dem iPhone mit echtem gedrucktem Zettel (Foto aus der Kamera, Ausrichtung, Licht)

## Gelernt
- Die Zeilen-Sicherheit von tesseract fällt durch ein mitgelesenes Kästchen stark („1 Milch“ 40), das Wort selbst bleibt sicher → Wort-Sicherheit mitprüfen
- Headless Chrome mit `--virtual-time-budget` wartet nicht auf tesseract-Worker; für echte Läufe einen normalen Tab nehmen
