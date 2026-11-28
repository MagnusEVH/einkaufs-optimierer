---
type: session
datum: 2026-11-28
modell: opus
status: erledigt
---

# 2026-11-28 Registrierung einfacher, altes Cockpit weg

## Erledigt
- Altes In-App-Cockpit (`features/admin/`, Fantasiezahlen) entfernt, samt Abruf-Helfern in `analytics_service.dart`. Ersatz ist das Dashboard unter `/dev/`
- Einladungslink: Teilen schickt `…/einkaufs-optimierer/?einladung=CODE`
  - Ohne Konto: Registrieren öffnet sich mit dem Code, der Code wird sofort geprüft, das Feld ist eingeklappt („Du bist eingeladen zu …“). Nur noch E-Mail und Passwort. Danach geht es direkt in die App, der Startbildschirm wird übersprungen
  - Mit Konto: Rückfrage „… beitreten?“, dann Beitritt
- Code wird schon beim Tippen geprüft (✓ Haushalt / ✗ gilt nicht). Ein ungültiger Code sperrt „Konto anlegen“. Neue Migration `20261128000003_einladung_pruefen.sql` mit `check_invitation` (anon, verbraucht nichts, 300 Fehlversuche pro Stunde insgesamt), RLS-Test dazu (33 grün)
- Mail-Code: Die App kann jetzt beides. Meldet Supabase nach dem Registrieren gleich an (E-Mail-Bestätigung aus), entfällt der Code. Sonst bleibt alles wie bisher
- Ereignisse: `invite_checked{valid}`, `invite_link_opened{signed_in}`, `signup_ok{instant}`, `start_done{via: invite_link}`

## Offen
- Nutzer: Migration 6 im SQL-Editor einspielen (vor dem Merge)
- Nutzer entscheidet: Supabase → Authentication → Sign In / Providers → Email → „Confirm email“ aus. Dann gibt es keinen Mail-Code mehr. Preis: Bei einer vertippten Adresse geht „Passwort vergessen“ nicht. Eine fremde Adresse kann nur eintragen, wer einen Code hat
- iPhone: Ein Link aus Nachrichten öffnet Safari, nicht die Home-Bildschirm-App (getrennter Speicher). Wer sich in Safari registriert, meldet sich in der Home-Bildschirm-App einmal an (der Schlüsselbund füllt das Passwort aus)

## Gelernt
- Kein Python auf dem PC. Perl-Ersetzungen über mehrere Zeilen greifen bei CRLF-Dateien nicht (still ohne Wirkung), dafür das Edit-Werkzeug nehmen
