// app/lib/core/services/leaflet_price_service.dart
//
// Prospektpreise für den Optimierer: Kettenangebote (PrijsProfeet), die sicher
// zu einem Katalogprodukt gehören (gleiche Strenge wie bei Open Prices, siehe
// price_match.dart). Bedingungen von PrijsProfeet: sichtbarer Link überall, wo
// die Daten erscheinen, und höchstens 24 Stunden zwischenspeichern.

import 'package:flutter/foundation.dart';
import '../models/product.dart';
import '../models/store.dart';
import 'chain_offer_service.dart';
import 'preferences_storage.dart';
import 'price_match.dart';

class LeafletPrice {
  final int cents;
  final DateTime? from;
  final DateTime until;
  const LeafletPrice(this.cents, this.from, this.until);

  bool isCurrent(DateTime now) {
    final day = DateTime(now.year, now.month, now.day);
    return (from == null || !from!.isAfter(day)) && !until.isBefore(day);
  }
}

class LeafletPriceService {
  static const maxAge = Duration(hours: 24);
  static const _cacheKey = 'leaflet-prices';

  /// Zugriff auf den Server. Austauschbar für Tests.
  static ChainOfferApi api = const ChainOfferApi();

  /// Abstand zwischen zwei Abrufversuchen, wenn die Daten zu alt sind.
  static const retryAfter = Duration(hours: 1);

  /// Letzter Abrufversuch beim Server, auch ein gescheiterter.
  static DateTime? _triedAt;
  static Future<void>? _loading;

  /// PrijsProfeet-Kennung → Kette der App. `netto_de` fehlt mit Absicht: das ist
  /// Netto (Nord), nicht Netto Marken-Discount.
  static const chains = {'aldi_sued': SupermarketChain.aldi_sued, 'aldi_nord': SupermarketChain.aldi_nord};

  static Map<String, List<LeafletPrice>> _byKey = {};
  static DateTime? _fetchedAt;

  /// Günstigster Prospektpreis, der am Tag [shopAt] gilt (ohne Angabe heute);
  /// null, wenn der Abruf [now] mehr als 24 Stunden her ist.
  static LeafletPrice? of(String productId, SupermarketChain chain, DateTime now, {DateTime? shopAt}) {
    if (!_fresh(_fetchedAt, now)) return null;
    LeafletPrice? best;
    for (final p in _byKey['$productId|${chain.name}'] ?? const <LeafletPrice>[]) {
      if (p.isCurrent(shopAt ?? now) && (best == null || p.cents < best.cents)) best = p;
    }
    return best;
  }

  static bool _fresh(DateTime? at, DateTime now) => at != null && now.difference(at).abs() < maxAge;

  /// Nur sichere Treffer mit Preis und Enddatum.
  static Map<String, List<LeafletPrice>> match(Iterable<ChainOffer> offers) {
    final out = <String, List<LeafletPrice>>{};
    for (final o in offers) {
      final chain = chains[o.retailer], cents = o.priceCents, until = o.validUntil;
      if (chain == null || cents == null || cents <= 0 || until == null) continue;
      final Product? p = matchProduct(name: o.name, brand: o.brand, quantity: o.quantity);
      if (p == null) continue;
      out.putIfAbsent('${p.id}|${chain.name}', () => []).add(LeafletPrice(cents, o.validFrom, until));
    }
    return out;
  }

  @visibleForTesting
  static void setForTest(Map<String, List<LeafletPrice>> data, DateTime? fetchedAt) {
    _byKey = data;
    _fetchedAt = fetchedAt;
    _triedAt = null;
    _loading = null;
  }

  /// Bleibt die App länger offen, laufen die 24 Stunden ab: dann neu laden,
  /// höchstens ein Versuch je [retryAfter]. Läuft schon einer, darauf warten.
  static Future<void> refreshIfStale({DateTime? now}) {
    if (_loading case final running?) return running;
    final t = now ?? DateTime.now(), tried = _triedAt;
    if (_fresh(_fetchedAt, t) || (tried != null && t.difference(tried).abs() < retryAfter)) return Future.value();
    return load(now: t);
  }

  /// Nach dem Katalog laden. Höchstens ein Abruf je Tagesstand: Solange der
  /// gespeicherte Stand keine 24 Stunden alt ist, bleibt der Server unbehelligt.
  static Future<void> load({DateTime? now}) => _loading ??= _load(now ?? DateTime.now()).whenComplete(() => _loading = null);

  static Future<void> _load(DateTime t) async {
    if (!api.available) return;
    try {
      final stamp = matchStamp();
      final saved = await PreferencesStorage.loadJson(_cacheKey);
      if (saved is Map) {
        final at = DateTime.tryParse('${saved['at']}');
        if (saved['stamp'] == stamp && _fresh(at, t)) {
          _byKey = _decode(saved['p'] as Map);
          _fetchedAt = at;
          return;
        }
        await PreferencesStorage.remove(_cacheKey);
      }
      _triedAt = t;
      final offers = await api.load(retailers: chains.keys.toList());
      if (offers.isEmpty) return;
      _byKey = match(offers);
      // Die 24 Stunden zählen ab dem Abruf durch den Server.
      _fetchedAt = offers.map((o) => o.fetchedAt).whereType<DateTime>().fold<DateTime>(t, (a, b) => b.isBefore(a) ? b : a);
      await PreferencesStorage.saveJson(_cacheKey, {'at': _fetchedAt!.toIso8601String(), 'stamp': stamp, 'p': _encode(_byKey)});
      debugPrint('Prospektpreise: ${_byKey.length} sichere Zuordnungen');
    } catch (e) {
      debugPrint('Prospektpreise nicht geladen: $e');
    }
  }

  static Map<String, dynamic> _encode(Map<String, List<LeafletPrice>> m) => {
        for (final e in m.entries)
          e.key: [for (final p in e.value) [p.cents, p.from?.toIso8601String(), p.until.toIso8601String()]],
      };

  static Map<String, List<LeafletPrice>> _decode(Map m) => {
        for (final e in m.entries)
          e.key as String: [
            for (final p in e.value as List)
              LeafletPrice(p[0] as int, p[1] == null ? null : DateTime.parse(p[1] as String), DateTime.parse(p[2] as String)),
          ],
      };
}
