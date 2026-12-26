// app/lib/core/services/data_export.dart
//
// „Meine Daten herunterladen“ (Auskunft und Übertragbarkeit, Art. 15 und 20
// DSGVO): alles vom Gerät und, mit Konto, alles vom Server (my_data_export).
// JSON ist vollständig, das PDF die lesbare Zusammenfassung.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/purchase.dart';
import '../theme/app_theme.dart' show euro;
import 'expense_export.dart';
import 'expense_stats.dart';
import 'preferences_storage.dart';
import 'supabase_service.dart';

class DataExport {
  final DateTime createdAt;
  final Map<String, dynamic> device;

  /// null = ohne Konto.
  final Map<String, dynamic>? account;
  const DataExport({required this.createdAt, required this.device, this.account});

  /// Wirft, wenn der Server nicht antwortet: lieber kein Auszug als ein
  /// unvollständiger, der vollständig aussieht.
  static Future<DataExport> load({Future<Map<String, dynamic>> Function()? server, DateTime? now}) async {
    final signedIn = server != null || SupabaseService.isSignedIn;
    final account = !signedIn
        ? null
        : await (server ??
            () async => ((await SupabaseService.client!.rpc('my_data_export')) as Map).cast<String, dynamic>())();
    return DataExport(
      createdAt: now ?? DateTime.now(),
      device: await PreferencesStorage.exportAll(userId: SupabaseService.isSignedIn ? SupabaseService.currentUser?.id : null),
      account: account,
    );
  }

  Uint8List toJsonFile() => utf8.encode(const JsonEncoder.withIndent('  ').convert({
        'app': 'Korbster',
        'erstellt_am': createdAt.toIso8601String(),
        'auf_diesem_geraet': device,
        if (account != null) 'im_konto': account,
      }));

  Future<Uint8List> toPdf() async {
    final s = await PdfStyle.load();
    final a = account;
    List<Map<String, dynamic>> list(String key) =>
        ((a?[key] as List?) ?? const []).whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
    String day(Object? raw) {
      final d = DateTime.tryParse('$raw');
      return d == null ? '' : dateText(d.toLocal());
    }

    final purchases = <Purchase>[];
    for (final raw in a != null ? list('ausgaben') : ((device['purchases_v1_local'] as List?) ?? const []).whereType<Map>()) {
      try {
        final p = Purchase.fromJson(raw.cast<String, dynamic>());
        if (!p.deleted) purchases.add(p);
      } catch (e) {
        debugPrint('[DataExport] Beleg übersprungen: $e'); // steht trotzdem im JSON
      }
    }
    purchases.sort((x, y) => x.boughtOn.compareTo(y.boughtOn));
    final groups = {for (final g in list('gruppen')) '${g['id']}': '${g['name']}'};
    final items = a != null
        ? [for (final i in list('einkaufsliste')) ['${i['raw_text']}', groups['${i['household_id']}'] ?? '', i['checked_at'] == null ? 'offen' : 'erledigt']]
        : [for (final i in ((device['shopping_list_v1'] as List?) ?? const []).whereType<Map>()) ['${i['raw_text'] ?? i['name'] ?? ''}', 'Dieses Gerät', '']];

    pw.Widget facts(List<List<String>> rows) =>
        s.table(['Angabe', 'Gespeichert'], rows, widths: const {0: pw.FlexColumnWidth(2), 1: pw.FlexColumnWidth(3)});

    final doc = pw.Document(title: 'Meine Daten', creator: 'Korbster');
    doc.addPage(s.page(
      title: 'Meine Daten',
      subtitle: a == null ? 'Ohne Konto, nur dieses Gerät' : '${(a['konto'] as Map?)?['email'] ?? ''}',
      createdAt: createdAt,
      footnote: 'Zusammenfassung. Vollständig ist die Datei im Format JSON.',
      children: [
        if (a != null) ...[
          s.heading('Konto'),
          facts([
            ['E-Mail', '${(a['konto'] as Map?)?['email'] ?? ''}'],
            ['Benutzername', '${(a['profil'] as Map?)?['display_name'] ?? ''}'],
            ['Angelegt am', day((a['konto'] as Map?)?['angelegt_am'])],
            ['Zuletzt aktiv', day((a['profil'] as Map?)?['last_seen_on'])],
            ['Bonpreise teilen', a['preise_teilen_seit'] == null ? 'nein' : 'ja, seit ${day(a['preise_teilen_seit'])}'],
          ]),
          s.heading('Gruppen'),
          s.table(['Name', 'Rolle', 'Dabei seit'],
              [for (final g in list('gruppen')) ['${g['name']}', g['rolle'] == 'owner' ? 'Gründer' : 'Mitglied', day(g['dabei_seit'])]]),
          s.heading('Weitere Daten im Konto'),
          facts([
            ['Gemerkte Angebote', list('gemerkte_angebote').map((w) => '${w['brand']} ${w['product'] == '*' ? '(alles)' : w['product']} (${w['zip']})').join(', ')],
            ['„Gibt\'s hier“-Meldungen', '${list('meldungen').length}'],
            ['Geteilte Bonpreise', '${list('geteilte_preise').length}'],
            ['Offene eBons im Postfach', '${list('bon_postfach').length}'],
            ['Ausgleiche in Gruppen', '${list('ausgleiche').length}'],
            ['Nutzungsmessung, Einträge', '${list('nutzungsdaten').length}'],
          ]),
        ],
        s.heading('Auf diesem Gerät'),
        facts([
          ['Zuhause und Arbeit', (device['my_places_v1'] as Map?)?.isNotEmpty == true ? 'gespeichert, nur auf diesem Gerät' : 'nicht gespeichert'],
          ['Gelernte Bonpreise', '${_count(device['observed_prices_v1'])}'],
          ['Nutzung mitzählen', device['telemetry_consent_v1'] == true ? 'ja' : 'nein'],
        ]),
        s.heading('Einkaufsliste (${items.length})'),
        if (items.isEmpty) pw.Text('Keine Einträge.') else s.table(['Artikel', 'Liste', 'Stand'], items),
        s.heading('Ausgaben (${purchases.length} ${purchases.length == 1 ? 'Beleg' : 'Belege'}, ${euro(ExpenseStats.total(purchases))})'),
        if (purchases.isEmpty)
          pw.Text('Keine Belege.')
        else
          s.table(['Datum', 'Laden', 'Buch', 'Betrag'], [
            for (final p in purchases)
              [dateText(p.boughtOn), ExpenseStats.shopName(p), p.householdId == null ? 'Meine' : groups[p.householdId] ?? 'Gruppe', euro(p.totalCents)],
          ], right: {3}),
      ],
    ));
    return doc.save();
  }

  static int _count(Object? v) => v is List ? v.length : (v is Map ? v.length : 0);
}
