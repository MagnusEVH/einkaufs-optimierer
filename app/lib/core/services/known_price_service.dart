// app/lib/core/services/known_price_service.dart
//
// Regalpreise aus öffentlichen Händlermeldungen (assets/known_prices.json),
// einzeln an der Quelle geprüft. Gelten ab valid_from höchstens [maxAge],
// danach zählen sie nur noch als Schätzwert.

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../models/store.dart';

class KnownPrice {
  final String productId;
  final SupermarketChain chain;
  final int priceCents;
  final DateTime validFrom;
  final String sourceUrl;
  const KnownPrice(this.productId, this.chain, this.priceCents, this.validFrom, this.sourceUrl);

  bool isCurrent(DateTime now) => !validFrom.isAfter(now) && now.difference(validFrom) <= KnownPriceService.maxAge;
}

class KnownPriceService {
  static const maxAge = Duration(days: 180);
  static const asset = 'assets/known_prices.json';

  static Map<String, KnownPrice> _byKey = {};

  static KnownPrice? of(String productId, SupermarketChain chain) => _byKey['$productId|${chain.name}'];

  @visibleForTesting
  static void setForTest(Iterable<KnownPrice> prices) => _set(prices);

  static void _set(Iterable<KnownPrice> prices) => _byKey = {for (final p in prices) '${p.productId}|${p.chain.name}': p};

  static List<KnownPrice> parse(String text) {
    final data = json.decode(text) as Map<String, dynamic>;
    final sources = (data['sources'] as List).cast<String>();
    return [
      for (final p in (data['prices'] as List).cast<Map<String, dynamic>>())
        if (SupermarketChain.values.where((c) => c.name == p['chain']).firstOrNull case final chain?)
          KnownPrice(p['product_id'] as String, chain, p['price_cents'] as int, DateTime.parse(p['valid_from'] as String),
              sources[p['source'] as int]),
    ];
  }

  static Future<void> load() async {
    try {
      _set(parse(await rootBundle.loadString(asset)));
    } catch (e) {
      debugPrint('Händlermeldungen nicht geladen: $e');
    }
  }
}
