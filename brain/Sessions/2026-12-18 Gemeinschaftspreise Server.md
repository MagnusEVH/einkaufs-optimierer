---
type: session
datum: 2026-12-18
agent: Claude Code (Loop)
prs: []
tags: [session, daten]
---
# 2026-12-18 – Gemeinschaftspreise (Server-Teil)

## Erledigt
- Migration `20261218000004_gemeinschaftspreise.sql`: Einwilligung, Teilen mit Prüfung, gebündeltes Lesen ([[Gemeinschaftspreise nur gebündelt]])
- RLS-Test (53 grün): ohne Einwilligung nichts, Einzelkonto unsichtbar, Unsinn und Ausreißer verworfen, Widerruf löscht

## Offen
- App: Schalter „Preise teilen“ im Profil, nach dem Bon-Übernehmen teilen, Gemeinschaftspreise im Optimierer nutzen (nach eigenen Bonpreisen, vor Katalog)

## Gelernt
- PGlite-Test mit mehr Konten: `set session_replication_role = replica` umgeht die Einladungs-Trigger beim Anlegen
