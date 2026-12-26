---
type: session
datum: 2026-12-26
agent: Claude Code
prs: []
tags: [session, einkaufsliste]
---
# 2026-12-26 – Mehr Artikel in der Liste

## Erledigt
- Alltagsartikel von rund 230 auf 788 erweitert ([grundartikel.dart](../../app/lib/core/services/grundartikel.dart)): Klöße, Kloßteig, Semmelknödel, Gulasch, Rouladen, Schnitzel, Kasseler, Eisbein, Wurst- und Fischsorten, Feinkost, Tiefkühl, Backen, Haushalt.
- Ursache der Lücken: Vieles war nur Synonym. „Klöße“ zeigte Kartoffelpüree, „Gulasch“ zeigte Rindfleisch. Jetzt eigene Einträge mit groben Icons je Klasse.
- Regionale Namen als Synonym (Topfen, Faschiertes, Erdäpfel, Karfiol …), „ss“ statt „ß“, „Soße“ wie „Sauce“.
- Vorschläge: genaue Treffer zuerst, höchstens sechs, Tippfehler erlaubt („Klöse“). Passt ein Alltagsartikel direkt und die Preis-Treffer nur ungefähr, steht er oben.
- Falsche Preise weg: „Wiener Schnitzel“ bekam den Preis von Wiener Würstchen, „Pre-Milch“ den von Vollmilch. Ein Alltagsartikel nimmt nur noch ein Produkt, das er wirklich ist (`Grundartikel.isProduct`), sonst keinen Preis.
- Anzeigefehler behoben: „ · ab 1,29 €“ mit Punkt ohne Text davor.

## Offen
- Artikel ohne Preis bleiben ohne Preis, der Preis-Katalog hat weiter 270 Produkte.

## Gelernt
- Neuer Artikel = eine Zeile. Ein Test prüft, dass jeder Name und jedes Synonym zum eigenen Artikel führt und kein Eintrag „Bitte prüfen“ verlangt.
- Quellen für Lücken: Kategorienverzeichnis von supermarktcheck, österreichischer Küchenwortschatz (Austria-Forum).
