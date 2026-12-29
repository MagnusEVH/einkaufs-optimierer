---
type: entscheidung
status: gilt
datum: 2026-12-29
tags: [entscheidung, design]
---
# Einkaufsliste mit Korb und eigenen Bildern

**Kontext:** Die leere Liste wirkte kahl, Emojis sahen je nach Gerät anders aus und passten nicht zueinander. Aus vier Entwürfen hat Magnus Entwurf D gewählt, bei den Nudeln die „große Form“.

**Entscheidung:** Marinefläche mit Korb zum Start, danach ein schmaler Kopf und farbige Körbe je Warengruppe. Alle 788 Grundartikel haben ein eigenes gezeichnetes Bild oder teilen sich ein passendes, Unbekanntes bekommt das Bild seiner Warengruppe. Menge und Größe stehen in einem eigenen Schildchen und werden nie gekürzt. Überschriften in Fredoka (SIL OFL 1.1), vom eigenen Server.

**Folgen:**
- Bilder sind PNG aus `app/tool/icons/bilder/` (gebaut mit `node app/tool/icons/bauen.js`), nicht `CustomPaint`: dicke Rundungen werden dort zackig.
- Ein neuer Grundartikel braucht ein Motiv (`bild:<motiv-id>`), sonst schlägt `item_icon_test` an.
- „Wie gewohnt“ zählt Artikel nur auf dem Gerät (`item_usage_v1`).
- „6 × 1,5 l Mineralwasser“ wird 6 Stück „Mineralwasser 1,5 l“. So stimmt die Zahl der Packungen auch ohne zugeordnetes Produkt.
