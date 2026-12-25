---
type: baustelle
status: in Arbeit
prioritaet: mittel
modell: stark
aktualisiert: 2026-12-25
tags: [baustelle]
---
# Läden RLP und Arbeitsroute

Ziel: alle Läden in Rheinland-Pfalz, Liste vom Zettel übernehmen, Einkauf auf dem Weg zur/von der Arbeit planen, zeigen wo es ein bestimmtes Produkt gibt.

## Schritte
1. [x] Alle Läden in RLP aus OSM – [[2026-11-29 Läden RLP]]
2. [x] Liste einfügen ([[2026-11-29 Liste einfügen]]) – (mehrere Zeilen; Zettel per iPhone Live Text kopieren). Keine kostenpflichtige Texterkennung
3. [x] Arbeitsroute ([[2026-11-29 Arbeitsroute]]) – Zuhause/Arbeit, Hin- oder Rückweg, 1–3 Stopps, Umweg-Kosten, Öffnungszeiten. Straßenweg über OpenRouteService (kostenloser Plan), Aufruf über eine Supabase-Funktion, damit der Schlüssel nicht im Web-Bundle landet
   - [x] Zusatz Stufe B: Foto-Knopf „Zettel fotografieren“ in „Liste einfügen“, Texterkennung im Browser, für gedruckte Zettel – [[2026-12-02 Zettel-Foto]]
   - [x] Zusatz: Landkreis Vorpommern-Greifswald und Zusammenfassen beim Zoomen – [[2026-11-29 Vorpommern-Greifswald und Zusammenfassen]]
5. [x] Ganz Deutschland, Laden je Ausschnitt, kein Zusammenfassen, gestaffelte Marker je Kette – [[2026-12-25 Karte deutschlandweit]]
4. [x] Wo gibt es X ([[2026-11-29 Wo gibt es X]]): „vermutlich“ (Ladentyp, z. B. Asia) und „gemeldet“ („Gibt's hier“, für alle sichtbar, mit Datum)

## Nächste Schritte
- Karte deutschlandweit: Test in Safari auf dem iPhone (Großstadt, Kleinstadt, Deutschlandansicht)
- Praxistest Zettel-Foto auf dem iPhone (gedruckt → Foto, Handschrift → Live Text)
- Praxistest „Gibt's hier“ bestanden (29.11., Magnus, iPhone)
- „Verify JWT“ für `wegplaner` aus, Praxistest mit Konto
- Später: Bon-Scan → Meldungen (braucht Filiale statt nur Kette)
- [x] Tageslimit je Konto für `wegplaner` (V55): 40 Matrix, 30 Adresssuchen, gesamt 450/900 – 2026-12-18, Migration einspielen, dann Funktion neu bereitstellen [[2026-12-18 Karten-Tageslimit und Schlüsselprüfung]]
