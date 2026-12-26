---
type: baustelle
status: in Arbeit
prioritaet: mittel
modell: stark
aktualisiert: 2026-12-26
tags: [baustelle]
---
# Supabase-Anbindung

Live seit 27.11.2026: Konten, Gruppen, gemeinsame Liste, Ausgaben. Ohne Zugangsdaten im Build läuft die App im Demo-Modus.

## Nächste Schritte
- [x] Plan vorlegen – 2026-11-26 (Stufen 0–7, liegt privat beim Nutzer)
- [x] Neue Basis-Migration Konten/Haushalte mit RLS-Tests (PGlite) – 2026-11-26
- [x] Stufe 0 beim Nutzer: Region, SMTP, Registrierung, alte Edge Functions
- [x] Migration ins Projekt einspielen
- [x] Workflow: Zugangsdaten per `--dart-define` an den Build geben
- [x] `main.dart`: `SupabaseService.initialize(url, anonKey)`
- [x] Demo-Modus als Fallback behalten

> [!warning] Nur den Publishable/Anon-Key in die App – nie `service_role`/`sb_secret_…`.

- [x] SMTP (Brevo) und Mail-Vorlagen mit Code, siehe [[Mail-Versand einrichten]] – 2026-11-28
- [x] Admin eingetragen – 2026-11-28
- [x] Zwei-Geräte-Test (iPhone + PC) – 2026-11-28
- [x] Anmelde-System per Code, ohne Sackgassen (PR #36) – 2026-11-28
- [x] Alte Edge Functions: nie deployt, Code archiviert – 2026-11-28
- [x] Backup-Repo (privat) mit täglichem Lauf angelegt – 2026-11-28
- [ ] Geheimnis `SUPABASE_DB_URL` im Backup-Repo setzen und ersten Lauf starten (Magnus)
