// app/lib/features/export/export_sheet.dart
//
// Auszüge: Ausgaben als PDF oder Tabelle (Tab Ausgaben) und „Meine Daten“
// (Profil). Erstellt wird alles auf dem Gerät.

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/services/data_export.dart';
import '../../core/services/expense_export.dart';
import '../../core/services/expense_stats.dart';
import '../../core/services/file_saver/file_saver.dart' as saver;
import '../../core/services/telemetry.dart';
import '../../core/theme/app_theme.dart';

typedef SaveFile = Future<saver.SaveResult> Function(Uint8List bytes, String name, String mime);

/// Austauschbar für Tests.
SaveFile exportSaveFile = saver.saveFile;

typedef _Built = ({Uint8List bytes, String name, String mime});

const _pdfMime = 'application/pdf';

Future<void> showExpenseExportSheet(
  BuildContext context, {
  required Month month,
  required ExpenseReport Function(ExportRange range) report,
}) =>
    _sheet(context, ExpenseExportSheet(month: month, report: report));

Future<void> showDataExportSheet(BuildContext context) => _sheet(context, const DataExportSheet());

Future<void> _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
          child: child,
        ),
      ),
    );

/// Erstellen, speichern, Fehler zeigen. Verlangt der Browser einen frischen
/// Tipp, bleibt die fertige Datei liegen und der Knopf heißt „Jetzt speichern“.
mixin _Exporter<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;
  _Built? ready;

  Future<void> run(Future<_Built> Function() build) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      // Erst den Ladekreis zeichnen: Das PDF rechnet im selben Thread
      await WidgetsBinding.instance.endOfFrame;
      final file = ready ?? await build();
      final result = await exportSaveFile(file.bytes, file.name, file.mime);
      if (!mounted) return;
      switch (result) {
        case saver.SaveResult.done:
          Navigator.pop(context);
        case saver.SaveResult.needsTap:
          setState(() => ready = file);
        case saver.SaveResult.cancelled:
          break;
        case saver.SaveResult.unsupported:
          setState(() => error = 'Speichern geht auf diesem Gerät noch nicht. Öffne die App im Browser.');
      }
    } catch (e) {
      debugPrint('[Export] $e');
      if (mounted) setState(() => error = 'Das hat nicht geklappt. Prüfe die Verbindung und versuche es noch einmal.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget submit({required String label, required VoidCallback? onPressed}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null) ...[
            Text(error!, key: const Key('export_error'), style: AppText.small.copyWith(color: AppColors.danger)),
            const SizedBox(height: AppSpace.s),
          ],
          FilledButton(
            key: const Key('export_go'),
            onPressed: busy ? null : onPressed,
            child: busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(ready != null ? 'Jetzt speichern' : label),
          ),
        ],
      );
}

enum _Range { month, year, all, custom }

class ExpenseExportSheet extends StatefulWidget {
  final Month month;
  final ExpenseReport Function(ExportRange range) report;
  const ExpenseExportSheet({super.key, required this.month, required this.report});

  @override
  State<ExpenseExportSheet> createState() => _ExpenseExportSheetState();
}

class _ExpenseExportSheetState extends State<ExpenseExportSheet> with _Exporter {
  _Range _range = _Range.month;
  DateTimeRange? _custom;
  bool _pdf = true;
  bool _lines = false;

  ExportRange get _selected => switch (_range) {
        _Range.month => ExportRange.month(widget.month),
        _Range.year => ExportRange.year(widget.month.year),
        _Range.all => ExportRange.all,
        _Range.custom => ExportRange.custom(_custom!.start, _custom!.end),
      };

  void _set(VoidCallback change) => setState(() {
        change();
        ready = null;
        error = null;
      });

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _custom,
      helpText: 'Zeitraum wählen',
      saveText: 'Fertig',
    );
    if (picked != null) {
      _set(() {
        _custom = picked;
        _range = _Range.custom;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report(_selected);
    Widget chip(_Range r, String label) => ChoiceChip(
          key: Key('export_range_${r.name}'),
          label: Text(label),
          selected: _range == r,
          onSelected: (_) => r == _Range.custom ? _pickCustom() : _set(() => _range = r),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      const Text('Auszug erstellen', style: AppText.title),
      Text(report.book, style: AppText.small),
      const SizedBox(height: AppSpace.l),
      const Text('Zeitraum', style: AppText.section),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.s, runSpacing: AppSpace.xs, children: [
        chip(_Range.month, widget.month.label),
        chip(_Range.year, '${widget.month.year}'),
        chip(_Range.all, 'Alles'),
        chip(_Range.custom, _custom == null ? 'Eigener Zeitraum' : ExportRange.custom(_custom!.start, _custom!.end).label),
      ]),
      const SizedBox(height: AppSpace.l),
      const Text('Format', style: AppText.section),
      const SizedBox(height: AppSpace.xs),
      SegmentedButton<bool>(
        key: const Key('export_format'),
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: true, label: Text('PDF')),
          ButtonSegment(value: false, label: Text('Tabelle (Excel)')),
        ],
        selected: {_pdf},
        onSelectionChanged: (v) => _set(() => _pdf = v.first),
      ),
      SwitchListTile.adaptive(
        key: const Key('export_lines'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Mit einzelnen Artikeln', style: AppText.body),
        value: _lines,
        onChanged: (v) => _set(() => _lines = v),
      ),
      Text(
        report.purchases.isEmpty
            ? 'In diesem Zeitraum gibt es keine Belege.'
            : '${report.purchases.length} ${report.purchases.length == 1 ? 'Beleg' : 'Belege'}, ${euro(report.total)}',
        key: const Key('export_summary'),
        style: AppText.small,
      ),
      const SizedBox(height: AppSpace.m),
      submit(
        label: _pdf ? 'PDF erstellen' : 'Tabelle erstellen',
        onPressed: report.purchases.isEmpty
            ? null
            : () {
                Telemetry.track('export_expenses', props: {'format': _pdf ? 'pdf' : 'csv', 'range': _range.name, 'lines': _lines});
                run(() async => _pdf
                    ? (bytes: await ExpensePdf.build(report, withLines: _lines), name: report.fileName('pdf'), mime: _pdfMime)
                    : (bytes: ExpenseCsv.build(report, withLines: _lines), name: report.fileName('csv'), mime: 'text/csv'));
              },
      ),
    ]);
  }
}

class DataExportSheet extends StatefulWidget {
  const DataExportSheet({super.key});

  @override
  State<DataExportSheet> createState() => _DataExportSheetState();
}

class _DataExportSheetState extends State<DataExportSheet> with _Exporter {
  bool _pdf = true;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const Text('Meine Daten', style: AppText.title),
        const SizedBox(height: AppSpace.s),
        const Text(
          'Liste, Gruppen, Ausgaben, gemerkte Angebote, Meldungen und Einstellungen. '
          'Das PDF ist zum Lesen, die Datei (JSON) enthält jedes Detail und lässt sich weiterverarbeiten. '
          'Bei Gruppen sind auch gemeinsame Einträge dabei.',
          style: AppText.small,
        ),
        const SizedBox(height: AppSpace.l),
        SegmentedButton<bool>(
          key: const Key('export_format'),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: true, label: Text('PDF')),
            ButtonSegment(value: false, label: Text('Datei (JSON)')),
          ],
          selected: {_pdf},
          onSelectionChanged: (v) => setState(() {
            _pdf = v.first;
            ready = null;
          }),
        ),
        const SizedBox(height: AppSpace.l),
        submit(
          label: 'Meine Daten erstellen',
          onPressed: () {
            Telemetry.track('export_my_data', props: {'format': _pdf ? 'pdf' : 'json'});
            run(() async {
              final data = await DataExport.load();
              return _pdf
                  ? (bytes: await data.toPdf(), name: 'Meine-Daten.pdf', mime: _pdfMime)
                  : (bytes: data.toJsonFile(), name: 'Meine-Daten.json', mime: 'application/json');
            });
          },
        ),
      ]);
}
