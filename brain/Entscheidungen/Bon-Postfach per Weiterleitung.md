---
type: entscheidung
status: vorgeschlagen
datum: 2026-12-18
tags: [entscheidung, daten, datenschutz]
---
# Bon-Postfach per Weiterleitung

**Kontext:** eBons (REWE u. a.) liefern echte Filialpreise, kommen aber per Mail oder in der Händler-App. Hochladen von Hand ist mühsam. Eingehende Mails per Webhook (Brevo Inbound, Cloudflare Email Workers) brauchen eine eigene Domain mit MX-Eintrag, die es nicht gibt.

**Vorschlag:** Projekt-Gmail mit Plus-Adresse je Konto (`postfach+CODE@…`). Ein Google-Apps-Script ([Code.gs](../../tools/bon-postfach/Code.gs)) holt alle 10 Minuten Mails mit PDF ab und schickt nur die PDFs an die Funktion `bon-eingang`. Die App liest das PDF wie beim Hochladen (`bon.html`, im Browser) und löscht es danach.

**Folgen:**
- Kostenlos, ohne Domain; später auf eigene Domain umstellbar (nur der Transport ändert sich)
- Datenschutz: Mails liegen kurz im Projekt-Postfach (danach Papierkorb), auf dem Server nur das PDF, höchstens 30 Tage. Gehört in die Datenschutzerklärung
- Code geheim halten; neu erzeugen macht den alten ungültig
- Einrichten (Google-Konto, Secret, Trigger) nur durch Magnus
