// app/lib/core/services/offer_watch_service.dart
//
// Angebotsmelder: gemerkte Produkte (Marke + Produkt + PLZ) und die Angebote
// dazu. Gesucht und täglich abgeglichen wird in der Supabase-Funktion
// "angebotsmelder" (Quelle: marktguru, inoffiziell). Die App liest nur die
// Tabellen offer_watches, offer_hits und offer_price_history (RLS: nur eigene).

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';

/// Ein gemerktes Produkt. [product] '*' = alles, dessen Marke [brand] enthält.
@immutable
class OfferWatch {
  final String id;
  final String brand;
  final String product;
  final String zip;
  final DateTime seenAt;
  const OfferWatch({required this.id, required this.brand, required this.product, required this.zip, required this.seenAt});

  bool get anyProduct => product == '*';
  String get label => anyProduct ? 'Alles von „$brand“' : '$brand · $product';

  /// Gehört [h] zu diesem gemerkten Produkt? (wie die RLS-Regel auf dem Server)
  bool matches(OfferHit h) =>
      h.zip == zip &&
      (anyProduct ? h.brand.toLowerCase().contains(brand.toLowerCase()) : h.brand == brand && h.product == product);

  factory OfferWatch.fromJson(Map<String, dynamic> j) => OfferWatch(
        id: j['id'] as String,
        brand: j['brand'] as String,
        product: j['product'] as String,
        zip: j['zip'] as String,
        seenAt: DateTime.tryParse('${j['seen_at']}') ?? DateTime.now(),
      );
}

/// Ein Angebot einer Kette, gültig von bis.
@immutable
class OfferHit {
  final int offerId;
  final String brand;
  final String product;
  final String zip;
  final String chain;
  final String? chainName;
  final int? priceCents;
  final int? oldPriceCents;
  final String? description;
  final DateTime? validFrom;
  final DateTime? validTo;
  final DateTime? foundAt;
  const OfferHit({
    required this.offerId,
    required this.brand,
    required this.product,
    required this.zip,
    required this.chain,
    this.chainName,
    this.priceCents,
    this.oldPriceCents,
    this.description,
    this.validFrom,
    this.validTo,
    this.foundAt,
  });

  String get chainLabel => (chainName?.trim().isNotEmpty ?? false) ? chainName!.trim() : chain;

  /// "versch. Sorten" o. ä.: Die Sorte steht nicht im Angebot.
  bool get mixedVariants => RegExp(r'versch\.?\s*Sorten|verschiedene Sorten', caseSensitive: false).hasMatch(description ?? '');

  static DateTime _today(DateTime now) => DateTime(now.year, now.month, now.day);

  /// Läuft heute (oder ohne Datum).
  bool isCurrent(DateTime now) {
    final t = _today(now);
    return (validFrom == null || !validFrom!.isAfter(t)) && (validTo == null || !validTo!.isBefore(t));
  }

  /// Beginnt erst später.
  bool isUpcoming(DateTime now) => validFrom != null && validFrom!.isAfter(_today(now));

  factory OfferHit.fromJson(Map<String, dynamic> j) {
    DateTime? d(Object? v) => v == null ? null : DateTime.tryParse('$v');
    return OfferHit(
      offerId: (j['offer_id'] as num).toInt(),
      brand: j['brand'] as String,
      product: j['product'] as String,
      zip: j['zip'] as String,
      chain: j['chain'] as String,
      chainName: j['chain_name'] as String?,
      priceCents: (j['price_cents'] as num?)?.toInt(),
      oldPriceCents: (j['old_price_cents'] as num?)?.toInt(),
      description: j['description'] as String?,
      validFrom: d(j['valid_from']),
      validTo: d(j['valid_to']),
      foundAt: d(j['found_at']),
    );
  }
}

/// Preisverlauf eines gemerkten Produkts: Wie günstig war es früher?
/// Vergleicht die laufenden Angebote mit allen früheren aus dem Verlauf.
@immutable
class PriceTrend {
  /// Günstigstes frühere Angebot (vor den laufenden), null = keins bekannt.
  final OfferHit? previousLow;

  /// Seit wann es Verlaufsdaten gibt.
  final DateTime? since;

  /// Günstigster laufender Preis.
  final int? currentCents;

  const PriceTrend({this.previousLow, this.since, this.currentCents});

  /// Mindestens so lange muss der Verlauf reichen, damit "so günstig wie lange
  /// nicht" etwas aussagt.
  static const minWeeks = 4;

  static PriceTrend of(List<OfferHit> history, List<OfferHit> current, DateTime now) {
    final currentIds = {for (final h in current) h.offerId};
    final past = history.where((h) => !currentIds.contains(h.offerId) && h.priceCents != null && !h.isCurrent(now) && !h.isUpcoming(now)).toList();
    DateTime? since;
    for (final h in history) {
      final d = h.validFrom ?? h.foundAt;
      if (d != null && (since == null || d.isBefore(since))) since = d;
    }
    OfferHit? low;
    for (final h in past) {
      if (low == null || h.priceCents! < low.priceCents!) low = h;
    }
    final prices = [for (final h in current) if (h.priceCents != null) h.priceCents!];
    return PriceTrend(
      previousLow: low,
      since: since,
      currentCents: prices.isEmpty ? null : prices.reduce((a, b) => a < b ? a : b),
    );
  }

  /// Wochen mit Verlaufsdaten bis [now].
  int weeks(DateTime now) => since == null ? 0 : now.difference(since!).inDays ~/ 7;

  /// Laufendes Angebot ist mindestens so günstig wie alles davor, und der
  /// Verlauf reicht lang genug zurück.
  bool isBestFor(DateTime now) =>
      currentCents != null && weeks(now) >= minWeeks && (previousLow == null || currentCents! <= previousLow!.priceCents!);
}

/// Suchergebnis: Marke + Produkt mit den Angeboten dazu (günstigstes zuerst).
@immutable
class OfferGroup {
  final String brand;
  final String product;
  final List<OfferHit> offers;
  const OfferGroup({required this.brand, required this.product, required this.offers});

  factory OfferGroup.fromJson(Map<String, dynamic> j, String zip) => OfferGroup(
        brand: j['brand'] as String,
        product: j['product'] as String,
        offers: [
          for (final o in (j['offers'] as List? ?? const []))
            OfferHit.fromJson({...(o as Map).cast<String, dynamic>(), 'zip': zip}),
        ],
      );
}

/// Zugriff auf den Server. Austauschbar für Tests.
class OfferWatchApi {
  const OfferWatchApi();

  static const _zipKey = 'offer_zip_v1';

  bool get available => !SupabaseService.isDemoMode && SupabaseService.isSignedIn;

  Future<String?> savedZip() async => (await SharedPreferences.getInstance()).getString(_zipKey);
  Future<void> saveZip(String zip) async => (await SharedPreferences.getInstance()).setString(_zipKey, zip);

  SupabaseClient get _c => SupabaseService.client ?? (throw const AccountException('Kein Server eingerichtet.'));

  Future<List<OfferWatch>> watches() => _guard(() async {
        final rows = await _c.from('offer_watches').select().order('created_at');
        return [for (final r in rows) OfferWatch.fromJson(r)];
      });

  /// Angebote zu den gemerkten Produkten, die noch laufen oder kommen.
  Future<List<OfferHit>> hits() => _guard(() async {
        final now = DateTime.now();
        final today = '${now.year}-${'${now.month}'.padLeft(2, '0')}-${'${now.day}'.padLeft(2, '0')}';
        final rows = await _c.from('offer_hits').select().or('valid_to.is.null,valid_to.gte.$today').order('price_cents');
        return [for (final r in rows) OfferHit.fromJson(r)];
      });

  /// Preisverlauf der gemerkten Produkte (letzte 2 Jahre). Fehlt die Tabelle
  /// auf dem Server noch (Migration nicht eingespielt), gibt es einfach keinen.
  Future<List<OfferHit>> history() async {
    try {
      final rows = await _c.from('offer_price_history').select().order('valid_from');
      return [for (final r in rows) OfferHit.fromJson(r)];
    } catch (_) {
      return const [];
    }
  }

  Future<List<OfferGroup>> search(String query, String zip) => _guard(() async {
        try {
          final r = await _c.functions.invoke('angebotsmelder', body: {'mode': 'search', 'q': query, 'zip': zip});
          final data = (r.data as Map?)?.cast<String, dynamic>() ?? const {};
          return [for (final g in (data['groups'] as List? ?? const [])) OfferGroup.fromJson((g as Map).cast(), zip)];
        } on FunctionException catch (e) {
          throw AccountException(describeOfferError(e.status, '${e.details}'));
        }
      });

  Future<void> add(String brand, String product, String zip) => _guard(
      () => _c.from('offer_watches').insert({'brand': brand, 'product': product, 'zip': zip}));

  Future<void> remove(String id) => _guard(() => _c.from('offer_watches').delete().eq('id', id));

  /// Alles angesehen: Treffer gelten nicht mehr als neu.
  Future<void> markSeen() =>
      _guard(() => _c.from('offer_watches').update({'seen_at': DateTime.now().toUtc().toIso8601String()}).gte('created_at', '2000-01-01'));

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (e) {
      if (e.message.contains('too many watches')) {
        throw const AccountException('Du hast schon 30 Produkte gemerkt. Lösch vorher eins.');
      }
      if (e.code == '23505') throw const AccountException('Das hast du schon gemerkt.');
      throw AccountException('Das hat nicht geklappt: ${e.message}');
    } on AccountException {
      rethrow;
    } catch (e) {
      throw AccountException.network(e);
    }
  }
}

/// Fehler der Funktion auf Deutsch.
@visibleForTesting
String describeOfferError(int status, String details) {
  if (status == 0) return 'Keine Verbindung. Bitte später noch einmal.';
  if (status == 401) return 'Bitte zuerst anmelden.';
  if (status == 429) return 'Zu viele Suchen in kurzer Zeit. Bitte in einer Stunde noch einmal.';
  if (status == 400) return 'Bitte eine gültige PLZ (5 Ziffern) und mindestens 2 Buchstaben eingeben.';
  if (status == 404) return 'Der Angebotsmelder ist auf dem Server noch nicht eingerichtet.';
  return 'Die Angebotssuche klappt gerade nicht. Bitte später noch einmal.';
}
