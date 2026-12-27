---
type: session
datum: 2026-12-27
agent: Claude Code
prs: []
tags: [session, einkaufsliste, suche]
---
# 2026-12-27 – Suche mit Buchstabendrehern

## Erledigt
- „bannaen“ und „tomtaen“ finden Bananen und Tomaten. Die Suche las das „ae“ als „ä“. Jetzt gilt beim Tippfehlervergleich zusätzlich die Eingabe, wie sie dasteht (`catalog_service.dart`).
- „buttre“ zeigt Butter zuerst: Bei gleich vielen Fehlern zählt das ganze Wort mehr als der Wortanfang (Butterkeks).
- Vorschläge unter dem Eingabefeld: Ein Dreher wie „milhc“ stellt nicht mehr Alltagsartikel wie „Babybrei“ über „Milch“ (`suggestItems`).
- „gukren“ findet Gurke: Mehrzahl auf -n zählt bei reinen Drehern mit.
- Tests mit 30 Drehern in `catalog_search_test.dart`.

## Offen
- Alltagsartikel ohne Preis (`Grundartikel.search`) kennen Dreher nicht: „brinen“ findet keine Birnen.

## Gelernt
- Vorschläge kommen aus zwei Suchen (Katalog und `Grundartikel`), erst `suggestItems` legt die Reihenfolge fest. Immer dort mitprüfen.

Branch: `claude/nacht-suche-buchstabendreher`
