---
type: session
datum: 2026-12-18
agent: Claude Code (Opus 5.5)
prs: []
tags: [session, sicherheit]
---
# 2026-12-18 – Karten-Tageslimit und Schlüsselprüfung

## Erledigt
- **Tageslimit je Konto für den Wegplaner (V55):** Migration [`20261218000001_karten_tageslimit.sql`](../../supabase/migrations/20261218000001_karten_tageslimit.sql), Tabelle `map_api_usage` (RLS ohne Policy) und RPC `use_map_quota` (nur `service_role`, atomar unter Sperre je Art und Tag, UTC-Tag wie ORS)
  - Je Konto und Tag: **40 Straßenwege-Planungen (Matrix), 30 Adresssuchen**. Gesamt: 450 / 900 (ORS kostenlos: 500 / 1.000)
  - Funktion `wegplaner` zählt nach der Eingabeprüfung und vor ORS, Konto-ID nur aus dem Token. 429 bei Limit, 503 wenn der Zähler fehlt (fail closed)
  - App: Hinweis „Tageslimit erreicht, bis dahin geschätzt“, Adresssuche mit eigener Meldung, Zwischenspeicher für gleiche Matrix-Anfragen in der Sitzung
  - Tests: 5 neue Funktionstests, 1 RLS-Test (Konto/anon dürfen weder zählen noch lesen noch gutschreiben), 1 Flutter-Test
- **Schlüsselprüfung** (Repo, Historie, GitHub, Live-Seite, Supabase): siehe unten
- Zeitzünder in `offer_import_test` behoben (fester Testtag statt heute)

## Ergebnis Schlüsselprüfung
- Repo und alle 213 Commits: keine Server-Schlüssel, keine JWTs, kein ORS-Key. Nur der **alte** Carto-Key (base64) in der Historie, rotiert am 22.11.
- Live-Bundle: enthält nur den neuen Carto-Key und den Publishable Key von Supabase (beides absichtlich öffentlich)
- Carto-Key ist **auf die Domain beschränkt** (fremde Domain/ohne Referer → 403). V2 erledigt
- Supabase mit öffentlichem Key: alle 15 Tabellen → `permission denied`, beide Funktionen ohne Konto → 401
- GitHub: Secret Scanning + Push-Schutz an, Workflow-Rechte nur lesen
- Hinweise: alte Repo-Secrets `SUPABASE_ANON_KEY`/`SUPABASE_URL` ungenutzt (CI nutzt Variablen), Dependabot-Warnungen aus, Actions per Tag statt Commit-Hash

## Offen
- **Einspielen (Reihenfolge wichtig):** erst Migration im SQL-Editor, dann `wegplaner` neu bereitstellen (sonst 503 durch fail closed)
- Carto lässt sich nicht je Konto begrenzen (Kacheln laden direkt im Browser). Ginge nur über einen Kachel-Proxy, kostet eine Funktions-Ausführung je Kachel

## Gelernt
- Zeitabhängige Tests mit festem Datum: [[Stolperfallen]]
