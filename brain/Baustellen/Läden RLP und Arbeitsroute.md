---
type: baustelle
status: in Arbeit
prioritaet: mittel
modell: stark
aktualisiert: 2026-11-29
tags: [baustelle]
---
# Läden RLP und Arbeitsroute

Ziel: alle Läden in Rheinland-Pfalz, Liste vom Zettel übernehmen, Einkauf auf dem Weg zur/von der Arbeit planen, zeigen wo es ein bestimmtes Produkt gibt.

## Schritte
1. [x] Alle Läden in RLP aus OSM – [[2026-11-29 Läden RLP]]
2. [x] Liste einfügen ([[2026-11-29 Liste einfügen]]) – (mehrere Zeilen; Zettel per iPhone Live Text kopieren). Keine kostenpflichtige Texterkennung
3. [x] Arbeitsroute ([[2026-11-29 Arbeitsroute]]) – Zuhause/Arbeit, Hin- oder Rückweg, 1–3 Stopps, Umweg-Kosten, Öffnungszeiten. Straßenweg über OpenRouteService (kostenloser Plan), Aufruf über eine Supabase-Funktion, damit der Schlüssel nicht im Web-Bundle landet
   - [x] Zusatz: Landkreis Vorpommern-Greifswald und Zusammenfassen beim Zoomen – [[2026-11-29 Vorpommern-Greifswald und Zusammenfassen]]
4. [x] Wo gibt es X ([[2026-11-29 Wo gibt es X]]): „vermutlich“ (Ladentyp, z. B. Asia) und „gemeldet“ („Gibt's hier“, für alle sichtbar, mit Datum)

## Nächste Schritte
- „Verify JWT“ für `wegplaner` aus, Praxistest mit Konto
- Praxistest „Gibt's hier“ mit Konto (Migration `20261129000001_wo_gibt_es.sql` live seit 29.11.)
- Später: Bon-Scan → Meldungen (braucht Filiale statt nur Kette)
