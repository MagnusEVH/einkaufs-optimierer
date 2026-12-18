---
type: session
datum: 2026-12-18
agent: Claude Code (Loop)
prs: []
tags: [session, daten]
---
# 2026-12-18 – Bon-Postfach (Server-Teil)

## Erledigt
- Recherche Mail-Eingang: Brevo Inbound und Cloudflare Email Workers brauchen eine eigene Domain → Vorschlag [[Bon-Postfach per Weiterleitung]] (Gmail + Apps Script)
- Migration `receipt_inbox_codes` + `receipt_inbox`, RPC `my_receipt_inbox_code`, Funktion `bon-eingang` (Secret, fail-closed), Apps Script `tools/bon-postfach/Code.gs`
- Tests: 9 Funktionstests, 1 RLS-Test (52 grün)

## Offen
- App: Weiterleitungs-Adresse im Profil zeigen, `bon.html` liest offene Bons aus dem Postfach
- Einrichten durch Magnus: Projekt-Gmail, Secret `BON_EINGANG_SECRET` (Supabase + Skript), Trigger
- Datenschutzerklärung ergänzen
