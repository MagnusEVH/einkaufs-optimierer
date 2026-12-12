---
type: session
datum: 2026-12-12
tags: [session]
---
# Tiefstpreis 30 Tage

Verbesserungs-Loop, Durchlauf 2. Aufgabe aus dem Testlauf [[2026-12-12 Angebotsquellen Testlauf]].

## Erledigt
- Übernehmen-Knopf liest die Pflichtangabe „Niedrigster Preis der letzten 30 Tage“ als eigenes Feld `lowest_30_cents` (REWE-Regel und allgemeine Erkennung), statt sie zu verwerfen
- Import-Vorschau warnt: „kein echter Tiefpreis: in den letzten 30 Tagen schon …“, wenn der Angebotspreis nicht darunter liegt
- `WeeklyOffer.lowest30Cents` wird gespeichert; Wochenangebote zeigen bei Scheinangeboten „30 Tage: x €“
- Tests: REWE-Kacheln (3,29 € / 1,79 €), Dart-Test für Feld, Warnung, Speichern

## Offen
- Scheinangebote im Optimierer abwerten oder ausblenden (Idee wie Sparpionier)

## Gelernt
- Die Pflichtangabe nach Preisangabenverordnung ist der beste kostenlose Hinweis auf Schein-Rabatte

## PR/Branch
- Branch `claude/loop-tiefstpreis-30-tage`
