---
type: session
datum: 2026-12-26
agent: Claude (Opus)
prs: []
tags: [session, datenschutz]
---
# 2026-12-26 – Impressum und Datenschutz

## Erledigt
- Eigene Seiten `/impressum/` und `/datenschutz/`, Links auf dem Startbildschirm und im Profil
- Angaben kommen aus Repo-Secrets (`IMPRINT_*`). Fehlt eine Pflichtangabe, gehen weder Seiten noch Links live (`app/tool/legal/fuellen.js`, Test `backend_tests/test_rechtliches.js`)
- Suchprotokolle des Angebotsmelders werden nach 30 Tagen gelöscht (Migration `20261227000001`)

## Offen
- Repo-Secrets setzen, Migration `20261227000001` einspielen
- Text vor dem öffentlichen Start fachlich prüfen lassen

## Gelernt
- Eine Datenschutzerklärung immer Tabelle für Tabelle gegen das Schema prüfen. Tabellen zur Drosselung enthalten auch Kontobezug
