---
type: session
datum: 2026-12-30
agent: Claude Code (Nachtschicht)
prs: []
tags: [session]
---
# 2026-12-30 – Ausgleich nicht doppelt

## Erledigt
- Tippen zwei Personen nacheinander für dieselbe Schuld „Erledigt“, entsteht nur noch ein Ausgleich. Vor dem Eintragen holt die App Belege und Ausgleiche frisch (`SettlementActions.add` in `settlement_service.dart`).
- Ist die Schuld beglichen oder kleiner geworden, trägt sie nichts ein, sagt kurz Bescheid und zeigt den neuen Stand.
- „Ausgleich erfassen“: Teilzahlungen und bewusst höhere Beträge gehen weiter. Kam derselbe Betrag gerade von einem anderen Handy, gibt es einmal einen Hinweis.
- Zweimal tippen am selben Handy, während das Senden läuft, verdoppelt nichts.
- Seite während des Sendens verlassen: keine falsche Meldung „Keine Verbindung“ mehr.
- Tests in `app/test/settlement_duplicate_test.dart`. Keine Migration.

## Offen
- Tippen zwei Handys im selben Augenblick, können weiter zwei Ausgleiche entstehen. Das kann nur der Server verhindern.
- Test mit zwei echten Handys.

## Gelernt
- `WidgetRef` nach einem `await` wirft, wenn die Seite weg ist. Für Aktionen mit Netz den Container am Anfang holen (`ProviderScope.containerOf`).

Branch: `claude/nacht-ausgleich-doppelt` · Baustelle: [[Ausgaben und Kosten teilen]]
