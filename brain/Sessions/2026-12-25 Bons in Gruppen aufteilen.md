---
type: session
datum: 2026-12-25
agent: Claude Code (Opus 5.5) mit 3 Unteragenten
prs: []
tags: [session, ausgaben, gruppen]
---
# 2026-12-25 – Bons in Gruppen aufteilen, universelle Bons

## Erledigt
- Nach dem Scan: „Wessen Ausgabe?“ (nur meine / Gruppe), wer hat bezahlt, Aufteilen-Seite: Positionen auf eine Person, mehrere (2 von 3) oder alle, Pfand folgt dem Artikel, Schlüssel (Gewichte) für gemeinsame Positionen, Live-Anteil je Person ([split_screen.dart](../../app/lib/features/expenses/split_screen.dart)).
- Tab Ausgaben: Umschalter Meine / Gruppen, Karte „Wer zahlt wem“ mit Salden, „Erledigt“ trägt einen Ausgleich ein, „Ausgleich erfassen“, letzte Ausgleiche mit Löschen ([group_balance.dart](../../app/lib/features/expenses/group_balance.dart)). Beleg: „Bezahlt von“, Anteile, „Aufteilung ändern“.
- Abgleich holt jetzt alle lesbaren Belege (persönlich + Gruppen, RLS), Filter je Buch.
- Universelle Bons: Tankstellen (19 Marken), unbekannte Läden (Name aus erster Zeile), Mengen mit kg/g/l/ml, Preise je Einheit mit 3 Nachkommastellen → gespeichert als `quantity`, `unit`, `unit_price_mills`; Anzeige „45,32 l × 1,799 €/l“, Auswertung „Tanken“ ⛽, Ladenname statt „Weitere Märkte“.
- Server: Migration `20261225000001_aufteilen.sql` (additiv), Tabelle `settlements`, 58 RLS-Tests.
- Unteragenten: Bon-Erkennung, Migration, Modell + Rechenlogik parallel; Oberfläche und Dienste selbst.
- Tests: 362 Flutter, alle Backend-Tests, 58 RLS. Sichttest im Browser mit Aral-Bon (Import, Tab, Beleg).

## Offen
- **Migration in Supabase einspielen**, vorher scheitert Speichern in Gruppen (Server kennt `for`-Listen, `merchant`, `settlements` nicht).
- Praxistest mit zwei Konten in einer Gruppe (Aufteilen, Saldo, Ausgleich auf beiden Geräten).
- Kein Realtime-Abo: neue Belege anderer erscheinen beim Öffnen des Tabs bzw. nach dem Speichern.
- Persönlichen Beleg nachträglich in die Gruppe schieben geht nicht (Server: Buch bleibt).
- Fester Schlüssel je Gruppe, Export vor Austritt (Schritt B Rest).

## Gelernt
- Siehe [[Stolperfallen]]: `$'` in JS-`String.replace`-Ersatztext.

## Nachtrag: Gruppenrechte und Übersicht (PR #86 gemergt, neuer Branch `claude/gruppen-rechte-uebersicht`)
- Gruppenübersicht im Tab Ausgaben: Ring „Wer hat wie viel bezahlt“ (Monat/Gesamt), je Person bezahlt und Anteil, Antippen hebt hervor ([group_overview.dart](../../app/lib/features/expenses/group_overview.dart)). Kuchen auf Wunsch von Magnus, Werte stehen als Text daneben, feste Farbe je Person (nach ID).
- Rechte: Owner schaltet „nur Admins legen fest, wer bezahlt hat“, macht Mitglieder zu Admins; Ausgleiche nur Beteiligte/Admins: [[Gruppenrechte bei Ausgaben]]. Server per Trigger (Unteragent), App graut aus.
- Tests: 369 Flutter, Backend, 63 RLS. Ring als Testbild geprüft (echte Gruppe braucht Konto).
- Offen: beide Migrationen (`…000001_aufteilen`, `…000002_gruppenrechte`) einspielen, Praxistest mit zwei Konten.

## Nachtrag 26.12.
- Beide Migrationen sind seit 25.12. eingespielt und geprüft (PR #87 live). Offen nur noch der Praxistest mit zwei Konten.
