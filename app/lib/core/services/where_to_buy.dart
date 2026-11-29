// app/lib/core/services/where_to_buy.dart
//
// „Wo gibt es Produkt X?“ (Schritt 4). Zwei Quellen, ehrlich getrennt:
//  - gemeldet: „Gibt's hier“-Meldungen aller Konten (Tabelle product_reports,
//    nur über Funktionen, siehe Migration 20261129000001_wo_gibt_es.sql)
//  - vermutlich: Ladentyp passt zur Küche des Artikels (specialty_items.dart)
// Reihenfolge: gemeldet vor vermutlich vor vielleicht, darin nach Entfernung
// oder – auf der Arbeitsroute – nach Umweg.

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/store.dart';
import 'grundartikel.dart';
import 'location_service.dart';
import 'optimizer_service.dart';
import 'specialty_items.dart';
import 'supabase_service.dart';

/// Meldungen werden ab diesem Alter blasser angezeigt …
const reportFadeAfter = Duration(days: 60);

/// … und ab diesem Alter nicht mehr (der Server liefert sie dann auch nicht).
const reportDropAfter = Duration(days: 180);

/// Läden weiter weg als das (oder mit größerem Umweg) zeigt die Suche nicht.
const whereMaxMeters = 50000.0;

/// Gebündelte Meldungen zu einem Produkt in einem Laden.
@immutable
class ProductReport {
  final String storeId;
  final String product;
  final int reports;
  final DateTime lastReported;
  final int? lastPriceCents;
  final bool mine;
  const ProductReport({
    required this.storeId,
    required this.product,
    required this.reports,
    required this.lastReported,
    this.lastPriceCents,
    this.mine = false,
  });

  factory ProductReport.fromJson(Map<String, dynamic> j, {String? storeId}) => ProductReport(
        storeId: (j['store_id'] as String?) ?? storeId ?? '',
        product: j['product'] as String,
        reports: (j['reports'] as num).toInt(),
        lastReported: DateTime.parse('${j['last_reported']}').toLocal(),
        lastPriceCents: (j['last_price_cents'] as num?)?.toInt(),
        mine: j['mine'] == true,
      );

  bool isFaded(DateTime now) => now.difference(lastReported) > reportFadeAfter;
  bool isExpired(DateTime now) => now.difference(lastReported) > reportDropAfter;
}

/// Wie sicher es den Artikel dort gibt.
enum WhereKind {
  /// Jemand hat „Gibt's hier“ gemeldet.
  reported,

  /// Ladentyp passt zur Küche, und der Name passt (oder die Küche braucht keinen Namen).
  likely,

  /// Ladentyp passt grob (z. B. türkischer Laden bei osteuropäischer Ware).
  maybe,
}

@immutable
class WhereResult {
  final Store store;
  final WhereKind kind;
  final ProductReport? report;
  final double distanceMeters;

  /// Umweg auf der Arbeitsroute (Zuhause → Laden → Arbeit minus direkter Weg), Luftlinie.
  final double? detourMeters;
  const WhereResult({required this.store, required this.kind, this.report, required this.distanceMeters, this.detourMeters});
}

/// Name, unter dem gemeldet und gesucht wird: Spezial- oder Grundartikel, sonst der Text.
String canonicalProduct(String text) {
  final t = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  return SpecialtyItem.find(t)?.name ?? Grundartikel.find(t)?.name ?? t;
}

/// Ergebnisliste für „Wo gibt es [query]?“.
List<WhereResult> rankWhereToBuy({
  required String query,
  required List<Store> stores,
  required List<ProductReport> reports,
  required UserLocation from,
  UserLocation? home,
  UserLocation? work,
  bool byRoute = false,
  DateTime? now,
  double maxMeters = whereMaxMeters,
  int limit = 30,
}) {
  final t = now ?? DateTime.now();
  final useRoute = byRoute && home != null && work != null;
  double dist(UserLocation a, Store s) => OptimizerService.haversineMeters(a.latitude, a.longitude, s.latitude, s.longitude);
  final direct = useRoute ? OptimizerService.haversineMeters(home.latitude, home.longitude, work.latitude, work.longitude) : 0.0;
  double? detour(Store s) => useRoute ? (dist(home, s) + dist(work, s) - direct).clamp(0, double.infinity).toDouble() : null;
  bool near(double d, double? u) => (u ?? d) <= maxMeters;

  final byId = {for (final s in stores) s.id: s};
  final out = <WhereResult>[];
  final seen = <String>{};

  for (final r in reports) {
    if (r.isExpired(t)) continue;
    final s = byId[r.storeId];
    if (s == null || !seen.add(s.id)) continue;
    final d = dist(from, s), u = detour(s);
    if (!near(d, u)) continue;
    out.add(WhereResult(store: s, kind: WhereKind.reported, report: r, distanceMeters: d, detourMeters: u));
  }

  final item = SpecialtyItem.find(query);
  if (item != null) {
    final k = item.kueche;
    for (final s in stores) {
      if (!k.sells(s) || seen.contains(s.id)) continue;
      final d = dist(from, s), u = detour(s);
      if (!near(d, u)) continue;
      // Gibt es für die Küche typische Namen, ist ein Laden ohne passenden Namen nur „vielleicht“.
      final kind = k.nameFits(s.name) || !k.hasNameHint ? WhereKind.likely : WhereKind.maybe;
      out.add(WhereResult(store: s, kind: kind, distanceMeters: d, detourMeters: u));
    }
  }

  out.sort((a, b) {
    final c = a.kind.index.compareTo(b.kind.index);
    if (c != 0) return c;
    return (a.detourMeters ?? a.distanceMeters).compareTo(b.detourMeters ?? b.distanceMeters);
  });
  return out.take(limit).toList();
}

/// "2,3 km" / "450 m".
String formatMeters(double m) {
  if (m < 1000) return '${(m / 10).round() * 10} m';
  final km = m / 1000;
  return '${km.toStringAsFixed(km < 10 ? 1 : 0).replaceAll('.', ',')} km';
}

/// "heute", "gestern", "vor 5 Tagen", "vor 3 Wochen", "vor 2 Monaten".
String formatAgo(DateTime when, DateTime now) {
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(when.year, when.month, when.day)).inDays;
  if (days <= 0) return 'heute';
  if (days == 1) return 'gestern';
  if (days < 14) return 'vor $days Tagen';
  if (days < 60) return 'vor ${days ~/ 7} Wochen';
  return 'vor ${days ~/ 30} Monaten';
}

/// Zugriff auf den Server. Austauschbar für Tests.
class ProductReportApi {
  const ProductReportApi();

  bool get available => !SupabaseService.isDemoMode && SupabaseService.isSignedIn;

  SupabaseClient get _c => SupabaseService.client ?? (throw const AccountException('Kein Server eingerichtet.'));

  Future<List<ProductReport>> forProduct(String product) => _guard(() async {
        final rows = await _c.rpc('reports_for_product', params: {'p_product': canonicalProduct(product)}) as List;
        return [for (final r in rows) ProductReport.fromJson((r as Map).cast<String, dynamic>())];
      });

  Future<List<ProductReport>> forStore(String storeId) => _guard(() async {
        final rows = await _c.rpc('reports_for_store', params: {'p_store_id': storeId}) as List;
        return [for (final r in rows) ProductReport.fromJson((r as Map).cast<String, dynamic>(), storeId: storeId)];
      });

  Future<void> report(String storeId, String product, {int? priceCents}) => _guard(() => _c.rpc('report_product',
      params: {'p_store_id': storeId, 'p_product': canonicalProduct(product), 'p_price_cents': priceCents}));

  Future<void> remove(String storeId, String product) =>
      _guard(() => _c.rpc('delete_report', params: {'p_store_id': storeId, 'p_product': product}));

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (e) {
      throw AccountException(describeReportError(e.message, e.code));
    } on AccountException {
      rethrow;
    } catch (e) {
      throw AccountException.network(e);
    }
  }
}

/// Fehler beim Melden auf Deutsch.
@visibleForTesting
String describeReportError(String message, String? code) {
  if (message.contains('too many reports')) return 'Du hast heute schon 30 Meldungen abgegeben. Morgen geht es weiter.';
  if (message.contains('not signed in') || code == '42501') return 'Bitte zuerst anmelden.';
  if (code == '23514') return 'Bitte einen Produktnamen (2–80 Zeichen) und einen Preis bis 1.000 € angeben.';
  if (code == 'PGRST202') return "„Gibt's hier“ ist auf dem Server noch nicht eingerichtet.";
  return 'Das hat nicht geklappt: $message';
}
