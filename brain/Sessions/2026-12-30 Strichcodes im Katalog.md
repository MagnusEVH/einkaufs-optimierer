---
type: session
datum: 2026-12-30
agent: Claude Code
prs: [121]
tags: [session]
---
# 2026-12-30 – Strichcodes im Katalog

## Erledigt
- Geprüfte Liste Strichcode → Katalogprodukt (`app/lib/core/services/ean_match.dart`, 23 Einträge). Geht vor der Namensregel, aber nur bei passender Größe
- An der Tagesdatei vom 30.12. gemessen (2.804 Strichcodes): 92 statt 81 von 270 Katalogartikeln zugeordnet, bestehende Zuordnungen unverändert
- Neu z. B. Nutella, Barilla Penne, Parmigiano, Doppelkeks, Eisbergsalat

## Offen
- 178 Artikel ohne Treffer. Mehr bringt vor allem mehr Preismeldungen, nicht mehr Regeln: für die meisten gibt es in den Daten keine passende Ware
- Vier Eisbergsalat-Codes haben derzeit nur Aktionspreise, sie wirken erst mit einem Normalpreis

## Gelernt
- Manche Aktionspreise sind bei Open Prices nicht als Aktion markiert (Grand Dessert 0,44 €). Vor dem Aufnehmen die Preise ansehen
- Eier und Klopapier ohne Stückzahl nicht aufnehmen, die Preise verraten verschiedene Packungen
