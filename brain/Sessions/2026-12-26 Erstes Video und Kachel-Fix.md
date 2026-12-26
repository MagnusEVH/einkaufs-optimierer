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
- Startbildschirm: erledigt, siehe Nachtrag
- Praxistest Gruppen mit zwei Konten

## PR/Branch
Branch `claude/bon-text-und-kacheln`

## Nachtrag: Schild statt Wappen
- Startbildschirm, Ladebildschirm, Profil, Bestätigungsseite und Dashboard zeigen den Schild mit den Eicheln (Entscheidung Magnus). Das Wappen mit Familienname ist nicht mehr in der App, steht aber noch im Git-Verlauf des öffentlichen Repos.
- Branch `claude/schild-startbild`

## Nachtrag: Wappen zurück im Profil
- Magnus: Das Wappen ist das Firmenlogo (EVH) und gehört wieder ganz unten in den Profil-Tab. Die App bekommt einen eigenen Namen und ein eigenes Logo, bis dahin bleibt sonst der Schild.
- Logos nie ohne ausdrücklichen Auftrag ändern.
- Branch `claude/wappen-im-profil`
