---
type: session
datum: 2026-12-27
agent: Claude Code (Nachtschicht)
prs: []
tags: [session]
---
# 2026-12-27 – Konto gelöscht in der Gruppe

## Erledigt
- Löscht ein Mitglied sein Konto, speichert die Gruppe weiter neue Bons. Die App rechnete es noch mit ein, der Server lehnte jeden neuen Bon ab („Teilnehmer ist nicht mehr in der Gruppe“).
- `Participant.isFormer` gilt jetzt auch bei leerer `user_id`, wie `private.check_participant` auf dem Server.
- Alte Belege behalten den Anteil des gelöschten Kontos, auch nach „Aufteilung ändern“ → „Übernehmen“ (`splitMembers` in `split_screen.dart`).
- Teilzahlungen mit gelöschten Konten bleiben unter „Ausgleich erfassen“ möglich.
- 6 neue Tests in `app/test/group_split_test.dart`. Keine Migration.

## Offen
- Schon abgelehnte Bons einmal öffnen: „Aufteilung ändern“ → „Übernehmen“. Von selbst repariert die App sie nicht.
- Teilnehmer lädt die App nur einmal je Start. Löscht jemand das Konto, während die App offen ist, hilft erst ein Neustart.
- Test auf echten Handys.

## Gelernt
- Beim Löschen eines Kontos bleibt `left_at` leer, wenn `user_id` zuerst geleert wird. Aktive Teilnehmer ohne Konto gibt es nicht: Sie entstehen nur aus `household_members`, dort ist `user_id` Pflicht.

Branch: `claude/nacht-konto-geloescht-gruppe` · Baustelle: [[Ausgaben und Kosten teilen]]
