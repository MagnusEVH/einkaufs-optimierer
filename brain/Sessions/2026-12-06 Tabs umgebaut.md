---
type: session
datum: 2026-12-06
agent: Claude Code (Opus 5.5)
prs: []
tags: [session]
---
# 2026-12-06 – Tabs umgebaut: Meine Apps in Angebote, Ausgaben als Tab

Branch `claude/tabs-ausgaben`. Teil von [[Ausgaben und Kosten teilen]].

## Erledigt
- Tabs neu: **Liste · Karte · Angebote · Ausgaben · Profil** ([app_navigation.dart](../../app/lib/core/app_navigation.dart), [main.dart](../../app/lib/main.dart))
- „Meine Apps“ als Karten-Leiste „Deine Karten“ oben im Angebote-Tab (Titel jetzt „Angebote & Vorteile“): Mini-Karte je Programm mit Kettenfarbe, Guthaben groß, „Stand TT.MM.“, Warnpunkt bei vergessener App. Antippen → Blatt mit voller Karte (App öffnen, Scannen); „Alle ›“ → `MyAppsScreen` als Unterseite ([my_apps_screen.dart](../../app/lib/features/my_apps/my_apps_screen.dart))
- Ausgaben als eigener Tab, Monatssumme als Hero-Kachel auf `primaryFaint`, Trend zum Vormonat als Chip ([expenses_screen.dart](../../app/lib/features/expenses/expenses_screen.dart))
- Profil: Karte „Ausgaben“ entfernt, Schnellaktion „Meine Apps“ öffnet die Unterseite. Bon-Import springt jetzt in den Tab Ausgaben
- Texte „Profil → Ausgaben“ → „Tab Ausgaben“; Dev-Dashboard kennt `ausgaben`
- Tests: neu `loyalty_strip_test.dart` (3), Trend-Chip in `expenses_screen_test.dart`. 294/294 grün, `flutter analyze` ohne neue Hinweise, Backend-Tests grün

## Offen
- Sichtprüfung im Browser (420 px breit) gemacht: Leiste, Blatt, Ausgaben-Hero ok. Blatt war erst bildschirmhoch (Column ohne `mainAxisSize.min`), behoben. Auf dem echten Handy noch offen
- PR mergen

## Gelernt
- Telemetrie-Name `apps` taucht in alten Ereignissen weiter auf; im Dev-Dashboard bleibt das Label stehen
