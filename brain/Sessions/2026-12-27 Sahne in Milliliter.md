---
type: session
datum: 2026-12-27
agent: Claude Code
prs: []
tags: [session]
---
# 2026-12-27 – Sahne in Milliliter

## Erledigt
- „400 ml Sahne“ plant zwei 200-g-Becher statt einem. Bei Milch, Sahne, Schmand, Crème fraîche, Joghurt, Skyr, Quark, Kefir und Pflanzendrinks gelten ml und g als gleich (`packsNeeded` in `app/lib/core/models/item_amount.dart`).
- Der Name entscheidet, auch bei Angeboten ohne Warengruppe. Schokolade, Milchpulver, Sonnenmilch oder „Hering in Sahne“ zählen nicht dazu.
- Drei neue Tests, einer geht den ganzen Katalog durch.

## Offen
- „1 l passierte Tomaten“ oder „200 g Senf“ rechnen weiter mit einer Packung.

## Gelernt
- „Doppelrahm“ endet auf „rahm“, ist aber Frischkäse. Neue Milchprodukte im Katalog in der Liste im Katalogtest nachtragen.
