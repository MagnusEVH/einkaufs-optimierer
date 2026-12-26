---
type: wissen
aktualisiert: 2026-11-28
tags: [supabase, mail, anleitung]
---
# Mail-Versand (Brevo-SMTP)

Grundlage für das Anmelde-System: Ohne eigenes SMTP gehen nur 2 Mails pro Stunde raus, und die Mail-Texte lassen sich nicht ändern (also kein Code in der Mail). **Eingerichtet am 2026-11-28**, siehe [[2026-11-28 Mail-Link 404]].

> [!info] Warum Brevo statt Gmail
> Gmail-SMTP braucht ein App-Passwort, und das setzt die Zwei-Schritt-Bestätigung voraus. Google sperrt beides bei neuen Konten oft für Tage. Brevo (kostenlos, 300 Mails/Tag) geht ohne.

> [!warning] Der SMTP-Schlüssel steht nur bei Brevo und Supabase. Nie in Notizen, Chat oder Repo.

## Stand
| Wo | Einstellung |
|---|---|
| Brevo → Absender | Gmail-Adresse des Projekts, bestätigt |
| Supabase → Emails → SMTP | Host `smtp-relay.brevo.com`, Port `587`, Benutzer = SMTP-Anmeldung aus Brevo (SMTP & API), Passwort = SMTP-Schlüssel, Absendername „Korbi“ (bis 26.12. „Einkaufs-Optimierer“, in Supabase von Hand ändern) |
| Supabase → Rate Limits | 30 Mails pro Stunde (automatisch mit SMTP) |
| Supabase → Providers → Email | Confirm email an, OTP 6 Ziffern, gültig 3600 s, Mindestpasswort 8 |
| Supabase → URL Configuration | Site URL und Redirect URL = `https://magnusevh.github.io/einkaufs-optimierer/` (Redirect mit `**`) |
| Supabase → Templates | „Reset password“ mit `{{ .Token }}` im Betreff und groß im Text. „Confirm sign up“ seit 28.11. mit Bestätigungslink auf `/bestaetigt/`, Code klein als Ersatz (Vorlage unten) |

## Schlüssel erneuern
Brevo → SMTP & API → „SMTP-Schlüssel generieren“ → bei Supabase unter SMTP ins Feld Password einfügen → Save. Alten Schlüssel in Brevo löschen.

## Hinweise
- Absender ist eine Gmail-Adresse ohne eigene Domain: erste Mails landen evtl. im Spam. Saubere Lösung später: eigene Domain mit DKIM/DMARC
- Probe: App → Anmelden → „Passwort vergessen“ → Code kommt in Sekunden → Code und neues Passwort → angemeldet. Am 2026-11-28 erfolgreich auf dem iPhone

## Vorlage „Confirm sign up“ (seit 2026-11-28)
Der Link zeigt auf die Seite `app/web/bestaetigt/` („Erfolgreich, du kannst den Tab schließen“). Sie bestätigt erst per Skript, ein Link-Scanner im Postfach verbraucht ihn also nicht. Die App meldet danach selbst an.

Betreff: `Bitte bestätige deine E-Mail`

```html
<h2>Willkommen bei Korbi</h2>
<p>Tippe auf den Knopf, um deine E-Mail zu bestätigen. Danach kannst du die Seite schließen und zur App zurückkehren.</p>
<p><a href="https://magnusevh.github.io/einkaufs-optimierer/bestaetigt/?token_hash={{ .TokenHash }}&type=email"
      style="display:inline-block;padding:14px 22px;background:#047857;color:#ffffff;border-radius:12px;text-decoration:none;font-weight:600">E-Mail bestätigen</a></p>
<p style="color:#5E554A;font-size:14px">Oder gib in der App diesen Code ein: <strong>{{ .Token }}</strong></p>
<p style="color:#5E554A;font-size:13px">Du hast dich nicht registriert? Dann ignoriere diese Mail.</p>
```
