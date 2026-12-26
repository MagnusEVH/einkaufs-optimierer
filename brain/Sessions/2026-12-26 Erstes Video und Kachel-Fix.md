---
type: session
datum: 2026-12-26
tags: [session, content, ui]
---
# Erstes Video und Kachel-Fix

## Erledigt
- Beim Aufnehmen der App für Kurzvideos gefunden: Auf 360 px Breite lief der Artikelname aus der Kachel, wenn zwei Artikel in einer Reihe stehen. Niedrige Reihen nehmen jetzt immer das breite Layout ([item_tile.dart](../../app/lib/core/widgets/item_tile.dart), Test `item_tile_test.dart`).
- Angebote-Tab: „Alles bleibt auf dem Gerät“ stimmte mit Konto nicht (Bon-Positionen liegen dann auf dem Server). Jetzt: „Das Foto bleibt auf dem Gerät.“
- [[Home]]: Migrationen vom 25.12. sind eingespielt.

## Offen
- Impressum fehlt auf der Rechtliches-Seite, vor öffentlicher Werbung klären
- Startbildschirm zeigt das Wappen mit Familienname, Entscheidung Magnus
- Praxistest Gruppen mit zwei Konten

## PR/Branch
Branch `claude/bon-text-und-kacheln`
