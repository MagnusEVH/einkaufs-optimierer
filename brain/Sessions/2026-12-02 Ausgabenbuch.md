---
type: session
datum: 2026-12-02
agent: Claude Code (Opus 5.5)
prs: [61]
tags: [session]
---
# 2026-12-02 – Ausgabenbuch (Phase 5 Schritt A)

## Erledigt
- Bon-Leser: Pfand, Leergut, Rabatt ohne Artikel, Unlesbares als `extras`; Leergut nicht mehr vom Artikel davor abgezogen; Rabatt mit verschlucktem Minus wird verrechnet
- [bon.html](../../app/web/bon.html): Übergabe Version 2 (`receipt`), alle Ketten wählbar
- [offer_import_service.dart](../../app/lib/core/services/offer_import_service.dart): v2, Bons aller Ketten (Preise nur bei Ketten mit Katalog), Puffer bis übernommen/verworfen
- [Migration](../../supabase/migrations/20261202000001_ausgaben.sql): `participants`, `purchases` (alle Spalten für Teilen), `save_purchase`/`delete_purchase`, Ehemalige mit Namen, Löschen endgültig
- [expense_service.dart](../../app/lib/core/services/expense_service.dart): Bon → Einkauf, Warteschlange, Konto-Wechsel sicher
- [expenses_screen.dart](../../app/lib/features/expenses/expenses_screen.dart): Monat, Vormonat, Woche, Markt, Warengruppe, Belege; Einstieg Profil → Ausgaben
- Datenschutzhinweis, Text beim Konto löschen
- Tests: 291 Flutter, 48 RLS (10 neu), Backend. Gates nach unlazy, Prüfer (opus) Runde 2: freigegeben
- Im Browser nachgeprüft: #import= verschwindet schon während des Startbildschirms, Bon kommt nach Neuladen aus dem Puffer, nach Speichern nicht mehr

## Offen
- [x] Migration live (02.12. abends, SQL-Editor, Rechte nachgeprüft: RLS an, 5/5 Teilnehmer übernommen, Tabellen nur lesen, Funktionen nur für Konten, Realtime)
- Praxistest mit echtem Bon und Konto
- Schritt B (Teilen), C (Komfort); Realtime-Abo kommt mit B

## Gelernt
- Unabhängige Prüfung lohnt sich: 1 kritischer Fund (gelöschtes Konto blieb „aktiv“), 7 wichtige, alle mit Test abgesichert
- Siehe [[Stolperfallen]]: NULL in Rechteprüfungen, Kaskaden-Reihenfolge
