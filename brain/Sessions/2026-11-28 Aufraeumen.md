---
type: session
datum: 2026-11-28
modell: opus
status: erledigt
---

# 2026-11-28 Aufräumen offener Punkte

## Erledigt
- CI: Flutter 3.50.1 fest, `flutter analyze --no-fatal-infos` im Gate ([[CI-Analyze-Gate]] erledigt)
- Dependabot: pub wöchentlich, npm und Actions monatlich, gruppiert
- Alte Edge Functions: im Projekt nie deployt (Dashboard geprüft), Code nach `supabase/archiv/functions`
- Beschreibung in `pubspec.yaml` und Web-Manifest vereinheitlicht
- Privates Backup-Repo mit täglichem `pg_dump` (Artefakt, 90 Tage) angelegt
- Live geprüft: `min_app_version` = 2, Spalte `unit` in Gebrauch

## Offen
- [ ] Geheimnis `SUPABASE_DB_URL` im Backup-Repo (Magnus), dann ersten Lauf prüfen
- Siehe [[Home]]: Carto-Key, Praxistests, Angebotsseiten ALDI/Netto/Rossmann, Entscheidungen
