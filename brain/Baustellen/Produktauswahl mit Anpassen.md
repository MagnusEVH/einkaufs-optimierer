---
type: baustelle
status: offen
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

## Nächste Schritte
- [ ] Datenmodell: Stufen (Marke → Sorte → Größe) je Warengruppe, Quelle Katalog + Angebotsdaten (marktguru liefert Marke/Produkt)
- [ ] UI-Entwurf: „Anpassen“ unter dem Treffer, Stufen als Chips, nur passende Werte
- [ ] Verknüpfung mit [[Angebotsmelder]] (gemerkt wird so genau wie gewählt)
- [ ] Tests (Widget-Test: Schokolade → Milka → Alpenmilch)
