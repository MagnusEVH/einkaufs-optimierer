---
type: session
datum: 2026-12-28
agent: Claude Code
prs: []
tags: [session]
---
# 2026-12-28 – Angebot mit anderer Menge

## Erledigt
- „je 100 g“ oder „12 x 1 l“ gilt beim Übernehmen nicht mehr als Packungspreis: nicht vorausgewählt, Hinweis in der Vorschau, kein Preis im Optimierer.
- Neu: `offer_quantity.dart` liest die Menge aus der Händlerangabe (Mehrfachpackung, Bereich, Grundpreis wird ignoriert). Bons unverändert.
- Von Hand angehakt erscheint so ein Angebot in „Anpassen“ mit seiner echten Menge.

## Offen
- Steht nur ein Grundpreis da („1 kg = 9,90 €“), wird die Menge nicht zurückgerechnet.
- Stückzahlen (6er statt 10er Eier) werden nicht verglichen.
- Bereits gespeicherte Angebote ändern sich erst beim nächsten Übernehmen.

## Gelernt
- Bei Stückware ist eine Literangabe oft keine Packungsgröße („Müllbeutel 35L“).
- Gemerkte Zuordnungen entstehen auch aus der Vorauswahl. Sie dürfen eine Prüfung nicht aushebeln.
