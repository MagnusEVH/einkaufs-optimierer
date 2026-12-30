// app/lib/core/services/open_price_service.dart
//
// Offene Preise: Preise aus Open Prices (Open Food Facts, ODbL), jede Nacht vom
// Server geholt. Die App ordnet sie dem Katalog zu, aber nur sichere Treffer
// (Regeln in price_match.dart). Angebotspreise zählen nicht, es geht um den
// Regalpreis. Mehrere Strichcodes je Katalogprodukt und Kette: Median aus den
// 30 Tagen bis zur neuesten Meldung, wie auf dem Server je Strichcode.
//
// Sparsam: Die Schnittstelle `current_prices` liefert Mediane je Strichcode und
// Kette samt Version. Gespeichert wird nur das Ergebnis der Zuordnung; ist die
// Version unverändert, schickt der Server nichts weiter.

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException, SupabaseClient;
import '../models/product.dart';
import '../models/store.dart';
import 'preferences_storage.dart';
import 'price_match.dart';
import 'supabase_service.dart';

export 'price_match.dart' show parseQuantity, sameSize;

class OpenPriceRow {
  /// Strichcode, für die geprüfte Liste in ean_match.dart.
  final String? ean;
  final String? name;
  final String? brand;
  final String? quantity;
  final String chain;
  final int priceCents;
  final bool discounted;
  final DateTime observedOn;

  /// Zahl der Meldungen hinter [priceCents].
  final int samples;
  const OpenPriceRow(
      {this.ean,
      this.name,
      this.brand,
      this.quantity,
      required this.chain,
      required this.priceCents,
      this.discounted = false,
      required this.observedOn,
      this.samples = 1});

  static OpenPriceRow? fromJson(Map<String, dynamic> j) {
    final chain = j['chain'], price = j['price_cents'], day = j['observed_on'];
    if (chain is! String || price is! int || day is! String) return null;
    final d = DateTime.tryParse(day);
    if (d == null) return null;
    return OpenPriceRow(
      ean: _text(j['product_code']),
      name: _text(j['product_name']),
      brand: _text(j['brand']),
      quantity: _text(j['quantity']),
      chain: chain,
      priceCents: price,
      discounted: j['discounted'] == true,
      observedOn: d,
    );
  }

  static String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
}

class OpenPrice {
  final int medianCents;
  final int samples;
  final DateTime lastSeen;
  const OpenPrice(this.medianCents, this.samples, this.lastSeen);
}

/// Sicheres Katalogprodukt für eine Zeile, sonst null.
Product? sureMatch(OpenPriceRow r) => matchProduct(name: r.name, brand: r.brand, quantity: r.quantity, ean: r.ean);

int median(List<int> v) {
  final s = [...v]..sort();
  final mid = s.length ~/ 2;
  return s.length.isOdd ? s[mid] : ((s[mid - 1] + s[mid]) / 2).round();
}

/// Kalendertag als Zahl, unabhängig von Uhrzeit und Zeitumstellung.
int _day(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

/// Median je Produkt und Kette aus sicheren, regulären Preisen, höchstens
/// [OpenPriceService.maxAge] alt. Davon zählen nur die letzten
/// [OpenPriceService.windowDays] Tage bis zur neuesten Meldung, sonst entstünde
/// aus altem und neuem Preis einer, den es nie gab. Jede Bezeichnung wird nur
/// einmal zugeordnet.
Map<String, OpenPrice> aggregateOpenPrices(Iterable<OpenPriceRow> rows, DateTime now) {
  final matched = <(String?, String?, String?, String?), Product?>{};
  final byKey = <String, List<OpenPriceRow>>{};
  for (final r in rows) {
    if (r.discounted || r.priceCents <= 0 || now.difference(r.observedOn) > OpenPriceService.maxAge) continue;
    final p = matched.putIfAbsent((r.ean, r.name, r.brand, r.quantity), () => sureMatch(r));
    if (p == null) continue;
    byKey.putIfAbsent('${p.id}|${r.chain}', () => []).add(r);
  }
  return byKey.map((key, all) {
    final newest = all.map((r) => r.observedOn).reduce((a, b) => a.isAfter(b) ? a : b);
    final recent = [for (final r in all) if (_day(newest) - _day(r.observedOn) < OpenPriceService.windowDays) r];
    return MapEntry(
      key,
      OpenPrice(median([for (final r in recent) r.priceCents]), recent.fold(0, (a, r) => a + r.samples), newest),
    );
  });
}

/// Antwort von `current_prices` in Zeilen übersetzen (eine je Strichcode und
/// Kette). Unbrauchbare Einträge fallen weg.
Iterable<OpenPriceRow> rowsFromSnapshot(Map<dynamic, dynamic> snapshot) sync* {
  final chains = snapshot['chains'], products = snapshot['p'];
  if (chains is! List || products is! List) return;
  for (final p in products) {
    if (p is! List || p.length < 5 || p[4] is! List) continue;
    for (final x in p[4] as List) {
      if (x is! List || x.length < 4) continue;
      final [chain, cents, count, day, ...] = x;
      final date = DateTime.tryParse('$day');
      if (chain is! int || chain < 0 || chain >= chains.length || cents is! int || date == null) continue;
      yield OpenPriceRow(
        ean: OpenPriceRow._text(p[0]),
        name: OpenPriceRow._text(p[1]),
        brand: OpenPriceRow._text(p[2]),
        quantity: OpenPriceRow._text(p[3]),
        chain: '${chains[chain]}',
        priceCents: cents,
        observedOn: date,
        samples: count is int ? count : 1,
      );
    }
  }
}

class OpenPriceService {
  /// Ältere Preise zählen nicht mehr als echt.
  static const maxAge = Duration(days: 180);

  /// Zeitraum bis zur neuesten Meldung, der in den Median eingeht (Server:
  /// `ingest_open_prices`).
  static const windowDays = 30;

  /// Bei jeder Änderung an der Berechnung erhöhen, sonst nutzt die App ihr
  /// gespeichertes Ergebnis weiter, bis der Server neue Preise hat.
  static const _medianVersion = 2;
  static const _cacheKey = 'open-prices';
  static const _pageSize = 1000; // Supabase kappt Antworten bei 1000 Zeilen

  static Map<String, OpenPrice> _byKey = {};

  static OpenPrice? of(String productId, SupermarketChain chain) => _byKey['$productId|${chain.name}'];

  @visibleForTesting
  static void setForTest(Map<String, OpenPrice> data) => _byKey = data;

  /// Nach dem Katalog laden (braucht ihn für die Zuordnung). Nur angemeldet.
  static Future<void> load({DateTime? now}) async {
    final c = SupabaseService.client;
    if (c == null || SupabaseService.isDemoMode || !SupabaseService.isSignedIn) return;
    await loadFrom(
      rpc: (have) => c.rpc<dynamic>('current_prices', params: {'p_have': have}),
      table: () => _loadTable(c),
      now: now ?? DateTime.now(),
    );
  }

  /// Ablauf ohne festen Server (für Tests): Speicher sofort nutzen, dann mit der
  /// gespeicherten Version nachfragen. Kennt der Server die Schnittstelle noch
  /// nicht, über die Tabelle laden. Bei anderen Fehlern bleibt der alte Stand.
  @visibleForTesting
  static Future<void> loadFrom({
    required Future<dynamic> Function(String? have) rpc,
    required Future<List<OpenPriceRow>> Function() table,
    required DateTime now,
  }) async {
    final stamp = '${matchStamp()}-m$_medianVersion';
    String? have;
    try {
      final saved = await PreferencesStorage.loadJson(_cacheKey);
      if (saved is Map && saved['stamp'] == stamp) {
        _byKey = _decode(saved['p'] as Map);
        have = saved['v'] as String?;
      }
    } catch (e) {
      debugPrint('Gespeicherte offene Preise unbrauchbar: $e');
    }
    try {
      final answer = await rpc(have);
      if (answer is! Map || answer['same'] == true) return;
      _byKey = aggregateOpenPrices(rowsFromSnapshot(answer), now);
      await PreferencesStorage.saveJson(_cacheKey, {'v': answer['v'], 'stamp': stamp, 'p': _encode(_byKey)});
    } on PostgrestException catch (e) {
      // PGRST202 = Funktion unbekannt (Migration noch nicht eingespielt)
      if (e.code != 'PGRST202' && e.code != '42883') {
        debugPrint('Offene Preise nicht geladen: $e');
        return;
      }
      try {
        _byKey = aggregateOpenPrices(await table(), now);
      } catch (e) {
        debugPrint('Offene Preise nicht geladen: $e');
      }
    } catch (e) {
      debugPrint('Offene Preise nicht geladen: $e');
    }
    debugPrint('Offene Preise: ${_byKey.length} sichere Zuordnungen');
  }

  static Future<List<OpenPriceRow>> _loadTable(SupabaseClient c) async {
    final out = <OpenPriceRow>[];
    for (var from = 0;; from += _pageSize) {
      final rows = await c
          .from('open_prices')
          .select('product_code, product_name, brand, quantity, chain, price_cents, discounted, observed_on')
          .order('id')
          .range(from, from + _pageSize - 1);
      out.addAll([for (final r in rows) if (OpenPriceRow.fromJson(r) case final x?) x]);
      if (rows.length < _pageSize) return out;
    }
  }

  static Map<String, dynamic> _encode(Map<String, OpenPrice> m) => {
        for (final e in m.entries) e.key: [e.value.medianCents, e.value.samples, e.value.lastSeen.toIso8601String()],
      };

  static Map<String, OpenPrice> _decode(Map m) => {
        for (final e in m.entries)
          e.key as String: OpenPrice(e.value[0] as int, e.value[1] as int, DateTime.parse(e.value[2] as String)),
      };
}
