---
type: session
datum: 2026-11-29
agent: Claude Code (Opus 5.5)
prs: []
tags: [session]
---
# 2026-11-29 – Liste einfügen

## Erledigt
- [list_paste.dart](../../app/lib/core/services/list_paste.dart): Text in Artikel zerlegen. Zeilen (oder eine Zeile mit Kommas), Aufzählungszeichen/Kästchen/Nummern weg, Mengen wie „2x“, „500 g“, „Mehl 1,5 kg“, Überschriften („Einkaufsliste“, „REWE:“), Sätze und Dubletten fallen weg, schon vorhandene Artikel vorab abgewählt
- [paste_list_sheet.dart](../../app/lib/features/shopping_list/paste_list_sheet.dart): Blatt mit Textfeld, Knopf „Einfügen“ (Zwischenablage), Vorschau mit Icons und Häkchen. Einstieg: Symbol oben in der Liste und Knopf bei leerer Liste
- Zettel: iPhone-Kamera → Live Text → „Alle kopieren“ → einfügen. Keine Texterkennung in der App, kostenlos und offline
- Ereignis `list_pasted` im Entwickler-Dashboard
- Tests: 192 Flutter (8 neu), im Web-Build in Chrome ausprobiert

## Offen
- Praxistest mit echtem Zettel auf dem iPhone

## Gelernt
- Einzeiliges Flutter-`TextField` macht aus Zeilenumbrüchen Leerzeichen, deshalb ein eigenes mehrzeiliges Feld statt Erkennung im Eingabefeld
