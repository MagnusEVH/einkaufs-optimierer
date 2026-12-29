---
type: session
datum: 2026-12-29
agent: Claude Code (lokal)
prs: [108]
tags: [session, design]
---
# 2026-12-29 – Neue Einkaufsliste

## Erledigt
- Vier Entwürfe, Magnus wählt D, bei den Nudeln die „große Form“: [[Einkaufsliste mit Korb und eigenen Bildern]].
- Leere Liste mit großem Korb, gefüllte Liste mit farbigen Körben je Warengruppe, Menge im eigenen Schildchen, „Wie gewohnt“, Blätter und Hinweise im gleichen Stil. Alle bisherigen Funktionen bleiben.
- 314 gezeichnete Bilder für alle 788 Alltagsartikel, dazu Marken (Calgon, Frosch, Persil …) und Gruppenbilder als Rückfall. Auch in Ausgaben und „Meine Märkte“.
- „Mineralwasser 6 × 1,5 l“ wird 6 Stück „Mineralwasser 1,5 l“ (vorher blieb „6 ×“ im Namen und es zählten 1,5 l).
- Fredoka und Roboto Medium als eigene Schriften, Datenschutztext um „häufig benutzte Artikel“ ergänzt.

- Nach dem Livegang: Zwei Symbole im Kopf waren unsichtbar, weil `sw.js` die Symbolschrift `assets/fonts/` als unveränderlich behandelt hat. Jetzt erst Netz, dann Cache (`eo-v8`).

## Offen
- Test auf dem iPhone (Tastatur, Safari).
- Alte Einträge „Mineralwasser 6 ×“ bleiben, bis man sie löscht.

## Gelernt
- Roboto ab Gewicht 600 wirkt im Web verschmiert → `AppText.strong` mit Gewicht 500 ([[Stolperfallen]]).
