---
type: baustelle
status: in Arbeit
prioritaet: hoch
modell: stark
aktualisiert: 2026-12-12
tags: [baustelle]
---
# Produktauswahl mit Anpassen

Wunsch Magnus (12.12.): Jedes Produkt lässt sich erst einfach wählen und dann bei Bedarf schrittweise genauer machen. Das muss dynamisch und für den Nutzer einfach sein.

## So soll es sich anfühlen
- Tippen „Skyr“, dann reicht ein Tipp: In der Liste steht „Skyr“, die App nimmt das günstigste Angebot.
- Darunter ein Knopf **„Anpassen“**. Er öffnet die nächste passende Stufe: Marke, Sorte, Größe usw.
- Die Stufen hängen voneinander ab, z. B. „Schokolade“ → Marke „Milka“ → Sorte „Alpenmilch“. Angeboten wird nur, was zur vorigen Wahl passt.
- Das gilt für **jedes** Produkt, nicht nur für Eier oder Grundartikel.
- Nach jeder Wahl geht es intuitiv weiter (nächste Stufe oder fertig). Keine Sackgasse, kein Formular. Zurück und ändern geht jederzeit; „Egal“ bleibt auf jeder Stufe möglich.
- Gewählt „Milka Alpenmilch“ → in der Liste steht das genau so, Preis und Angebotsmelder passen sich an.

## Ausgangslage im Code
- [variant_picker.dart](../../app/lib/features/shopping_list/variant_picker.dart) kennt nur eine Stufe „Sorte“ (Egal oder bestimmte Sorte, mit Preis „ab“) über `ItemGroup`.
- Grundartikel: [grundartikel.dart](../../app/lib/core/services/grundartikel.dart), Suche mit Sorte und Menge (PR #39).

## Umsetzungsplan (Loop, 12.12., freigegeben und umgesetzt)
**Ziel:** Ein Tipp auf „Skyr“ legt Skyr auf die Liste, fertig. Unter dem neuen Eintrag erscheint „Anpassen“. Dort wählt man Stufe für Stufe (Marke → Sorte → Größe), jede Stufe zeigt nur, was zur vorigen Wahl passt; auf jeder Stufe „Egal“.

**Heute:** Tipp auf eine Gruppe mit mehreren Sorten öffnet sofort das Artikel-Blatt mit einer flachen Sortenliste ([variant_picker.dart](../../app/lib/features/shopping_list/variant_picker.dart)). Marke und Größe sind darin vermischt.

**Betroffene Dateien**
- neu `app/lib/core/services/product_facets.dart`: Stufen aus den Produkten einer Gruppe ableiten (Marke aus `brand`/Eigenmarke, Sorte = Name ohne Marke/Gruppe/Größe, Größe aus `quantityAmount`/`quantityUnit`). Stufen mit nur einem Wert werden übersprungen
- neu `app/lib/features/shopping_list/refine_picker.dart`: Stufen als Chips, gewählte Stufen als Brotkrumen oben („Schokolade › Milka › Alpenmilch“), antippen = zurück
- [shopping_list_screen.dart](../../app/lib/features/shopping_list/shopping_list_screen.dart): `_addGroup` öffnet nicht mehr automatisch das Blatt, sondern zeigt unter dem neuen Eintrag „Anpassen“; im Blatt ersetzt `RefinePicker` den `VariantPicker`
- [shopping_list_controller.dart](../../app/lib/features/shopping_list/shopping_list_controller.dart): `refine(id, choice)` setzt Name und Produkt
- Tests: `app/test/product_facets_test.dart`, Widget-Test Schokolade → Milka → Alpenmilch

**Speichern ohne Migration:** Die Wahl steht im Namen (`raw_text`: „Milka Alpenmilch“, „Skyr · Ísey“) und, sobald sie eindeutig ist, im Produkt (`product_id`). Beides gleicht der gemeinsame Listen-Abgleich schon heute ab.

**Schritte**
1. Facetten-Logik + Unit-Tests (reine Dart-Logik)
2. RefinePicker im Artikel-Blatt statt VariantPicker
3. „Anpassen“ unter neu hinzugefügten Einträgen, kein automatisches Blatt mehr
4. Angebotsmelder merkt so genau wie gewählt (Marke + Produkt oder ganze Marke)
5. Später: Marken/Sorten zusätzlich aus Angebotsdaten (`offer_hits`), damit es mehr als die 250 Katalogprodukte gibt

**Offen / Risiken**
- Katalog ist klein (z. B. Schokolade: Eigenmarke Vollmilch/Zartbitter, Milka Alpenmilch). Die Stufen sind erst mit Angebotsdaten richtig reich (Schritt 5)
- Bleibt nach der Wahl mehr als ein Produkt übrig (nur Marke gewählt), rechnet der Optimierer mit dem günstigsten davon
- Verhaltensänderung: Eier & Co. öffnen das Blatt nicht mehr von selbst. Gewünscht laut Magnus, aber bisherige Tests dazu anpassen

## Stand 12.12.
- Schritt 1–3 umgesetzt (PR #67): `product_facets.dart` (Stufen, Name ↔ Wahl, Teilwahl löst im Katalog nur innerhalb der Wahl auf), `refine_picker.dart` (Pfad + Stufen, „Egal“, Abschluss mit Preis), „Anpassen“ unter jedem Vorschlag mit Sorten, Antippen legt nur noch das Ding an. Kachel zeigt die Wahl kurz („Milka Alpenmilch“)
- Schritt 4: Angebotsmelder nimmt schon die gewählte Marke (über das gewählte Produkt), keine Extra-Änderung
- Geprüft: 300 Flutter-Tests (neu `product_facets_test.dart` inkl. Widget-Test Skyr / Schokolade → Milka), Backend-Tests, im Browser (Hochformat)

## Nächste Schritte
- [x] Freigabe des Plans durch Magnus (12.12.)
- [x] Schritt 1–4 (PR #67)
- [x] Schritt 5: Teil A (übernommene Angebote, PR #71), Teil C (Open Food Facts, PR #72)
- [ ] Praxistest auf dem iPhone

## Plan Schritt 5: mehr Marken und Sorten (Loop, 12.12., freigegeben: A dann C)
**Ziel:** „Anpassen“ zeigt nicht nur die 250 Katalogprodukte, sondern auch Marken und Sorten, die es wirklich gibt (z. B. Schokolade → Ritter Sport, Lindt …). Wer so eine Marke wählt, bekommt sie in die Liste; gerechnet wird mit dem günstigsten passenden Preis, den die App kennt.

**Quellen, geprüft im Code**
| Quelle | Was sie liefert | Haken |
| :-- | :-- | :-- |
| A: übernommene Wochenangebote (Übernehmen-Knopf, lokal) | Titel wie „Ritter Sport Schokolade 100g“ mit Preis und Kette | nur was gerade im Prospekt ist, nur wer den Knopf nutzt |
| B: Suche im Angebotsmelder (marktguru, Funktion `angebotsmelder`) | Marke + Produkt + Preis für einen Begriff, gruppiert | braucht Konto, 30 Suchen pro Stunde, inoffizielle Quelle |
| C: Open Food Facts (offene Daten, ODbL) | Marken je Warengruppe in Deutschland, sehr breit | ohne Preise, Lizenz verlangt Namensnennung; einmal per Skript als Datei in `app/assets/` |

**Empfehlung:** erst A (lokal, offline, keine neue Quelle), dann C als feste Liste für Marken ohne Angebot. B nur als Knopf „Mehr Marken suchen“ für Angemeldete, wenn A und C nicht reichen.

**Betroffene Dateien (Teil A)**
- [product_facets.dart](../../app/lib/core/services/product_facets.dart): Werte einer Stufe = Katalog + passende Angebote (Titel enthält den Gruppennamen oder ein Synonym). Angebote ohne Katalog-ID erscheinen als Wert mit Preis „im Angebot“
- [catalog_service.dart](../../app/lib/core/services/catalog_service.dart): `matchRawText` löst „Schokolade · Ritter Sport“ auf das Angebot auf, sonst auf das günstigste der Gruppe mit Hinweis „Marke nicht im Preiskatalog“
- [refine_picker.dart](../../app/lib/features/shopping_list/refine_picker.dart): Kennzeichnung „im Angebot bei REWE“ an solchen Werten
- Tests: `product_facets_test.dart` (Angebot erweitert die Marken, Wahl bleibt nach Ablauf des Angebots in der Liste stehen)

**Speichern:** weiter ohne Migration (Wahl steht im Namen).

**Offen / Risiken**
- Titel aus Prospekten sind uneinheitlich („RITTER SPORT Bunte Vielfalt 100g“): Marke erkennen über eine kleine Markenliste (aus C) oder das erste Wort; Fehlzuordnungen möglich
- Läuft das Angebot ab, steht die Marke weiter in der Liste, der Preis fällt auf den Gruppenpreis zurück
- C: Größe der Datei (nur Marken je Katalog-Gruppe, Ziel unter 100 KB) und Namensnennung unter Profil → Rechtliches

**Fragen an Magnus**
1. Reihenfolge A → C ok?
2. Open Food Facts als Markenliste (ODbL, Namensnennung in der App) ok?

## Stand Schritt 5 (12.12.)
- Teil A umgesetzt: [offer_products.dart](../../app/lib/core/services/offer_products.dart) macht aus gültigen übernommenen Angeboten ohne Katalog-Zuordnung Produkte `offer:<id>` der passenden Warengruppe (`ItemGroups.groupNameForText`). Sie erweitern Marken/Sorten in „Anpassen“, tragen „Im Angebot bei …“, werden nie als `product_id` gespeichert. Läuft das Angebot ab, bleibt die Wahl im Namen, gerechnet wird mit dem günstigsten der Warengruppe
- Teil C umgesetzt: robots.txt von Open Food Facts sperrt die API für Bots; Magnus hat am 12.12. ausnahmsweise die offizielle Such-Schnittstelle erlaubt. [off_brands.js](../../scrapers/off_brands.js) (von Hand, gedrosselt) schreibt bis 12 Marken je Warengruppe nach `app/assets/brands_off.json`; Marke zählt nur in der typischen Kategorie der Treffer (sonst landet Skippy bei Butter), Händlernamen raus. [brand_directory.dart](../../app/lib/core/services/brand_directory.dart) hängt sie in „Anpassen“ hinter die Marken mit Preis („Noch ohne Preis“); Wahl endet dort, gerechnet wird mit dem günstigsten der Warengruppe. Namensnennung unter Profil → Rechtliches
