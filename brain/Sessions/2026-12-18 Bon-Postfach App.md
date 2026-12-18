---
type: session
datum: 2026-12-18
agent: Claude Code (Loop)
prs: []
tags: [session, daten]
---
# 2026-12-18 – Bon-Postfach in der App

## Erledigt
- Karte „eBons per Mail“ im Angebote-Tab: Adresse `postfach+CODE@…` (kopieren, neu erzeugen mit Rückfrage), offene eBons mit „Einlesen“
- Einlesen holt das PDF, löscht es auf dem Server und gibt es per `sessionStorage` an `bon.html#postfach`; dort der bekannte PDF-Leser
- Build-Variable `RECEIPT_INBOX_ADDRESS` (Repo-Variable), leer = aus
- 6 Tests; im Browser geprüft: Test-PDF aus dem Postfach wird gelesen, Kette REWE erkannt, Speicher danach leer

## Offen
- Braucht den Server-Teil ([[2026-12-18 Bon-Postfach Server]]) live und die Repo-Variable
