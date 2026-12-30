---
type: session
datum: 2026-12-30
agent: Claude Code (Nachtschicht)
prs: []
tags: [session]
---
# 2026-12-30 – Beleg zählt einmal

## Erledigt
- Lehnt der Server eine Änderung ab, steht der Beleg nur noch einmal in der Liste und zählt einmal (`_pull` in `expense_service.dart`). Es gilt die eigene Fassung mit „nicht gespeichert“.
- „Erneut senden“ schickt nur noch die eigene Fassung. Vorher ging die alte hinterher und überschrieb die Änderung.
- Schon doppelt gespeicherte Stände werden beim Start bereinigt.
- Neu im Beleg: „Änderung verwerfen“ holt die Fassung vom Server zurück.
- Abgelehntes Löschen: Der Beleg bleibt mit „nicht gelöscht“ stehen (`Purchase.deleteFailed`, nur lokal), mit „Erneut löschen“ und „Beleg behalten“.
- Tests in `app/test/expense_rejected_test.dart`. Keine Migration.

## Offen
- Bis zum erneuten Senden rechnet das eigene Handy mit der eigenen Fassung, die anderen mit der vom Server.
- Test am laufenden Server.

## Gelernt
- Je Beleg-ID genau ein Eintrag in `ExpensesState.all`. `_replace` und `retry` treffen sonst beide Fassungen.

Branch: `claude/nacht-beleg-zaehlt-doppelt` · Baustelle: [[Ausgaben und Kosten teilen]]
