---
type: session
datum: 2026-12-26
agent: Claude (Opus)
prs: []
tags: [session, datenschutz, ausgaben]
---
# 2026-12-26 – Datenschutz und Auszüge

## Erledigt
- Nutzungsmessung nur mit Zustimmung: einmalige Frage (Ja/Nein gleich groß), vorher keine Geräte-ID und kein Ereignis, Nein löscht die Kennung (`consent_prompt.dart`, `telemetry.dart`)
- Schriften, Flutter-Engine, Texterkennung und PDF-Leser vom eigenen Server (`app/web/fonts/`, `app/web/vendor/`, `--no-web-resources-cdn`). Wächter: `backend_tests/test_eigene_dateien.js`
- Löschfristen täglich 3:15 Uhr UTC über pg_cron (`private.cleanup_old_data`): Nutzungsdaten 180 Tage, Bon-Postfach 30, geteilte Preise 90, „Gibt's hier“ 180, Kartenzähler 30, vom Nutzer Gelöschtes 90
- Ausgaben-Tab → Teilen-Zeichen: PDF oder Tabelle für Monat, Jahr, alles oder eigenen Zeitraum, mit oder ohne Artikel, auch für Gruppen (wer hat was bezahlt)
- Profil → „Meine Daten herunterladen“: PDF zum Lesen, JSON vollständig (`my_data_export`)

## Offen
- Migration `20261226000001` in Supabase einspielen. Ohne sie meldet „Meine Daten“ mit Konto einen Fehler
- Speichern über das Teilen-Menü auf dem echten iPhone testen

## Gelernt
- Die Flutter-Engine lädt Emojis und Roboto einzeln von fonts.gstatic.com. `fontFallbackBaseUrl` lenkt das um, die Dateinamen gehören zur Engine-Version: nach Flutter-Updates `node app/tool/web_fonts/holen.js`
- Teilen auf dem iPhone braucht einen frischen Fingertipp. Dauert das Erstellen zu lange, bleibt die Datei liegen und der Knopf heißt „Jetzt speichern“
