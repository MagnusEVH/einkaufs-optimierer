---
type: session
datum: 2026-12-25
agent: Claude Code (Opus 5.5)
prs: []
tags: [session, performance, start]
---
# 2026-12-25 – Start ohne Ruckler

## Erledigt
- Startmessung in Chrome (CPU 4× gedrosselt, Build wie CI mit `--wasm`): normaler Start nach dem Startbild ruckelfrei, Blockaden nur hinter dem CSS-Startbild. Hauptursache der Ruckler: 3D-Tagesanimation teilte sich den Hauptthread mit Flutters Start.
- 3D-Szene läuft jetzt im **Web Worker** auf einer OffscreenCanvas ([app/tool/intro3d/](../../app/tool/intro3d/): Lader `intro3d.js`, Szene `scene.js`, Worker `worker.js` → `app/web/intro3d.js` + `app/web/intro3d_worker.js`). Rückfall auf den Hauptthread, wenn der Browser das nicht kann (z. B. Safari vor 17); `?intro3d=main` erzwingt ihn.
- Wappen schwingt erst nach Flutters erstem Bild ein (wartet höchstens 1,5 s, Wagen rollt so lange weiter).
- Messschalter `?messung=1` (auch iPhone): Kasten unten mit Startmarken und Bildlücken, Zeile für die 3D-Szene. Antippen schließt ihn.
- Ergebnis (gedrosselt, warm): Szene im Worker ~620 Bilder mit einer Lücke von 150 ms beim Start, vorher (Hauptthread) ~300 Bilder mit Lücken bis 0,8–1,1 s. Erstes App-Bild nach 0,73 s statt 2,4–3,8 s, Startbild weg nach 4,9 s statt 6,0–7,4 s.
- Ladeschritte vor `runApp` gemessen: alle 2–60 ms (Katalog bis 250 ms, parallel) → nicht verschoben, bringt nichts.

## Offen
- Test in Safari auf dem iPhone: `…/einkaufs-optimierer/?intro=1&messung=1`, Kasten abfotografieren. Zeigt er „3D im Hauptthread“, läuft der Rückfall.
- Verbleibend beim normalen Start: Flutter blockiert vor dem ersten Bild 0,4 s (Engine + erstes Bild), unsichtbar hinter dem Startbild.

## Gelernt
- Siehe [[Stolperfallen]]: Dart-Top-Level-`final` ist lazy; OffscreenCanvas-Leinwand gehört nach `transferControlToOffscreen` dem Worker.
