// app/lib/core/services/expense_export.dart
//
// Ausgaben als Auszug: PDF (Übersicht, auf Wunsch mit allen Artikeln) und CSV
// für Excel/Numbers. Wird komplett auf dem Gerät erzeugt.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/purchase.dart';
import '../theme/app_theme.dart' show euro;
import 'expense_stats.dart';
import 'item_icons.dart';

/// Zeitraum, beide Tage eingeschlossen. null = offen.
class ExportRange {
  final DateTime? from;
  final DateTime? to;
  final String label;
  const ExportRange(this.label, {this.from, this.to});

  factory ExportRange.month(Month m) =>
      ExportRange(m.label, from: DateTime(m.year, m.month), to: DateTime(m.year, m.month, m.days));
  factory ExportRange.year(int y) => ExportRange('$y', from: DateTime(y), to: DateTime(y, 12, 31));
  factory ExportRange.custom(DateTime from, DateTime to) =>
      ExportRange('${dateText(from)} bis ${dateText(to)}', from: from, to: to);
  static const all = ExportRange('Gesamter Zeitraum');

  bool contains(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return (from == null || !day.isBefore(from!)) && (to == null || !day.isAfter(to!));
  }
}

String dateText(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Bezahlt und Anteil einer Person (nur Gruppen).
class PersonLine {
  final String name;
  final int paid;
  final int share;
  const PersonLine(this.name, this.paid, this.share);
}

class ExpenseReport {
  /// „Meine Ausgaben“ oder Name der Gruppe.
  final String book;
  final ExportRange range;

  /// Älteste zuerst.
  final List<Purchase> purchases;

  /// Name je Teilnehmer-ID, leer im persönlichen Buch.
  final Map<String, String> names;
  final List<PersonLine> persons;
  final DateTime createdAt;

  ExpenseReport({
    required this.book,
    required this.range,
    required Iterable<Purchase> purchases,
    this.names = const {},
    this.persons = const [],
    DateTime? createdAt,
  })  : purchases = purchases.where((p) => !p.deleted && range.contains(p.boughtOn)).toList()
          ..sort((a, b) => a.boughtOn.compareTo(b.boughtOn)),
        createdAt = createdAt ?? DateTime.now();

  int get total => ExpenseStats.total(purchases);

  String payer(Purchase p) => p.paidBy == null ? '' : names[p.paidBy] ?? 'Unbekannt';

  /// Summe je Monat in zeitlicher Reihenfolge.
  List<Share> get byMonth {
    final m = <Month, int>{};
    for (final p in purchases) {
      final k = Month.of(p.boughtOn);
      m[k] = (m[k] ?? 0) + p.totalCents;
    }
    return [for (final e in m.entries) Share(e.key.label, e.value)];
  }

  /// Dateiname ohne Leer- und Sonderzeichen.
  String fileName(String ext) => '${fileSlug('Ausgaben $book ${range.label}')}.$ext';
}

String fileSlug(String s) => s
    .replaceAll('ä', 'ae').replaceAll('ö', 'oe').replaceAll('ü', 'ue').replaceAll('ß', 'ss')
    .replaceAll('Ä', 'Ae').replaceAll('Ö', 'Oe').replaceAll('Ü', 'Ue')
    .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

String _category(PurchaseLine l) {
  if (l.category == ExpenseStats.fuelId) return ExpenseStats.fuelLabel;
  if (l.kind != LineKind.artikel || l.category == null) return l.kind == LineKind.artikel ? '' : LineKind.label(l.kind);
  final c = ItemIcons.byId(l.category!);
  return c.id == ItemIcons.other.id ? '' : c.name;
}

class ExpenseCsv {
  ExpenseCsv._();

  /// Semikolon, Komma als Dezimalzeichen und BOM: So öffnet Excel auf Deutsch
  /// die Datei per Doppelklick richtig.
  static Uint8List build(ExpenseReport r, {bool withLines = true}) {
    final group = r.names.isNotEmpty;
    final rows = <List<String>>[
      ['Datum', 'Laden', if (group) 'Bezahlt von', if (withLines) ...['Artikel', 'Menge', 'Warengruppe'], 'Betrag', 'Notiz'],
    ];
    for (final p in r.purchases) {
      final head = [dateText(p.boughtOn), ExpenseStats.shopName(p), if (group) r.payer(p)];
      if (!withLines) {
        rows.add([...head, _amount(p.totalCents), p.note ?? '']);
        continue;
      }
      // Belege ohne Positionen als eine Zeile, damit die Summe stimmt
      final lines = p.lines.isEmpty ? [PurchaseLine(title: 'Beleg ohne Artikel', lineCents: p.totalCents)] : p.lines;
      for (final l in lines) {
        final amount = '${PurchaseLine.germanNumber(l.quantity)}${l.unit == null || l.unit == LineUnit.stk ? '' : ' ${l.unit}'}';
        rows.add([...head, l.title, amount, _category(l), _amount(l.lineCents), p.note ?? '']);
      }
      final diff = p.totalCents - lines.fold<int>(0, (a, l) => a + l.lineCents);
      if (diff != 0) rows.add([...head, 'Differenz zur Bonsumme', '1', '', _amount(diff), p.note ?? '']);
    }
    final text = rows.map((row) => row.map(_cell).join(';')).join('\r\n');
    return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode('$text\r\n')]);
  }

  static String _amount(int cents) => (cents / 100).toStringAsFixed(2).replaceAll('.', ',');

  static String _cell(String s) {
    // Text wie "=1+1" oder "@SUM" würde Excel als Formel ausführen
    final number = RegExp(r'^-?\d+(,\d+)?$').hasMatch(s);
    final safe = !number && RegExp(r'^[=+\-@\t\r]').hasMatch(s) ? "'$s" : s;
    return RegExp('[;"\r\n]').hasMatch(safe) ? '"${safe.replaceAll('"', '""')}"' : safe;
  }
}

/// Gemeinsames Aussehen aller PDF-Auszüge.
class PdfStyle {
  final pw.ThemeData theme;
  final pw.ImageProvider logo;
  PdfStyle._(this.theme, this.logo);

  static const ink = PdfColor.fromInt(0xFF1F1B16);
  static const muted = PdfColor.fromInt(0xFF5E554A);
  static const navy = PdfColor.fromInt(0xFF14233F);
  static const faint = PdfColor.fromInt(0xFFF1F3F8);
  static const line = PdfColor.fromInt(0xFFDDD8D0);

  static Future<PdfStyle> load() async {
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
    final medium = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Medium.ttf'));
    final logo = await rootBundle.load('assets/branding/korbster.png');
    return PdfStyle._(
      pw.ThemeData.withFont(base: regular, bold: medium).copyWith(defaultTextStyle: pw.TextStyle(font: regular, fontBold: medium, fontSize: 10, color: ink)),
      pw.MemoryImage(logo.buffer.asUint8List(logo.offsetInBytes, logo.lengthInBytes)),
    );
  }

  /// Nur Zeichen, die Roboto kennt. Emojis und Co. fallen weg.
  static String clean(String s) => String.fromCharCodes(s.runes.where((r) =>
          (r >= 0x20 && r < 0x7F) || (r >= 0xA0 && r < 0x180) || (r >= 0x384 && r < 0x3CF) || (r >= 0x400 && r < 0x460) ||
          const {0x2013, 0x2014, 0x2018, 0x2019, 0x201A, 0x201C, 0x201D, 0x201E, 0x2022, 0x2026, 0x20AC, 0x2212}.contains(r)))
      .replaceAll(RegExp(r' {2,}'), ' ')
      .trim();

  pw.MultiPage page({
    required String title,
    required String subtitle,
    required DateTime createdAt,
    required String footnote,
    required List<pw.Widget> children,
  }) =>
      pw.MultiPage(
        maxPages: 5000,
        pageTheme: pw.PageTheme(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.fromLTRB(42, 40, 42, 36), theme: theme),
        header: (c) => c.pageNumber > 1
            ? pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 10),
                child: pw.Text(clean('$title · $subtitle'), style: const pw.TextStyle(fontSize: 9, color: muted)))
            : pw.SizedBox(),
        footer: (c) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 10),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text(footnote, style: const pw.TextStyle(fontSize: 8, color: muted)),
            pw.Text('Seite ${c.pageNumber} von ${c.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: muted)),
          ]),
        ),
        build: (_) => [
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text(clean(title), style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: navy)),
                pw.SizedBox(height: 4),
                pw.Text(clean(subtitle), style: const pw.TextStyle(fontSize: 12, color: muted)),
                pw.Text('Erstellt am ${dateText(createdAt)}', style: const pw.TextStyle(fontSize: 9, color: muted)),
              ]),
            ),
            pw.Image(logo, height: 46),
          ]),
          pw.SizedBox(height: 16),
          ...children,
        ],
      );

  pw.Widget heading(String s) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
      child: pw.Text(clean(s), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: navy)));

  /// Tabelle; Spalten in [right] rechtsbündig. Kopfzeile wiederholt sich je Seite.
  pw.Widget table(List<String> head, List<List<String>> rows, {Set<int> right = const {}, Map<int, pw.TableColumnWidth>? widths, Set<int> strong = const {}}) {
    pw.Widget cell(String s, int i, {bool bold = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: pw.Text(clean(s),
              textAlign: right.contains(i) ? pw.TextAlign.right : pw.TextAlign.left,
              style: pw.TextStyle(fontSize: 9.5, fontWeight: bold ? pw.FontWeight.bold : null)),
        );
    return pw.Table(
      columnWidths: widths,
      border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: line, width: 0.5), bottom: pw.BorderSide(color: line, width: 0.5)),
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: faint),
          children: [for (var i = 0; i < head.length; i++) cell(head[i], i, bold: true)],
        ),
        for (var r = 0; r < rows.length; r++)
          pw.TableRow(children: [for (var i = 0; i < rows[r].length; i++) cell(rows[r][i], i, bold: strong.contains(r))]),
      ],
    );
  }
}

class ExpensePdf {
  ExpensePdf._();

  static Future<Uint8List> build(ExpenseReport r, {bool withLines = false}) async {
    final s = await PdfStyle.load();
    final group = r.names.isNotEmpty;
    final months = r.byMonth;
    final doc = pw.Document(title: 'Ausgaben ${r.book}', creator: 'Korbster');

    pw.Widget shares(String title, List<Share> list, {String col = ''}) => s.table(
          [title, 'Betrag', 'Anteil'],
          [for (final x in list) [x.label, euro(x.cents), r.total <= 0 ? '' : '${(x.cents * 100 / r.total).round()} %']],
          right: {1, 2},
          widths: const {0: pw.FlexColumnWidth(4), 1: pw.FlexColumnWidth(1.4), 2: pw.FlexColumnWidth()},
        );

    pw.Widget figure(String label, String value) => pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: PdfStyle.muted)),
            pw.SizedBox(height: 2),
            pw.Text(value, style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold, color: PdfStyle.navy)),
          ]),
        );

    final receipts = <List<String>>[];
    final strong = <int>{};
    for (final p in r.purchases) {
      if (withLines) strong.add(receipts.length);
      receipts.add([
        dateText(p.boughtOn),
        [ExpenseStats.shopName(p), if ((p.note ?? '').isNotEmpty) p.note!].join(' · '),
        if (group) r.payer(p),
        euro(p.totalCents),
      ]);
      if (!withLines) continue;
      for (final l in p.lines) {
        receipts.add(['', [l.title, if (l.amountLabel != null) l.amountLabel!].join(' · '), if (group) '', euro(l.lineCents)]);
      }
    }

    doc.addPage(s.page(
      title: 'Ausgaben',
      subtitle: '${r.book}, ${r.range.label}',
      createdAt: r.createdAt,
      footnote: 'Private Übersicht aus Korbster. Ersetzt keinen Kassenbeleg.',
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.all(14),
          decoration: const pw.BoxDecoration(color: PdfStyle.faint, borderRadius: pw.BorderRadius.all(pw.Radius.circular(8))),
          child: pw.Row(children: [
            figure('Ausgegeben', euro(r.total)),
            figure('Belege', '${r.purchases.length}'),
            if (months.length > 1) figure('Im Schnitt je Monat mit Belegen', euro((r.total / months.length).round())),
          ]),
        ),
        if (r.purchases.isEmpty)
          pw.Padding(padding: const pw.EdgeInsets.only(top: 18), child: pw.Text('In diesem Zeitraum gibt es keine Belege.')),
        if (r.persons.isNotEmpty) ...[
          s.heading('Wer hat was bezahlt'),
          s.table(
            ['Person', 'Bezahlt', 'Eigener Anteil', 'Unterschied'],
            [for (final p in r.persons) [p.name, euro(p.paid), euro(p.share), '${p.paid > p.share ? '+' : ''}${euro(p.paid - p.share)}']],
            right: {1, 2, 3},
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Text('Nur Belege aus diesem Zeitraum, ohne bereits gezahlte Ausgleiche.', style: const pw.TextStyle(fontSize: 8, color: PdfStyle.muted)),
          ),
        ],
        if (months.length > 1) ...[s.heading('Nach Monat'), shares('Monat', months)],
        if (r.purchases.isNotEmpty) ...[
          s.heading('Nach Laden'),
          shares('Laden', ExpenseStats.byChain(r.purchases)),
          s.heading('Nach Warengruppe'),
          shares('Warengruppe', ExpenseStats.byCategory(r.purchases)),
          s.heading(withLines ? 'Belege mit Artikeln' : 'Belege'),
          s.table(
            ['Datum', 'Laden', if (group) 'Bezahlt von', 'Betrag'],
            receipts,
            right: {group ? 3 : 2},
            strong: strong,
            widths: {
              0: const pw.FixedColumnWidth(64),
              1: const pw.FlexColumnWidth(4),
              if (group) 2: const pw.FlexColumnWidth(1.6),
              group ? 3 : 2: const pw.FixedColumnWidth(72),
            },
          ),
        ],
      ],
    ));
    return doc.save();
  }
}
