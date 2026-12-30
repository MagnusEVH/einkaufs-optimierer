---
type: session
datum: 2026-12-30
agent: Claude Code
prs: []
tags: [session]
---
# 2026-12-30 – Bedienungshilfe Teil 1

## Erledigt
- App immer deutsch (`flutter_localizations`, kommt mit Flutter): Seite meldet sich als `de`, Standardtexte wie „Menü anzeigen“ und „Abbrechen“ deutsch, Uhrzeitwahl mit 24 Stunden.
- Marke, Sorte, Größe, Einheit und Schnellmenge reagieren auf VoiceOver.
- „Erledigt“, „Weniger“, „Mehr“ nennen die Person. Der gewählte Vorschlag der Planung wird als Optionsfeld angesagt.
- „Was brauchst du?“ und die Adresssuche behalten ihren Namen, wenn etwas im Feld steht (`core/widgets/named_field.dart`).

## Offen
- Test auf dem iPhone mit VoiceOver.

## Gelernt
- `excludeSemantics: true` nimmt auch die Tipp-Aktion weg: `onTap` an `Semantics` mitgeben.
- Den Namen eines Textfelds nie erst beim Tippen setzen. Der Knoten wird neu angelegt, der Browser baut das Feld neu auf und die ersten Buchstaben fehlen. Fester Name plus stummer Platzhalter (`QuietHint`).
