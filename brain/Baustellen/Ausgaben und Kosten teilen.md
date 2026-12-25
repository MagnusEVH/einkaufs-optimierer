---
type: baustelle
status: in Arbeit
prioritaet: mittel
modell: stark
aktualisiert: 2026-12-25
tags: [baustelle]
---
# Ausgaben und Kosten teilen

Ziel: Kassenbons als Ausgaben speichern und je Monat ansehen; in Gruppen Kosten aufteilen (50/50 oder Gewichte, einzelne Positionen nur für eine Person), Salden und Ausgleich.

## Schritte
1. [x] A Ausgabenbuch – [[2026-12-02 Ausgabenbuch]] (PR #61, live seit 02.12., Migration eingespielt); eigener Tab Ausgaben – [[2026-12-06 Tabs umgebaut]] (PR #63)
2. [~] B Teilen: Positionen zuordnen (eine/mehrere/alle), Schlüssel je Beleg, Saldo, Ausgleich, „wer zahlt wem“ fertig – [[2026-12-25 Bons in Gruppen aufteilen]], [[Aufteilen auf den Cent nach festen Regeln]]. Gruppenübersicht mit Ring und Gruppenrechte fertig. Offen: Schlüssel je Gruppe, Export vor Austritt, Realtime
   - Universelle Bons (Tanken mit Liter und €/l, unbekannte Läden) fertig
3. [ ] C Komfort: Ausgabe ohne Bon, Einkauf ↔ Bon, „nur für mich“ in der Liste, Rückgaben, Budget

## Entscheidungen (Magnus 02.12.)
- Schlüssel gleich, einstellbar als Gewichte · alle Mitglieder dürfen ändern (seit 25.12. schaltbar: nur Admins, [[Gruppenrechte bei Ausgaben]]) · Restcent nach fester Regel
- Ehemalige bleiben mit Namen („Lisa (ehemaliges Mitglied)“) · persönliches Buch getrennt
- Nur der Endpreis zählt (eingelöstes Guthaben senkt ihn für alle) · kein Bon-Foto, kein Rohtext
- Jedes Mitglied darf Gruppenbelege löschen (endgültig)

## Nächste Schritte
- Praxistest auf dem iPhone mit Konto: echten Bon scannen → Profil → Ausgaben, Beleg ohne „nur auf diesem Gerät“
- Schritt B: Schlüssel je Gruppe (Owner), Positionen zuordnen, Anteile berechnen (Largest Remainder, Gleichstand aus Einkaufs-ID), Saldo, Ausgleich (Tabelle `settlements`), „wer zahlt wem“, Export vor Austritt, Realtime-Abo
- Entschieden (Magnus 02.12.): jedes Mitglied darf Gruppenbelege löschen, endgültig
