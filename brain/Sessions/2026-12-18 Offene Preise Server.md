---
type: session
datum: 2026-12-18
agent: Claude Code (Loop)
prs: []
tags: [session, daten]
---
# 2026-12-18 – Offene Preise (Server-Teil)

## Erledigt
- Migration `open_prices` + `open_price_runs`, Funktion `offene-preise` (`sync`), Anstoß im täglichen Workflow
- Probe gegen die echte API: 538 Preise in 30 Tagen (DE), 464 übernommen (REWE 153, Netto 214, EDEKA 32, Lidl 19 …)
- Tests: 7 Funktionstests, 1 RLS-Test (54 grün)

## Offen
- App: Zuordnung EAN/Name → Katalog (nur sichere Treffer, Rest zur Bestätigung), Anzeige mit Namensnennung ODbL
- Katalog hat keine echten EANs (Platzhalter) → Zuordnung über Namen wie beim Übernehmen-Knopf

## Gelernt
- Open Prices: Filter `location__osm_address_country_code=DE` + `date__gte`, Felder `product` (Name, Marke, Menge) und `location` (`osm_brand`, PLZ) sind eingebettet
- „Netto“ in OSM unterscheidet Marken-Discount und Nord nicht sicher; beides wird `netto`
