---
type: session
datum: 2026-12-12
tags: [session]
---
# Angebotsquellen Testlauf

## Erledigt
- reverse-api-engineer (Browser + KI erzeugen API-Client aus Netzwerkverkehr) geprüft: hilft nur beim Finden von Endpunkten, nicht gegen Bot-Schutz, ablaufende Schlüssel oder AGB. Erzeugte Clients bauen mitgeschnittene Tokens fest ein (Issue #191)
- Testlauf je Kette (Browser wie ein Besucher + je eine einfache Server-Anfrage):
  - REWE: Angebote als fertiges HTML, keine Datenschnittstelle; Server-Abruf 403. Kachel enthält „Niedrigster Preis der letzten 30 Tage“ – wird im Übernehmen-Knopf bisher verworfen
  - Lidl: `/p/api/gridboxes` liefert sauberes JSON (Preis, Streichpreis, Grundpreis, Rabatt, Gültigkeit), aber nur Onlineshop (Non-Food). Lebensmittel nur im Prospekt (Bilder)
  - ALDI SÜD, Netto: 403. Rossmann: Schutzseite. dm: Such-API per robots.txt gesperrt
- Wunsch „Produktauswahl mit Anpassen“ als Baustelle festgehalten: [[Produktauswahl mit Anpassen]]

- Produktauswahl mit „Anpassen“ umgesetzt (Plan freigegeben): Antippen legt „Skyr“ an, „Anpassen“ führt über Marke → Sorte → Größe, nur passende Werte, „Egal“ auf jeder Stufe, Pfad zum Zurückspringen. Gespeichert im Namen („Schokolade · Milka Alpenmilch“) + Produkt, keine Migration

## Offen
- Preisverlauf aus marktguru speichern (`offer_price_history`), Angebote-Tab auf echte `offer_hits`
- 30-Tage-Tiefstpreis im Übernehmen-Knopf als Feld

- Schritt 5 der Produktauswahl (Werte aus Angebotsdaten)

## Gelernt
- Teilwahl („Skyr · Eigenmarke“) muss der Katalog selbst auflösen (`matchRawText`), sonst behandelt der Optimierer sie als Freitext
- Die Ketten-Seiten selbst sind keine tragfähige automatische Quelle; Entscheidung [[Echte Preise per Uebernehmen-Knopf statt Scraper]] bleibt richtig

## PR/Branch
- PR #67, Branch `claude/produktauswahl-anpassen`
