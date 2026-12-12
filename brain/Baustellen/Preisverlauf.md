---
type: baustelle
status: erledigt
prioritaet: mittel
modell: stark
aktualisiert: 2026-12-12
tags: [baustelle]
---
# Preisverlauf

Der Angebotsmelder soll nicht nur „jetzt im Angebot“ zeigen, sondern auch, ob das wirklich günstig ist: „So günstig war Monster seit 8 Wochen nicht“. Vorschlag aus dem Testlauf [[2026-12-12 Angebotsquellen Testlauf]].

## Ausgangslage
- `offer_hits` hält je Angebot und PLZ eine Zeile: die tägliche Funktion überschreibt per `upsert`, eine Woche nach Ablauf wird gelöscht ([index.ts](../../supabase/functions/angebotsmelder/index.ts)). Ein Verlauf entsteht so nie.
- Lesen darf ein Konto nur Treffer zu seinen gemerkten Produkten (RLS).
- Die alte Datei `live_scraped_offers_rlp.json` (15.11.) ist abgelaufen; die Wochenangebote filtern sie schon über `isValidAt` heraus. Nur der Ladecode in [wallet_service.dart](../../app/lib/core/services/wallet_service.dart) ist noch übrig.

## Umsetzungsplan (Loop, 12.12., wartet auf Freigabe)
**Ziel:** Jedes gefundene Angebot bleibt als Verlaufszeile erhalten. Der Angebotsmelder zeigt je gemerktem Produkt den Tiefstpreis der letzten Wochen und markiert „so günstig wie lange nicht“.

**Betroffene Dateien**
- neu `supabase/migrations/20261212000001_preisverlauf.sql`: Tabelle `offer_price_history` (offer_id, zip, brand, product, chain, price_cents, old_price_cents, reference_price_cents, unit, valid_from, valid_to, first_seen). Schlüssel (offer_id, zip), nur anhängen. RLS wie `offer_hits` (nur Gemerktes lesen, schreiben nur die Funktion). Aufbewahrung 2 Jahre
- `supabase/tests/rls.test.mjs`: Negativtest (fremde Marke nicht lesbar, kein Schreiben mit Konto)
- [index.ts](../../supabase/functions/angebotsmelder/index.ts): `store()` schreibt zusätzlich in den Verlauf (`ignoreDuplicates: true`), Aufräumen nach 2 Jahren
- [offer_watch_service.dart](../../app/lib/core/services/offer_watch_service.dart): Verlauf je Merkeintrag laden (Tiefstpreis, Anzahl Wochen, letzte Angebote)
- [offer_alert_section.dart](../../app/lib/features/offer_alert/offer_alert_section.dart): Zeile „Tiefstpreis seit …: x € bei Kette“, Abzeichen „so günstig wie lange nicht“
- [wallet_service.dart](../../app/lib/core/services/wallet_service.dart): toten Ladecode der alten RLP-Datei entfernen
- Tests: Dart (Auswertung Tiefstpreis, Demo-Modus ohne Supabase), RLS (PGlite)

**Schritte**
1. Migration + RLS-Tests (lokal mit PGlite, nicht live)
2. Funktion schreibt mit, Test ohne Deno wie beim Wegplaner
3. App: Auswertung + Anzeige im Angebotsmelder, Demo-Modus ohne Verlauf
4. Aufräumen RLP-Ladecode

**Was Magnus tun muss:** Migration einspielen und Funktion neu bereitstellen (Supabase), danach sammelt sich der Verlauf ab dem ersten Tag. Rückwirkend gibt es nichts.

**Offene Fragen / Risiken**
- Aufbewahrung 2 Jahre ok?
- Verlauf gibt es nur für gemerkte Marken (eine Abfrage je Marke und PLZ, wie heute). Mehr Abdeckung hieße mehr Anfragen an marktguru, inoffiziell (Entscheidung [[Angebotsmelder nutzt marktguru inoffiziell]]). Dasselbe gilt für Schritt 5 von [[Produktauswahl mit Anpassen]]
- Das 30-Tage-Tief aus dem Übernehmen-Knopf (PR #68) ergänzt den Verlauf für REWE

## Nächste Schritte
- [ ] Freigabe des Plans durch Magnus
- [ ] Schritt 1–4 als ein PR (Loop), Migration erst nach Freigabe live

## Stand 12.12. (umgesetzt, Freigabe Magnus: 2 Jahre Aufbewahrung)
- Migration `20261212000001_preisverlauf.sql`: Tabelle `offer_price_history`, nur anhängen, RLS wie `offer_hits` (RLS-Test grün)
- Funktion `angebotsmelder`: `store()` schreibt jeden Treffer zusätzlich in den Verlauf (`ignoreDuplicates`), täglicher Lauf löscht Einträge älter als 730 Tage (Test `backend_tests/test_angebotsmelder_function.js`)
- App: `PriceTrend` in `offer_watch_service.dart`, Anzeige im Angebotsmelder: „Tiefstpreis bisher: X € bei Kette (Datum)“ oder „So günstig wie seit N Wochen nicht“ (erst ab 4 Wochen Verlauf). Fehlt die Tabelle auf dem Server, bleibt alles wie vorher
- Alter Ladecode für `live_scraped_offers_rlp.json` bleibt: Angebote-Tab und Tests nutzen ihn noch
- Live seit 12.12.: Migration eingespielt, Funktion neu bereitgestellt. Verlauf füllt sich ab dem nächsten täglichen Lauf
