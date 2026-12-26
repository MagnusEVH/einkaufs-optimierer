---
type: wissen
aktualisiert: 2026-12-26
tags: [wissen, architektur]
---
# Architektur (Kurzfassung)

- **App:** Flutter Web/PWA, Riverpod, Material 3. 5 Tabs: Liste, Karte, Angebote, Ausgaben, Profil.
- **Daten:** `app/assets/` (Katalog 250 Produkte, Angebote, Stores); Läden deutschlandweit aus OpenStreetMap als Kacheln in `app/assets/stores/`, geladen je Ausschnitt.
- **Optimierer:** lokal in `optimizer_service.dart` (Single- vs. Multi-Store, Cluster ohne Fahrtkosten); Nur in der App. Die alte Edge Function `optimize-route` liegt archiviert in `supabase/archiv/functions/` (nicht deployt).
- **Backend:** Supabase (Postgres mit RLS, Edge Functions), live. Migrationen in `supabase/migrations/` ([[Supabase-Anbindung]]).
- **Preise:** eigene Bons, Übernehmen-Knopf, Gemeinschaftspreise, dazu Prospekte und offene Preise. Die alten Scraper liefern nur Beispieldaten ([[Live-Scraper]]).
- **CI/CD:** GitHub Actions `test` → `build` → `deploy` auf GitHub Pages.

Vollständige Dateizuordnung: [AGENTS.md](../../AGENTS.md)
