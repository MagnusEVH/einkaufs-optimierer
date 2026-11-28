---
type: session
datum: 2026-11-28
modell: opus
status: erledigt
---

# 2026-11-28 Angebotsmelder (Schritt 1 und 2)

## Erledigt
- Probe marktguru (von Magnus lokal gestartet, weil Claude blockiert war): Daten taugen, Details in [[Angebotsmelder]]
- Entscheidung festgehalten: [[Angebotsmelder nutzt marktguru inoffiziell]]
- Migration `20261128000005_angebotsmelder.sql`: `offer_watches`, `offer_hits`, `offer_melder_runs`, RLS + Test (37 grün)
- Edge Function `supabase/functions/angebotsmelder/index.ts`
  - `search`: mit Konto, gruppiert nach Marke und Produkt, speichert Treffer gleich mit
  - `daily`: eine Abfrage je Marke und PLZ, höchstens einmal in 20 h
- `.github/workflows/angebotsmelder.yml`: täglich 06:15, nutzt nur die öffentlichen Repo-Variablen
- App
  - Bereich „Angebotsmelder“ oben im Angebote-Tab: Preiszeile, „neu“-Markierung, verschiedene Sorten
  - Such-Seite „Produkt merken“ mit PLZ
  - „Melden, wenn im Angebot“ im Listeneintrag
  - Tests: Flutter 174 grün

## Offen
- Siehe [[Angebotsmelder]] (Bereitstellen, Push)

## Gelernt
- Die Sicherheitsprüfung blockiert Zugriffe mit Schlüsseln, die aus fremden Webseiten gelesen werden. Solche Abfragen startet der Nutzer selbst
- Der öffentliche Key (`sb_publishable_…`) ist kein JWT. Edge Functions, die die App ohne Konto aufruft, brauchen „Verify JWT“ aus und prüfen das Konto selbst
