# AGENTS.md – Korbster (Repo: einkaufs-optimierer) Projekt-Leitfaden

Die App heißt seit 26.12.2026 **Korbster**. In Texten für Nutzer nur noch dieser Name. Repo, Adresse und interne Bezeichner behalten den alten Namen.

Dieser Leitfaden dient als verbindliche Orientierung für alle KI-Agenten (Claude Code, Antigravity/Gemini u. a.), um unnötige Datei-Scans zu vermeiden und Änderungen direkt zielgerichtet umzusetzen.

**Single Source of Truth:** `AGENTS.md` gilt für alle Agenten. Die Antigravity-Regel [.agents/rules/plan_on_complex_prompts.md](.agents/rules/plan_on_complex_prompts.md) verweist hierher und darf ihr nicht widersprechen. `CLAUDE.md` importiert nur `AGENTS.md` und `brain/Home.md`. Verlangt ein weiteres Tool eine eigene Datei (z. B. `GEMINI.md`), dort ebenfalls nur verweisen, keine Regeln duplizieren.

---

## ⚡ Wichtigste Arbeitsregel: Automatische Plan-Erstellung bei komplexen Prompts

Wenn ein Prompt **komplex** ist (definiert als: betrifft mehr als 1 Datei, erfordert neue Datenmodelle, Architektur-Entscheidungen, neue API-Endpunkte, Refactoring oder State-Management-Änderungen), gilt ausnahmslos:

1. **Keine voreiligen Code-Edits durchführen.**
2. **Zuerst einen kompakten Umsetzungsplan vorlegen:**
   - **Ziel:** 1–2 Sätze zur beabsichtigten Lösung.
   - **Betroffene Dateien:** Exakte Auflistung der Dateien, die gelesen/geändert werden (inkl. Markdown-Links).
   - **Geplante Schritte:** Nummerierte Stichpunkte der konkreten Änderungen.
   - **Offene Fragen / Risiken:** Falls Unklarheiten oder Seiteneffekte bestehen.
3. Erst nach Vorlage des Plans (oder bei klarem Auftrag im selben Schritt geordnet nach Plan) die Dateien punktgenau editieren.

---

## 🧠 Zweites Gehirn (`brain/`) – Pflicht für jeden Auftrag

`brain/` ist der Obsidian-Vault mit Projektwissen. Der Nutzer liest ihn lokal (Obsidian Git, Auto-Pull); Agenten in der Cloud und in Antigravity pflegen ihn. Ablauf und Sync: `brain/Wissen/Arbeitsablauf.md`.

**Zu Beginn:**
1. `brain/Home.md` lesen (Stand, offene Baustellen).
2. Nur die zur Aufgabe passenden Notizen öffnen (Baustelle, Entscheidung, `Wissen/Stolperfallen.md`) – nicht den ganzen Vault.

**Am Ende (vor dem Commit, im selben Branch):**
1. Session-Notiz `brain/Sessions/JJJJ-MM-TT Thema.md` nach `brain/_Vorlagen/Session.md` anlegen: Erledigt, Offen, Gelernt, PR/Branch. Mehrere Aufträge am selben Tag zum selben Thema: bestehende Notiz ergänzen.
2. Betroffene Baustelle aktualisieren (`status`: `offen` / `in Arbeit` / `erledigt`, `aktualisiert`, Nächste Schritte). Neue Baustelle → neue Notiz nach Vorlage.
3. Grundsätzliche Entscheidungen als Notiz in `brain/Entscheidungen/` (Kontext, Entscheidung, Folgen); bestehende nie umschreiben, sondern `status: ersetzt` + Link auf die neue.
4. Neue Fallen/Workarounds in `brain/Wissen/Stolperfallen.md`.
5. `brain/Home.md` aktualisieren (Stand, offene Baustellen, letzte Session).

**Regeln:**
* Notizen knapp halten (Stichpunkte, Links statt Wiederholung). Pflege ist eine Aufgabe für ein günstiges Modell.
* Obsidian-Markdown gemäß Skill `obsidian-markdown`: Properties (Frontmatter), `[[Wikilinks]]` zwischen Notizen, Callouts. Links auf Repo-Dateien außerhalb von `brain/` als normale relative Markdown-Links.
* Dateinamen ohne Punkte außer der Endung (sonst brechen Wikilinks).
* **Keine Secrets, Keys, Tokens oder persönlichen Daten** in Notizen – das Repo liegt auf GitHub.
* Notizen des Nutzers nicht löschen oder umschreiben; nur ergänzen. Bei Widerspruch nachfragen.
* `brain/Übersicht.base` zeigt Baustellen/Entscheidungen/Sessions über die Properties `type`, `status`, `prioritaet`, `modell`, `datum` – diese Namen beibehalten.
* Reine Frage-Antwort ohne Änderungen am Repo braucht keine Session-Notiz.

---

## 🗺️ Projekt-Architektur & Dateizuordnung

Das Projekt ist ein **Einkaufs-Optimierer für den deutschen Lebensmittel- und Drogeriemarkt** (Lidl, Aldi Süd, Rewe, Netto, DM, Rossmann) mit Multi-Store-Routing, Coupon-Wallet und Supabase/PostGIS-Backend.

### 1. Flutter Frontend (`app/lib/`)
*Framework: Flutter 3, State Management: `flutter_riverpod`, Theme: Material 3, Marineblau und Elfenbein (`core/theme/app_theme.dart`).*

| Feature / Ordner | Zuständige Dateien | Zweck & Inhalt |
| :--- | :--- | :--- |
| **Shopping List** | `app/lib/features/shopping_list/shopping_list_screen.dart`<br>`list_header.dart`, `list_baskets.dart` (Körbe je Warengruppe), `list_strips.dart` (Hinweise), `item_sheet.dart`, `usual_items.dart` („Wie gewohnt“)<br>`app/lib/features/shopping_list/shopping_list_controller.dart`<br>`app/lib/core/services/product_facets.dart` + `shopping_list/refine_picker.dart` („Anpassen“: Marke → Sorte → Größe, Wahl steht im Namen „Schokolade · Milka Alpenmilch“); mehr Marken aus `offer_products.dart` (übernommene Angebote) und `brand_directory.dart` (Open Food Facts) | Einkaufsliste, Schnellauswahl aus Katalog, Mengenanpassung |
| **Optimizer Engine UI** | `app/lib/features/optimizer/optimizer_screen.dart`<br>`app/lib/features/optimizer/trip_mode_panel.dart` (Von hier / Zur Arbeit / Nach Hause, Stopps 1–3, Meine Orte) | Ergebnisansicht für Single-Store vs. Split-Store (Multi-Shop-Optimierung) |
| **Stores & Karte** | `app/lib/features/stores_map/stores_screen.dart` (State, AppBar, Karte)<br>`core/services/store_directory.dart` lädt Kacheln aus `app/assets/stores/` (alle Läden in Deutschland aus OSM, 0,5° × 0,5°, erzeugt von `scrapers/osm_stores.js`) nur für Ausschnitt bzw. Umkreis (`loadArea`, `ensureAround`, `ensureBetween`; `all` = nur Geladenes)<br>`stores_map/map_zoom.dart` (alle Zoomwerte, Rang je Laden: Vorliebe → Größe, gestaffeltes Ein-/Ausblenden; kein Zusammenfassen)<br>`stores_map/where_to_buy_screen.dart` (Suche „Wo gibt es …?“), `widgets/report_sheet.dart` + `widgets/store_reports_section.dart` („Gibt's hier“ melden/anzeigen)<br>`stores_map/store_filters.dart`, `chain_style.dart`, `map_tile_style.dart`<br>`stores_map/widgets/` (`map_filter_bar.dart`, Marker je Kette, Detail-Sheet, Liste) | Filialanzeige deutschlandweit, Kategorie-Filter, unter Zoom 11 nur Hinweis, Marker mit Kettenname (ALDI Nord/SÜD getrennt) |
| **Angebotsmelder** | `app/lib/features/offer_alert/offer_alert_section.dart`<br>`app/lib/core/services/offer_watch_service.dart` | Gemerkte Produkte oben im Angebote-Tab, Suche/Merken, Glocke im Listeneintrag |
| **Prospekte (Kettenangebote)** | `app/lib/features/offer_alert/chain_offers_section.dart`<br>`app/lib/core/services/chain_offer_service.dart` | Abschnitt „Prospekte“ im Angebote-Tab: `chain_offers` (PrijsProfeet) mit Kettenfilter, Suche, Pflicht-Link „PrijsProfeet“. Dazu Lidl, Kaufland und von Hand abgelegte Prospekte aus `leaflet_offers` (eigene Quellenangabe; Ketten von PrijsProfeet haben Vorrang; nur Anzeige, nicht im Optimierer). Nur mit Konto und Daten sichtbar |
| **Bon-Postfach** | `app/lib/features/wallet/receipt_inbox_card.dart`<br>`app/lib/core/services/receipt_inbox_service.dart`<br>`core/services/bon_handoff/` (PDF per sessionStorage an `bon.html#postfach`) | Karte „eBons per Mail“ im Angebote-Tab: eigene Weiterleitungs-Adresse, offene eBons einlesen. Nur mit Konto und `RECEIPT_INBOX_ADDRESS` |
| **Gemeinschaftspreise** | `app/lib/core/services/community_price_service.dart`<br>`app/lib/features/profile/price_sharing_tile.dart` | Schalter „Bonpreise mit anderen teilen“ (Profil → Datenschutz), Teilen nach dem Bon (`offer_import_service.dart`), Median im Optimierer: eigener Bon > Gemeinschaft > Katalog (`OptimizerService.unitPrice`) |
| **Offene Preise** | `app/lib/core/services/open_price_service.dart`, `price_match.dart` (Zuordnung fremder Namen zum Katalog, streng; neue Bezeichnung = Zeile in `_rules` + `matcherVersion` erhöhen), `ean_match.dart` (von Hand geprüfte Strichcodes, gehen vor) | Lädt `current_prices` (angemeldet, nur bei neuer Version), Rückfall auf `open_prices`. Namensnennung unter Profil → Rechtliches |
| **Preisherkunft** | `app/lib/core/models/price_info.dart`, `core/widgets/price_origin_label.dart`, `core/services/price_loader.dart` (alles beim Start und nach Anmeldung laden), `known_price_service.dart` (`assets/known_prices.json`: Preise aus Händlermeldungen und Presse, nur mit geprüfter Quelle eintragen, 180 Tage gültig), `leaflet_price_service.dart` (Prospekte, ≤ 24 h, Pflicht-Link) | `OptimizerService.priceOf`: eigener Bon > Gemeinschaft > Open Prices > Meldung > geschätzt; Angebot/Prospekt, wenn günstiger. **Schätzwerte begründen nie eine Ersparnis oder einen weiteren Stopp** |
| **Ausgaben & Teilen** | `app/lib/features/expenses/expenses_screen.dart` (Tab, Umschalter Meine/Gruppe, Belegdetail)<br>`expenses/split_screen.dart` (Aufteilen: Zahler, Positionen auf Personen, Schlüssel, Menge/€ je Einheit)<br>`expenses/group_balance.dart` (Saldo, wer zahlt wem, Ausgleiche), `expenses/group_overview.dart` (Ring: wer hat wie viel bezahlt)<br>`core/services/expense_rights.dart` (Rechte für die Anzeige: Owner schaltet „nur Admins“, Ausgleiche nur Beteiligte/Admins)<br>`core/services/split_calculator.dart` (Anteile auf den Cent, Salden, Ausgleich), `expense_service.dart`, `participant_service.dart`, `settlement_service.dart`, `models/purchase.dart`, `models/settlement.dart` | Bons als Ausgabe, in Gruppen teilen (nur mit Konto), universelle Bons (Tanken: Liter, €/l). Bon-Erkennung: `app/web/bon/parse.js` |
| **Auszüge** | `app/lib/features/export/export_sheet.dart` (beide Blätter), `core/services/expense_export.dart` (PDF-Stil, Ausgaben als PDF/CSV), `data_export.dart` („Meine Daten“), `core/services/file_saver/` (Teilen-Menü am Handy, sonst Download) | Ausgaben-Tab → Teilen-Zeichen; Profil → „Meine Daten herunterladen“. Neue Tabellen mit Nutzerdaten immer in `my_data_export` und bei Fristen in `private.cleanup_old_data` ergänzen |
| **Wallet & Coupons** | `app/lib/features/wallet/wallet_screen.dart` | Tab „Angebote & Vorteile“: oben „Deine Karten“ (`LoyaltyStrip` aus `my_apps/`), Coupon-Tresor, Wochenangebote |
| **Preismeldungen** | `app/lib/features/price_reports/price_report_screen.dart` | Community-Preismeldungen, Quittungs- und Bon-Upload |
| **Settings** | `app/lib/features/settings/settings_screen.dart` | Store-Präferenzen, Umkreis-Filter, Transportmittel (Auto/Fahrrad/Fuß) |
| **Core Models** | `app/lib/core/models/` | `product.dart`, `list_item.dart`, `store.dart`, `optimization_result.dart`, `loyalty_wallet.dart`, `user_preferences.dart` |
| **Core Services** | `app/lib/core/services/` | `catalog_service.dart` (Katalog & Cache)<br>`optimizer_service.dart` (Optimierungs-Algorithmus)<br>`supabase_service.dart` (Supabase Client & Offline-Fallback)<br>`wallet_service.dart` (Karten & Coupons)<br>`location_service.dart` (Geolocator)<br>`route_service.dart` (Funktion `wegplaner`, Schätzung als Rückfall), `my_places_service.dart` (Zuhause/Arbeit nur lokal), `opening_hours.dart` (OSM-Öffnungszeiten)<br>`where_to_buy.dart` (Wo gibt es X: Meldungen über RPC, Rangfolge gemeldet → vermutlich → vielleicht), `specialty_items.dart` (Spezialartikel mit Küche → Ladentyp; fehlt etwas, eine Zeile ergänzen) |
| **Config** | `app/lib/core/config/app_config.dart` | Kachel-URLs, Carto-Key (`--dart-define=CARTO_API_KEY`) |
| **Weitere Services** | `app/lib/core/services/` | `preferences_storage.dart`, `notification_service.dart`, `analytics_service.dart`, `grundartikel.dart` (Alltagsartikel wie bei Bring!: Icon, Warengruppe, Synonyme, ohne Preis; fehlt etwas, eine Zeile ergänzen; eigene Icons `bild:<motiv-id>`, Quelle `app/tool/icons/bilder/`, bauen mit `node app/tool/icons/bauen.js`, Anzeige über `ItemIcon`) |
| **Weitere Screens** | `app/lib/features/` | `onboarding/`, `profile/`, `my_apps/` (Händler-Apps: `LoyaltyStrip` im Angebote-Tab, `MyAppsScreen` als Unterseite), `expenses/` (Tab Ausgaben), `shopping_list/post_shopping_summary_dialog.dart` |
| **App Entry** | `app/lib/main.dart` | Theme, ProviderScope, NavigationBar mit 5 Tabs (Liste, Karte, Angebote, Ausgaben, Profil); Indizes in `core/app_navigation.dart` |

### 2. Backend & Datenbank (`supabase/`)
*PostgreSQL bei Supabase, Row Level Security (RLS) und RPC-Funktionen. PostGIS erst wieder, wenn Filialen auf den Server ziehen.*

| Ordner / Datei | Zweck |
| :--- | :--- |
| `supabase/migrations/20261126000001_konten_haushalte.sql` | Konten, Haushalte, Mitglieder, Einladungen (nur Hash), gemeinsame Einkaufsliste, Admin-Statistik. Registrierung nur mit Einladungscode oder Allowlist, Haushalt erst nach E-Mail-Bestätigung. Alles mit RLS |
| `supabase/migrations/20261128000002_nutzungsdaten.sql` | Nutzungsdaten (`app_events`): Einliefern nur über `track_events` (gedrosselt, auch ohne Konto), Lesen nur für Admins (`admin_overview`, `admin_funnel`, `admin_paths`, `admin_recent_events`). Keine Freitexte, 180 Tage |
| `supabase/migrations/20261128000003_einladung_pruefen.sql` | `check_invitation(code)`: Einladungscode vor dem Registrieren prüfen (auch ohne Konto, verbraucht nichts, gedrosselt). Für den Einladungslink `?einladung=CODE` |
| `supabase/migrations/20261128000004_app_einladung.sql` | Einladen in die App (`create_app_invitation`, jedes Konto, 10 pro Tag): Einladung ohne Haushalt, der Neue bekommt nach Bestätigung einen eigenen. `check_invitation` liefert Art (app/group) und Einladenden |
| `supabase/migrations/20261128000005_angebotsmelder.sql` | Angebotsmelder: `offer_watches` (gemerkte Marke+Produkt+PLZ, `*` = ganze Marke, max. 30), `offer_hits` (Angebote, nur Funktion schreibt, Konto sieht nur Gemerktes), `offer_melder_runs` (Drossel) |
| `supabase/migrations/20261129000001_wo_gibt_es.sql` | „Gibt's hier“: `product_reports` (eine Meldung je Konto/Laden/Produkt, 30 pro Tag). Lesen für alle Konten nur gebündelt über `reports_for_product`/`reports_for_store` (ohne `user_id`), melden über `report_product`, zurückziehen über `delete_report`. Tabelle direkt: nur eigene Zeilen lesen |
| `supabase/migrations/20261218000001_karten_tageslimit.sql` | Tageslimit für den Wegplaner: `map_api_usage` (RLS, keine Policy) und `use_map_quota` (nur `service_role`, atomar). Grenzen stehen in `wegplaner/index.ts` (`LIMITS`) |
| `supabase/migrations/20261218000002_kettenangebote.sql` | Kettenangebote (PrijsProfeet): `chain_offers` (Lesen nur angemeldet und nur ≤ 24 h alt, Schreiben nur Funktion), `chain_offer_runs` (Drossel) |
| `supabase/functions/kettenangebote/` | Edge Function (Deno): `sync` (max. 1× in 20 h, ohne Geheimnis) holt Prospekt-Angebote aus der PrijsProfeet-API. Ohne Key nur ALDI Süd; Secret `PRIJSPROFEET_API_KEY` (gratis) schaltet ALDI Nord, Penny, Netto (Nord), Denns frei. Bedingungen: Link „PrijsProfeet“ wo die Daten erscheinen, ≤ 24 h speichern, kein öffentlicher Feed. „Verify JWT“ aus, Anstoß im Workflow `angebotsmelder.yml`. Test: `node backend_tests/test_kettenangebote_function.js` |
| `supabase/migrations/20261218000003_bon_postfach.sql` | Bon-Postfach: `receipt_inbox_codes` (geheimer Code je Konto, nur über `my_receipt_inbox_code(renew)`), `receipt_inbox` (weitergeleitete eBon-PDFs, Konto liest/löscht nur eigene, Einliefern nur Funktion, 30 Tage) |
| `supabase/functions/bon-eingang/` | Edge Function (Deno): nimmt eBon-PDFs aus dem Projekt-Postfach an (`to` mit `+code@`), nur mit Secret `BON_EINGANG_SECRET` (ohne → 503), nur echte PDFs, 5 je Mail, 50 offen je Konto. „Verify JWT“ aus. Aufrufer: [tools/bon-postfach/Code.gs](tools/bon-postfach/Code.gs) (Google-Apps-Script). Test: `node backend_tests/test_bon_eingang_function.js` |
| `supabase/migrations/20261218000004_gemeinschaftspreise.sql` | Gemeinschaftspreise: Bonpreise aller Konten nur mit Einwilligung (`set_price_sharing`, Widerruf löscht), teilen über `share_observed_prices` (Format/Datum/Ausreißer > Faktor 3 geprüft, 300/Tag), lesen nur gebündelt über `community_prices(region)` (Median, ab 2 Konten, 30 Tage). Tabellen ohne direkten Zugriff, Daten 90 Tage |
| `supabase/migrations/20261218000005_offene_preise.sql` | Offene Preise: `open_prices` (Open Prices, ODbL, DE, 30 Tage; Lesen nur angemeldet), `open_price_runs` (Drossel) |
| `supabase/migrations/20261225000001_aufteilen.sql` | Ausgaben teilen und universelle Bons (additiv): `save_purchase` nimmt `items[].for` als Liste (1–50 Teilnehmer), `unit`/`unit_price_mills` (z. B. Tanken €/l) und `purchases.merchant` (1–60 Zeichen). `settlements` (Ausgleichszahlungen, Lesen nur Mitglieder, Schreiben nur über `save_settlement`/`delete_settlement`, Ehemalige erlaubt, 200 pro Tag) |
| `supabase/migrations/20261225000002_gruppenrechte.sql` | Gruppenrechte (additiv): `households.expense_mode` (`all` Standard / `admins`, nur Gründer per `set_expense_mode`), `household_members.is_admin` (nur Gründer per `set_member_admin`, Gründer immer Admin). Trigger auf `purchases`/`settlements`: im Modus `admins` legen Mitglieder nur selbst bezahlte Einkäufe an und ändern/löschen nur eigene; Ausgleiche immer nur Beteiligte oder Admins. Fremdschlüssel-Folgen (Konto/Gruppe gelöscht) und Server ohne `auth.uid()` ungeprüft |
| `supabase/migrations/20261226000001_loeschfristen_und_auszug.sql` | `private.cleanup_old_data()` täglich über pg_cron (`korbi-loeschfristen`), `my_data_export()` für die Auskunft (nur eigenes Konto) |
| `supabase/migrations/20261227000001_loeschfrist_protokolle.sql` | `private.cleanup_old_data()` löscht auch Suchprotokolle (30 Tage) und Einladungs-Fehlversuche (1 Tag) |
| `supabase/migrations/20261227000002_preise_kompakt.sql` | Kompakter Preisspeicher im eigenen Schema `open_data` (nur Open Prices, ODbL, nie mit Nutzerdaten mischen; kein direkter Zugriff): aktueller Median je EAN und Kette (180 Tage), Verlauf nur bei Änderung (2 Jahre). `ingest_open_prices` (nur `service_role`, atomar), `current_prices(p_have)` (angemeldet, liefert nur bei neuer Version Daten). `community_prices` fällt von der Region auf bundesweit zurück (ab 2 Konten). Größe messen: `node supabase/tests/groesse.mjs` |
| `supabase/migrations/20261227000003_prospekt_angebote.sql` | Prospekt-Angebote aus der eigenen Pipeline (Lidl, Kaufland, weitere von Hand): `leaflet_offers` (Lesen nur angemeldet, nur nicht Abgelaufenes), `replace_leaflet_offers` (nur `service_role`, ersetzt je Kette in einer Transaktion, lehnt Einbruch unter 50 % ab) |
| `supabase/functions/prospekt-eingang/` | Edge Function (Deno): nimmt die Angebote vom PC an (Repo `prospekt_pipeline`, `uploader.py`), Ketten laut `RETAILERS`, nur mit Secret `PROSPEKT_EINGANG_SECRET` (ohne → 503). „Verify JWT“ aus. Einrichten und Abschalten: `brain/Wissen/Prospekt-Angebote einrichten.md`. Test: `node backend_tests/test_prospekt_eingang_function.js` |
| `supabase/functions/offene-preise/` | Edge Function (Deno): `sync` (ohne Geheimnis) spielt die Tagesdatei vom Branch `preisdaten` über `ingest_open_prices` ein. Nie die API von Open Prices abrufen (robots.txt sperrt `/api/`). Prüft Format, Größe, Alter und Mengeneinbruch (< 70 %). Sperre wie bei `kettenangebote` und `angebotsmelder`: nach Erfolg 20 h Ruhe, nach Fehler neuer Versuch ab 30 min, höchstens 3 Fehlversuche. „Verify JWT“ aus. Test: `node backend_tests/test_offene_preise_function.js` |
| `tools/offene-preise/`, `tools/anstoss.mjs` | Workflow `angebotsmelder.yml`: baut aus dem offiziellen Tages-Dump von Open Prices (Hugging Face, ODbL) die kompakte Datei, legt sie als einzigen Commit auf den Branch `preisdaten` und stößt die drei Funktionen an (05:15, 06:45, 08:45 UTC, rot bei Problemen). Test: `node backend_tests/test_offene_preise_dump.js` |
| `supabase/functions/angebotsmelder/` | Edge Function (Deno): `search` (mit Konto, 30/h) und `daily` (max. 1× in 20 h, ohne Geheimnis). Quelle marktguru, **inoffiziell** (Entscheidung Magnus 28.11., AGB-Risiko). Bereitstellen mit „Verify JWT“ aus. Täglicher Anstoß: `.github/workflows/angebotsmelder.yml` |
| `supabase/functions/wegplaner/` | Edge Function (Deno) für die Arbeitsroute: `geocode` (Adresssuche DE) und `matrix` (Straßenentfernungen, 2–50 Punkte) über OpenRouteService. Nur mit Konto (auth.getUser), Tageslimit je Konto (429), Geheimnis `ORS_API_KEY`, „Verify JWT“ aus. Test ohne Deno: `node backend_tests/test_wegplaner_function.js` |
| `supabase/tests/` | RLS-Tests mit PGlite (Postgres in Node, ohne Docker): `cd supabase/tests && npm ci && npm test`. `supabase_shim.sql` baut `auth`, Rollen und Standardrechte von Supabase nach |
| `supabase/archiv/` | Alte Migrationen (nicht installierbar, Rechte-Lücken). Nicht mehr anwenden, nur als Nachschlagewerk |
| `supabase/archiv/functions/` | Alte Edge Functions (ohne Auth-Prüfung, V23). Nicht deployt (geprüft 2026-11-28), nicht mehr deployen. Nur Nachschlagewerk |

### 3. Scrapers & Normalizer (`scrapers/`)
*Node.js basierte Web- & API-Scraper für Discounter und Supermärkte.*

| Datei / Ordner | Zweck |
| :--- | :--- |
| `scrapers/connectors/aldi_sued_scraper.js` | Aldi Süd Angebote & Preise |
| `scrapers/connectors/lidl_scraper.js` | Lidl Sortiment & Aktionspreise |
| `scrapers/connectors/rewe_scraper.js` | Rewe Filialpreise & Angebote |
| `scrapers/connectors/dm_scraper.js` | DM Drogerie Markt |
| `scrapers/connectors/rossmann_scraper.js` | Rossmann Drogerie |
| `scrapers/connectors/netto_scraper.js` | Netto Marken-Discount |
| `scrapers/normalizer.js` | Mengeneinheiten-Harmonisierung (€/kg, €/l) |
| `scrapers/vault_service.js` | Speicherung und Validierung von Coupon-Payloads |
| `scrapers/base_scraper.js` | Basisklasse (`safeFetch`, Promo-Gültigkeitsdaten) |
| `scrapers/run_rlp_scraping.js` | Master-Runner (Bingen 55411 / Oberwesel 55430), schreibt `app/assets/live_scraped_offers_rlp.json` |
| `scrapers/price_quality_monitor.js` | Preisqualitäts-Check |
| `scrapers/off_brands.js` | Markenliste je Warengruppe aus Open Food Facts (ODbL) → `app/assets/brands_off.json` für „Anpassen“. Vorher `cd app && flutter test tool/off_brands/dump_groups_test.dart`. Ausnahme von der robots.txt-Regel, freigegeben von Magnus am 12.12.: nur von Hand, selten, gedrosselt; `--nachholen` holt fehlgeschlagene Gruppen nach |
| `scrapers/osm_stores.js` | Alle Läden in Deutschland aus OpenStreetMap (Overpass, je Bundesland in `REGIONS`) → Kacheln `app/assets/stores/<y>_<x>.json` + `index.json`. Ladengröße S/M/L (Format, Kette, Gebäude-Umrissbox; leer = unbekannt), ALDI Nord/Süd je Land bzw. Nachbarn. Aufruf `node scrapers/osm_stores.js --raw-dir <ordner>` (setzt nach Abbruch fort), `--only DE-SL` zum Testen. Weicht bei Überlast auf Overpass-Spiegel aus. Etwa monatlich. Alte IDs: `scrapers/data/legacy_store_ids.json` |

### 4. Tests (`backend_tests/`)
*Automatisierte Tests zur Validierung der Optimierungs- und Scraping-Logik.*
* `backend_tests/test_optimization_engine.js`: Prüft Single- vs. Multi-Store Algorithmus.
* `backend_tests/test_clustering.js`: Prüft PostGIS Distanz- und Filial-Clustering.
* Weitere: `test_catalog_integrity.js`, `test_phase2_preferences.js`, `test_phase3_offers_and_wallet.js`, `test_stufe_b_scraping_and_vault.js`.
* `backend_tests/test_osm_stores.js`: OSM-Export (Ketten, Größe, ALDI, Kacheln) und die eingecheckten Kacheln.
* Flutter: `app/test/` (`widget_test.dart`, `optimizer_service_test.dart`, `store_filters_test.dart` (echte Kacheln), `map_zoom_test.dart` (Staffelung, Marker, Kachel-Lader), `wallet_service_test.dart`).

### 5. Sonstiges
* `app/web/bestaetigt/` – Ziel des Bestätigungslinks aus der Registrierungs-Mail („Erfolgreich, Tab schließen“), bestätigt per `POST /auth/v1/verify`. Mail-Vorlage: `brain/Wissen/Mail-Versand einrichten.md`. Die App merkt die Bestätigung selbst (`AuthFlow.checkConfirmed`).
* Benutzername = `profiles.display_name`, Pflicht beim Registrieren; alte Konten fragt `app/lib/features/account/username_prompt.dart`.
* **Keine Dateien von Dritten:** Schriften (`app/web/fonts/`, holen mit `node app/tool/web_fonts/holen.js`, nach jedem Flutter-Update), Texterkennung und PDF-Leser (`app/web/vendor/`) liegen auf dem eigenen Server. Wächter: `backend_tests/test_eigene_dateien.js`.
* **Impressum und Datenschutz:** Vorlagen `app/web/impressum/`, `app/web/datenschutz/`, gefüllt von `app/tool/legal/fuellen.js` in der CI aus Repo-Secrets `IMPRINT_*`. Fehlt eine Pflichtangabe, werden Seiten und Links (`LegalLinks`) nicht ausgeliefert. Echte Angaben nie ins Repo. **Neue Datenflüsse, Dienste oder Fristen immer auch in der Datenschutzerklärung nachtragen** und „Stand“ ändern.
* Nutzungsmessung nur mit Zustimmung (`features/profile/consent_prompt.dart`). Nie ohne Antwort senden.
* `app/web/dev/` – **Entwickler-Dashboard** (`/einkaufs-optimierer/dev/`, nur Admins): Kacheln, Tagesverlauf, Trichter, Sankey der Nutzerpfade, Ereignisse. Ohne Bibliotheken; `config.js` füllt die CI. Ereignisse sendet `app/lib/core/services/telemetry.dart` (`Telemetry.track/screen/first`).
* Startanimation (einmal am Tag): `app/web/intro3d.js` (Lader) und `app/web/intro3d_worker.js` (Szene, läuft im Web Worker auf OffscreenCanvas, sonst Rückfall auf den Hauptthread) sind gebaut, nicht von Hand ändern. Quelle `app/tool/intro3d/` (`intro3d.js`, `scene.js`, `worker.js`), bauen mit `cd app/tool/intro3d && npm ci && npm run build`. Testen mit `?intro=1`, Hauptthread erzwingen mit `?intro3d=main`. Startmessung mit `?messung=1` (Kasten mit Bildlücken, auch auf dem iPhone).
* Logo Korbster (zwinkernder Korb) und Schriftzug: einzige Vorlage ist `app/tool/branding/bauen.js`, `node app/tool/branding/bauen.js` baut daraus `app/assets/branding/korbster*`, Favicon, alle App-Icons und das Startbild in `app/web/index.html` (zwischen den Kommentaren `korbster:`). In der App nur über das Widget `KorbsterLogo`. Erzeugte Dateien nicht von Hand ändern. Das Wappen (`wappen.png`) ist das Firmenlogo (EVH) und steht nur ganz unten im Profil-Tab. Logos nie ohne ausdrücklichen Auftrag ändern.
* `web_dashboard/index.html` – altes statisches Dashboard mit Fantasiezahlen (V36); `generator_seed_250.js` – erzeugt `app/assets/products_seed_250.json`.
* `.github/workflows/deploy_gh_pages.yml` – Flutter-Web-Build & Deploy auf GitHub Pages (Push auf `main`/`master`).
* `app/assets/` ist die **einzige** Quelle für JSON-Daten (Seed, Stores, Offers); Flutter und die Backend-Tests lesen dieselben Dateien. Es gibt kein `test_data/` mehr.

---

## 🚀 Direktanweisungen für Agenten (Efficiency Rules)

1. **Kein globales Durchsuchen des Repos:** Wenn der User eine Feature-Anfrage stellt, konsultiere obige Tabelle und navigiere direkt zur zuständigen Datei.
2. **Targeted Edits:** Verwende immer `replace_file_content` oder `multi_replace_file_content` mit exakten Zeilenbereichen, niemals unbedacht ganze Dateien neu schreiben.
3. **Typensicherheit:** Bei Änderungen an Datenmodellen in `app/lib/core/models/` immer prüfen, ob `toJson()` / `fromJson()` und die Provider in `app/lib/core/services/` synchron bleiben.

---

## 💸 Modell-Strategie & Kosteneffizienz

Ziel: Kontingent schonen – einfache Aufgaben nicht mit teuren Reasoning-Modellen erledigen. Das Modell wählt der Nutzer im Tool (Claude Code: `/model`, Antigravity: Modell-Picker); Agenten empfehlen die passende Stufe, bevor sie größere Arbeit beginnen.

### 1. Aufgaben-Zuordnung

| Stufe | Aufgaben (Beispiele) |
| :--- | :--- |
| **Starkes Reasoning-Modell** | Architektur- und Schema-/RLS-Entscheidungen · komplexes Debugging ohne klare Ursache · Optimizer-Algorithmus (`optimizer_service.dart`) · Live-Scraper-Parser (Flyer-/API-Auswertung) · Refactoring von `stores_screen.dart` · Supabase-Anbindung |
| **Mittleres Modell** | Feature in 1–2 Dateien mit klarer Vorgabe · Bugfix mit bekannter Ursache · CI-/Workflow-Anpassungen |
| **Schnelles / kostenloses Modell** | Unit-Tests schreiben · Doku/README/`AGENTS.md` pflegen · `brain/`-Notizen pflegen · kleine UI-Anpassungen · Umbenennungen, Formatierung |

Token sparen: Dateitabelle statt Repo-Scan, nur benötigte Zeilenbereiche lesen, lange Logs mit `tail` kürzen, Dateien nicht erneut lesen. Bei Zweifel mit dem günstigeren Modell starten und nur bei Scheitern eskalieren.

### 2. Günstige / kostenlose Modelle anbinden

Keys gehören nie ins Repo (siehe Secrets-Regel); nur als Umgebungsvariablen in der Shell/IDE setzen. Details und Modellnamen ändern sich – im Zweifel die aktuelle Anbieter-Doku prüfen.

* **OpenRouter (Cloud, teils kostenlos):** Modelle mit Suffix `:free` sind kostenlos, aber rate-limitiert und können wegfallen. Für Claude Code:
  ```bash
  export ANTHROPIC_BASE_URL="https://openrouter.ai/api"
  export ANTHROPIC_AUTH_TOKEN="<OPENROUTER_API_KEY>"
  export ANTHROPIC_API_KEY=""   # bewusst leer
  ```
  Modell dann per `/model` bzw. `ANTHROPIC_MODEL=<anbieter/modell:free>` wählen. Nicht jedes Modell beherrscht Tool-Aufrufe zuverlässig – für Agenten-Arbeit vorab an einer kleinen Aufgabe testen.
* **Ollama (lokal, kostenlos):** Ollama starten, ein Modell mit Tool-Support ziehen (`ollama pull <modell>`) und Claude Code darauf zeigen lassen:
  ```bash
  export ANTHROPIC_BASE_URL="http://localhost:11434"
  export ANTHROPIC_AUTH_TOKEN="ollama"
  export ANTHROPIC_API_KEY=""
  ```
  Lokale Modelle brauchen genug RAM/VRAM und sind bei großen Refactorings schwächer – eher für Tests, Doku und Kleinkram.
* **Antigravity:** Dort gilt der eingebaute Modell-Picker. Für einfache Aufgaben das schnellste/kleinste angebotene Modell wählen, für die „starken" Aufgaben oben das größte. Ob und wie sich dort eigene OpenRouter-/Ollama-Endpunkte hinterlegen lassen, hängt von der installierten Version ab (in den Antigravity-Einstellungen prüfen) – nicht annehmen.

### 3. Sub-Agents (Claude Code)

Reine Recherche-, Such- und Test-Läufe an Sub-Agents mit schnellem/günstigem Modell (z. B. Haiku, `model: haiku`) delegieren; Architektur, Entscheidungen und finale Edits bleiben beim Haupt-Agent. Sub-Agents nur starten, wenn die Aufgabe klar abgegrenzt ist – jeder Start kostet Kontext.

---

## 📓 Obsidian & Agent Skills

* **Vault:** Inhalte liegen in `brain/` (siehe „Zweites Gehirn“). Der Nutzer öffnet das Repo oder `brain/` als Vault; `.obsidian/` (lokaler Zustand) ist gitignored.
* **Skills:** Die Skills aus [obsidianmd/obsidian-skills](https://github.com/obsidianmd/obsidian-skills) (`obsidian-markdown`, `obsidian-bases`, `json-canvas`, `obsidian-cli`, `obsidian-headless`, `defuddle`, `knap`) sind so eingebunden:
  * **Antigravity / andere Agenten:** vendored unter `.agents/skills/` (fester Commit, siehe `.agents/skills/README.md`). Nicht von Hand ändern.
  * **Claude Code:** als Plugin über `.claude/settings.json` (`obsidian@obsidian-skills`). Beim ersten Öffnen bestätigen oder manuell `/plugin marketplace add obsidianmd/obsidian-skills` und `/plugin install obsidian@obsidian-skills`.
* **Wann nutzen:** Obsidian-Syntax (Wikilinks `[[…]]`, Callouts, Embeds, `.base`, `.canvas`) nur in `brain/`. `AGENTS.md`, `README.md` und `.agents/rules/` bleiben Standard-Markdown, damit sie auf GitHub und in allen Tools lesbar sind.
* **CLI:** `obsidian …` braucht die laufende Desktop-App auf dem Rechner des Nutzers. In Cloud-Sessions gibt es sie nicht, dort Notizen direkt als Dateien bearbeiten.
* **Kosten:** Notizen, Bases und Canvas pflegen ist eine Aufgabe für ein schnelles bzw. kostenloses Modell (siehe Modell-Strategie).

---

## 🔧 Build-, Test- & Run-Befehle

| Zweck | Befehl |
| :--- | :--- |
| Backend-Tests (Node, keine Dependencies/`package.json`) | `for t in backend_tests/*.js; do node "$t" || exit 1; done` |
| RLS-Tests (Supabase) | `cd supabase/tests && npm ci && npm test` |
| Einzelnen Test | `node backend_tests/test_optimization_engine.js` |
| Scraper-Pipeline (RLP) | `node scrapers/run_rlp_scraping.js` |
| Scraper-Runner mit eigenem Ausgabeordner | `runScrapingPipeline({ outputDirs: [dir] })` (Tests nutzen `os.tmpdir()`) |
| Seed neu erzeugen | `node generator_seed_250.js` (schreibt nach `app/assets/`) |
| Flutter-Deps | `cd app && flutter pub get` |
| Flutter-Analyse / Tests | `cd app && flutter analyze && flutter test` |
| Lokal starten (Web) | `cd app && flutter run -d chrome --dart-define=CARTO_API_KEY=<key>` |
| Web-Release (wie CI) | `cd app && flutter build web --release --wasm --no-web-resources-cdn --base-href "/<repo>/"` |

Vor jedem Abschluss: Backend-Tests ausführen; bei Dart-Änderungen zusätzlich `flutter analyze` + `flutter test` (sofern Flutter installiert ist, sonst im Bericht vermerken).

## 🔑 Konfiguration (Build-Variablen)

| Variable | Pflicht | Verwendung |
| :--- | :--- | :--- |
| `RECEIPT_INBOX_ADDRESS` | optional | Projekt-Postfach für weitergeleitete eBons (Repo-Variable, CI). Leer = Bon-Postfach ausgeblendet. Adresse nicht in Code oder Notizen |
| `IMPRINT_NAME`, `IMPRINT_STREET`, `IMPRINT_CITY`, `IMPRINT_EMAIL` | für die Rechtsseiten | Repo-Secrets für Impressum und Datenschutz (Secrets, weil Variablen in den öffentlichen Protokollen stehen), `IMPRINT_PHONE` optional |
| `CARTO_API_KEY` | optional | Carto-Basemap-Key, **nur** per `--dart-define=CARTO_API_KEY=<key>` (lokal) bzw. GitHub-Repository-Secret `CARTO_API_KEY` (CI). Ohne Key nutzt die Karte OpenStreetMap-Kacheln. Niemals im Quellcode, in `.env`-Dateien im Repo oder in Commits ablegen. Hinweis: Bei Flutter Web ist der Key im ausgelieferten Bundle sichtbar – bei Carto auf die Domain beschränken. |

## 📐 Konventionen

* **Sprache:** UI-Texte und Doku auf Deutsch; Code, Bezeichner und Commit-Typen auf Englisch (Conventional Commits: `feat(scope):`, `fix(scope):`).
* **Geld:** Preise intern als Integer-Cent (`price_cents`), Umrechnung nur in der Anzeige.
* **Ketten-IDs:** klein geschrieben (`lidl`, `aldi_sued`, `rewe`, `netto`, `dm`, `rossmann`; ohne Preise: `edeka`, `kaufland`, `penny`, `norma`, `globus`, `mueller`, `bio`, `asia`, `international`, `other`). Nur `SupermarketChain.pricedChains` gehen in Optimierer und Import.
* **Scraper:** je Kette ein Connector, erbt von `BaseScraper`; Live-Abruf via `safeFetch` mit Fallback auf kuratierte Daten; Einheiten nur über `normalizer.js`.
* **Migrationen:** nur neue, fortlaufend nummerierte Dateien (`2026…_NNNNNN_name.sql`) anlegen; bestehende nie ändern (Ausnahme: solange nichts live eingespielt ist). Nur additiv, sonst `min_app_version()` erhöhen. Neue Tabellen immer mit RLS **und** Negativtest in `supabase/tests/rls.test.mjs`.
* **Flutter:** State via Riverpod, Material 3; ohne Supabase-Credentials läuft die App im Demo-Modus (`SupabaseService.isDemoMode`) – neue Features müssen offline/demo funktionieren.
* **Testläufe & Fixtures:** Tests dürfen eingecheckte Dateien in `app/assets/` nicht überschreiben. Generieren Tests Daten, in einen temporären Ordner schreiben oder nach dem Lauf per `git checkout -- <datei>` zurücksetzen. Vor dem Commit `git status` prüfen.
* **Secrets:** niemals im Quellcode oder Git. Nur per `--dart-define` bzw. `.env` (gitignored).

## 📊 Projektstatus

Der Projektstatus wird **nur** im zweiten Gehirn gepflegt, nicht mehr hier: `brain/Home.md` (Überblick) und `brain/Baustellen/` (je Baustelle eine Notiz mit `status`).
