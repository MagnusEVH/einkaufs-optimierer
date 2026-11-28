---
type: baustelle
status: in Arbeit
prioritaet: mittel
modell: mittel
aktualisiert: 2026-11-28
tags: [baustelle]
---
# Angebotsmelder

Produkt merken → sehen, wenn eine Kette in der Nähe es im Angebot hat. Quelle: [[Angebotsmelder nutzt marktguru inoffiziell]].

## Stand
- Schritt 1 Probe (28.11.): Schnittstelle liefert Kette, Marke, Produkt, Preis, Gültigkeit, auch kommende Wochen. Sorte steht meist nicht dabei („versch. Sorten“), Suche unscharf (Mon Chéri bei „monster“)
- Schritt 2 (28.11.): Tabellen + RLS (Migration 8), Edge Function `angebotsmelder` (search/daily), GitHub Action täglich, Bereich oben im Angebote-Tab, Glocke im Listeneintrag. Merken nach Marke + Produkt aus echten Treffern, oder ganze Marke (`*`)

## Nächste Schritte
- [x] Migration 8 eingespielt, Funktion bereitgestellt, Verify JWT aus (Magnus), PR #47 gemergt, Action am 28.11. erfolgreich (0 gemerkte Produkte)
- [ ] Schritt 3: Push-Nachricht aufs iPhone (Web-Push, VAPID, `sw.js`)
- [ ] Lidl prüfen (tauchte in der Probe nicht auf)
- [ ] Offiziellen Zugang bei marktguru anfragen
