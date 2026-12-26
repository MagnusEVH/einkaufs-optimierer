---
type: session
datum: 2026-12-26
agent: Claude Code
prs: []
tags: [session]
---
# 2026-12-26 – Echte Preise

## Erledigt
- Server-Teil auf `claude/echte-preise` zusammengeführt: [[Preise kompakt speichern]], 70 RLS-Tests und 26 Backend-Testdateien grün
- Täglicher Lauf: Wiederholung nach Fehlern, rot bei Problemen

## Offen
- App-Teil (Branch `claude/preise-app`): Herkunft und Datum am Preis, faire Empfehlung, Bon-Rechenfehler, geprüfte Händlerpreise, Abruf über `current_prices`
- Danach Tests, Sichtprüfung, PR
- Live schalten in dieser Reihenfolge: Migration `20261227000002`, Funktionen `angebotsmelder` und `kettenangebote`, Merge, Workflow von Hand starten (Branch `preisdaten` entsteht), zuletzt `offene-preise`

## Gelernt
- In 90 Tagen kaum gleiche EANs in mehreren Ketten: Vergleich braucht Zuordnung über Produktart und Größe
