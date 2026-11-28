---
type: session
datum: 2026-11-28
modell: opus
status: erledigt
---

# 2026-11-28 Registrierung einfacher, Einladungen, Benutzername

## Erledigt
- Altes In-App-Cockpit (`features/admin/`, Fantasiezahlen) entfernt. Ersatz: `/dev/`
- **Zwei Einladungsarten**
  - In die App: Profil → „Leute in die App einladen“. Jedes Konto darf das, höchstens 10 pro Tag. Der Neue bekommt nach der Bestätigung einen eigenen Haushalt. Migration `20261128000004_app_einladung.sql`
  - In eine Gruppe: wie bisher unter Haushalt. Der Neue ist nach der Bestätigung direkt in der Gruppe
- **Einladungslink** `…/?einladung=CODE`
  - Ohne Konto: Der Code ist eingetragen und schon geprüft („Magnus lädt dich …“). Es fehlen nur Name, E-Mail und Passwort, danach geht es direkt in die App
  - Mit Konto: Gruppe → Rückfrage „beitreten?“. App-Einladung → Hinweis „brauchst du nicht“
- Code wird beim Tippen geprüft (`check_invitation`, Migration 6, anon, verbraucht nichts, gedrosselt)
- **Bestätigung per Link**
  - Die Mail führt auf `app/web/bestaetigt/`: „Erfolgreich, du kannst den Tab hier schließen und zurückkehren“
  - Die App sieht alle 15 s und beim Zurückkehren nach, ob bestätigt ist (Anmelden im Hintergrund, höchstens 10 Minuten). Knopf „Ich habe den Link angetippt“. Der Code aus derselben Mail geht weiter als Ersatz
  - Mail-Vorlage: [[Mail-Versand einrichten]]
- **Benutzername** (`profiles.display_name`): Pflicht beim Registrieren, 2–30 Zeichen, darf doppelt vorkommen. Konten ohne Namen fragt ein Dialog nach dem Start oder Anmelden
- Ereignisse:
  - `invite_checked{valid}`, `invite_link_opened`, `invite_created{kind}`
  - `signup_submitted{invite, kind}`, `signup_verify_ok{via: link|code}`
  - `username_prompt_shown`, `username_set`
- Tests: Flutter 169 grün, RLS 36 grün

## Offen (Nutzer)
- Migrationen 6 und 7 im SQL-Editor ausführen, dann PR mergen
- Supabase → Emails → Templates → „Confirm sign up“: neue Vorlage einfügen. „Confirm email“ bleibt **an**

## Gelernt
- Kein Python auf dem PC. Perl-Ersetzungen über mehrere Zeilen greifen in CRLF-Dateien nicht (still ohne Wirkung), dafür das Edit-Werkzeug nehmen
- Widget-Tests: Längere Formulare rutschen unter den 800×600-Testbildschirm. Vor `tap` `ensureVisible` aufrufen
- Chrome headless: Fensterbreite unter ~500 px wird ignoriert, Screenshots schmaler Seiten wirken abgeschnitten
- Supabase drosselt Anmeldungen (etwa 30 pro 5 Minuten pro IP). Darum nur alle 15 s nachsehen, ob bestätigt ist
