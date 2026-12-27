---
type: wissen
tags: [wissen, supabase]
---
# Prospekt-Angebote einrichten (Lidl)

Weg: PC (Montag 07:00) → Funktion `prospekt-eingang` → Tabelle `leaflet_offers` → Angebote-Tab.

## Einmal einrichten
1. **Tabelle:** Supabase → SQL Editor → Inhalt von [20261227000003_prospekt_angebote.sql](../../supabase/migrations/20261227000003_prospekt_angebote.sql) ausführen. Vorher müssen alle älteren Migrationen drin sein.
2. **Geheimnis erzeugen** (PowerShell, landet nur in der Zwischenablage):
   ```powershell
   $b = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); -join ($b | ForEach-Object { $_.ToString('x2') }) | Set-Clipboard
   ```
3. **Supabase:** Edge Functions → Secrets → `PROSPEKT_EINGANG_SECRET` mit diesem Wert.
4. **Funktion:** `prospekt-eingang` anlegen, Inhalt von [index.ts](../../supabase/functions/prospekt-eingang/index.ts), „Verify JWT“ **aus**.
5. **PC:** in `E:\prospekt_pipeline\.env` `KORBSTER_URL=https://<projekt>.supabase.co/functions/v1/prospekt-eingang` und `KORBSTER_SECRET=` (derselbe Wert).
6. **Erstes Senden:** `run_pipeline.bat --upload-only`

## Fehler in pipeline.log
- 403: Geheimnis stimmt nicht überein · 503: Secret fehlt in Supabase
- 409: weniger als halb so viele Angebote wie vorher (Datenbank auf dem PC neu?). Alter Stand bleibt. Gewollt? Dann erst `delete from public.leaflet_offers;`
- 422: über 10 % der Zeilen unbrauchbar, Format geändert

## Abschalten
Secret `PROSPEKT_EINGANG_SECRET` löschen, dann im SQL Editor `delete from public.leaflet_offers;`. Der Abschnitt verschwindet von selbst.
