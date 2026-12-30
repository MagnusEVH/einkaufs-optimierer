---
type: session
datum: 2026-12-30
agent: Claude Code
prs: []
tags: [session]
---
# 2026-12-30 – Prospektpreise nach 24 Stunden

## Erledigt
- Bleibt die App länger offen, lädt sie abgelaufene Prospektpreise neu: beim Zurückkehren in die App und vor „Einkauf planen“ (`PriceLoader.watchResume`, `beforePlanning`, `LeafletPriceService.refreshIfStale`).
- Höchstens ein Versuch je Stunde, gleichzeitige Abrufe werden zusammengelegt. Die Planung wartet höchstens 4 Sekunden.

## Offen
- Ohne Netz gelten die alten Prospektpreise weiter nur 24 Stunden, das ist die Bedingung aus [[PrijsProfeet als Angebotsquelle]].

## Gelernt
- Die 24 Stunden zählen ab dem Abruf durch den Server, nicht ab dem Laden in der App. Auf dem Gerät bleibt also oft weniger als ein Tag.
