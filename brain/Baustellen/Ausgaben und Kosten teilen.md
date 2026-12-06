---
type: baustelle
status: in Arbeit
prioritaet: mittel
modell: stark
aktualisiert: 2026-12-06
tags: [baustelle]
---
# Ausgaben und Kosten teilen

Ziel: Kassenbons als Ausgaben speichern und je Monat ansehen; in Gruppen Kosten aufteilen (50/50 oder Gewichte, einzelne Positionen nur für eine Person), Salden und Ausgleich.

## Schritte
1. [x] A Ausgabenbuch – [[2026-12-02 Ausgabenbuch]] (PR #61); eigener Tab Ausgaben – [[2026-12-06 Tabs umgebaut]]
2. [ ] B Teilen: Schlüssel je Gruppe, Positionen zuordnen, Saldo, Ausgleich, „wer zahlt wem“, Export vor Austritt, Realtime
3. [ ] C Komfort: Ausgabe ohne Bon, Einkauf ↔ Bon, „nur für mich“ in der Liste, Rückgaben, Budget

## Entscheidungen (Magnus 02.12.)
- Schlüssel gleich, einstellbar als Gewichte · alle Mitglieder dürfen ändern · Restcent nach fester Regel
- Ehemalige bleiben mit Namen („Lisa (ehemaliges Mitglied)“) · persönliches Buch getrennt
- Nur der Endpreis zählt (eingelöstes Guthaben senkt ihn für alle) · kein Bon-Foto, kein Rohtext

## Nächste Schritte
- Migration `20261202000001_ausgaben.sql` einspielen, dann Schritt B
- Vor B klären (Prüfer-Hinweis 02.12.): Gruppenbelege löschen heute endgültig und jedes Mitglied darf es – das verschiebt alte Salden. Vorschlag: in Gruppen nur Ersteller oder Owner löschen lassen, oder weich löschen mit Verlauf
