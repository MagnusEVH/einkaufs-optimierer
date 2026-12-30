---
type: entscheidung
status: gilt
datum: 2026-12-25
tags: [entscheidung, ausgaben]
---
# Aufteilen auf den Cent nach festen Regeln

## Kontext
Bons sollen in Gruppen geteilt werden: Positionen für eine Person, für einen Teil der Gruppe (z. B. 2 von 3) oder für alle. Alle Geräte müssen auf den Cent dasselbe Ergebnis rechnen. Gruppen und Teilen gibt es nur mit Konto (Magnus 25.12.).

## Entscheidung
- Position: `for` fehlt = alle nach Schlüssel (Standard gleich), String = eine Person, Liste = diese Personen zu gleichen Teilen.
- Pfand und Rabatt ohne eigene Zuordnung folgen dem Artikel darüber. Leergut (seit 30.12.2026), Differenz und Unlesbares tragen alle.
- Gerechnet wird exakt über alle Zeilen, gerundet wird einmal am Ende (größter Rest). Gleichstand entscheidet ein Hash aus Einkaufs-ID und Teilnehmer-ID, die Reihenfolge der Liste spielt keine Rolle.
- Der Server prüft nur Summen und Zugehörigkeit, die App rechnet und speichert die Anteile (`shares`).
- Salden werden nicht gespeichert, sondern aus Belegen und Ausgleichen (`settlements`) gerechnet. „Wer zahlt wem“: größter Schuldner zahlt größtem Gläubiger.
- Ehemalige bleiben in Zuordnungen und Ausgleichen gültig, werden aber nicht neu zugeordnet. Beim Schlüssel zählen sie nur auf alten Belegen mit, bei denen sie schon dabei waren. Neue Mitglieder starten auf alten Belegen mit 0 (seit 30.12.2026).

## Folgen
- Code: [split_calculator.dart](../../app/lib/core/services/split_calculator.dart), Migration [20261225000001_aufteilen.sql](../../supabase/migrations/20261225000001_aufteilen.sql).
- Ein Beleg bleibt in seinem Buch: persönlich → Gruppe geht nur beim Übernehmen des Bons, nicht nachträglich (Server: „Buch bleibt“).
