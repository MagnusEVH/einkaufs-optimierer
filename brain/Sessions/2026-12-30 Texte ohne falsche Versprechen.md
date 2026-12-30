---
type: session
datum: 2026-12-30
agent: Claude Code
prs: []
tags: [session]
---
# 2026-12-30 – Texte ohne falsche Versprechen

## Erledigt
- Neun Texte berichtigt, jeder vorher am Code geprüft: Bon-Vorschau, allein aus der Gruppe austreten, leere Wochenangebote, Standort, Nutzungsmessung, „Meine Orte“, Preise teilen, Einkauf abschließen, Startbild.
- Keine Funktion geändert. Test: `app/test/honest_texts_test.dart` (320 Punkt Breite, Schrift 100 % und 135 %).

## Offen
- Schon vorher zu breit bei 320 Punkt: Überschrift „Aktive Coupons“ mit Knopf (Angebote), bei 135 % Schrift auch „Benachrichtigungen (Intelligent)“ und zwei Zeilen mit Ladenauswahl (Profil).

## Gelernt
- Ohne Konto gespeicherte Ausgaben gehen beim Anmelden auf den Server. „Bleibt auf diesem Gerät“ gilt nur bis dahin.
- Die Testschrift von Flutter ist viel breiter als Roboto. Für Breitenprüfungen die Schriften aus `app/assets/fonts/` laden.
