---
type: entscheidung
status: gilt
datum: 2026-12-25
tags: [entscheidung, ausgaben, gruppen]
---
# Gruppenrechte bei Ausgaben

## Kontext
Bisher (Magnus 02.12.) durfte jedes Mitglied jeden Gruppenbeleg ändern. Magnus wünscht am 25.12., dass Gründer Rechte verteilen können, wer festlegt, wer bezahlt hat.

## Entscheidung (Magnus 25.12.)
- Owner („Gründer“, mehrere möglich) schalten je Gruppe: **alle dürfen alles** (Standard, wie bisher) oder **nur Admins**.
- Owner machen Mitglieder zu Admins und entziehen es wieder. Owner zählen immer als Admin.
- Modus „nur Admins“: Owner/Admins ändern jeden Beleg (Zahler, Aufteilung, Löschen). Mitglieder tragen nur eigene Bons mit sich als Zahler ein und ändern/löschen nur eigene.
- Ausgleiche (immer): nur Beteiligte (Zahler, Empfänger) oder Owner/Admins tragen ein oder löschen.
- Startaufteilung bleibt „gleich auf alle“ (bei zwei Personen 50/50).

## Folgen
- Server: [20261225000002_gruppenrechte.sql](../../supabase/migrations/20261225000002_gruppenrechte.sql), Durchsetzung per Trigger auf `purchases`/`settlements` (Fehlercode 42501, deutsche Meldungen).
- App graut Knöpfe aus: [expense_rights.dart](../../app/lib/core/services/expense_rights.dart).
- Ersetzt die Regel „alle Mitglieder dürfen ändern“ aus [[Ausgaben und Kosten teilen]] (02.12.), wenn der Owner umschaltet.
