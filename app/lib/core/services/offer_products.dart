// app/lib/core/services/offer_products.dart
//
// Produktauswahl Schritt 5, Teil A (Freigabe Magnus 12.12.): Übernommene
// Wochenangebote, die keinem Katalogprodukt zugeordnet sind, erweitern
// "Anpassen" um weitere Marken und Sorten (z. B. Schokolade → Ritter Sport).
//
// Jedes solche Angebot wird zu einem Produkt mit der ID "offer:<Angebots-ID>"
// und dem Angebotspreis als einzigem Preis. Es gehört zur Warengruppe, deren
// Regel auf den Titel passt. Solche Produkte gibt es nur, solange das Angebot
// gilt; die ID wird nie auf dem Server gespeichert.

import 'package:flutter/foundation.dart';

import '../models/loyalty_wallet.dart';
import '../models/product.dart';
import 'brand_directory.dart';
import 'catalog_service.dart';
import 'item_groups.dart';
import 'offer_quantity.dart';
import 'wallet_service.dart';

class OfferProducts {
  static const prefix = 'offer:';

  static bool isOffer(Product p) => p.id.startsWith(prefix);

  /// Für Tests: statt der Wochenangebote aus dem WalletService.
  @visibleForTesting
  static List<WeeklyOffer>? testOffers;

  static Map<String, List<Product>>? _cache;
  static Object? _cacheKey;

  /// Gültige übernommene Angebote ohne Katalog-Zuordnung, die zu [g] passen.
  static List<Product> forGroup(ItemGroup g, {DateTime? now}) {
    final t = now ?? DateTime.now();
    final injected = testOffers;
    if (injected != null) return _build(injected, t)[g.name] ?? const [];
    final key = (WalletService.offersRevision.value, WalletService.weeklyOffers.length,
        DateTime(t.year, t.month, t.day), CatalogService.products.length);
    if (_cache == null || _cacheKey != key) {
      _cacheKey = key;
      _cache = _build(WalletService.weeklyOffers, t);
    }
    return _cache![g.name] ?? const [];
  }

  /// Für Tests: Angebote direkt nach Warengruppe ordnen.
  static Map<String, List<Product>> build(Iterable<WeeklyOffer> offers, DateTime now) => _build(offers, now);

  static Map<String, List<Product>> _build(Iterable<WeeklyOffer> offers, DateTime now) {
    final out = <String, List<Product>>{};
    final brands = _knownBrands();
    final seen = <String>{};
    for (final o in offers) {
      if (o.productId != null || !o.isValidAt(now) || o.discountPriceCents <= 0) continue;
      final title = o.productName.trim().isNotEmpty ? o.productName.trim() : o.title.trim();
      if (title.isEmpty) continue;
      final group = ItemGroups.groupNameForText(title);
      if (group == null) continue;
      // Dasselbe Angebot zweimal übernommen: nur einmal
      if (!seen.add('${o.chain.name}|${title.toLowerCase()}|${o.discountPriceCents}')) continue;
      final size = _size(title);
      // Sonst aus der Angabe: 0,99 € "je 100 g" gelten für 100 g, nicht für eine Packung
      final info = size == null ? _infoSize(o) : null;
      out.putIfAbsent(group, () => []).add(Product(
            id: '$prefix${o.id}',
            gtinBarcode: '',
            name: size == null ? title : title.replaceFirst(size.$3, '').replaceAll(RegExp(r'\s+'), ' ').trim(),
            brand: brandOf(title, brands),
            quantityAmount: size?.$1 ?? info?.$1 ?? 0,
            quantityUnit: size?.$2 ?? info?.$2 ?? 'piece',
            prices: {o.chain.name: o.discountPriceCents},
          ));
    }
    return out;
  }

  /// Marken aus Katalog und Markenliste, längste zuerst ("Ritter Sport" vor "Ritter").
  static List<String> _knownBrands() {
    final set = <String>{...BrandDirectory.all};
    for (final p in CatalogService.products) {
      final b = p.brand?.trim() ?? '';
      if (b.isNotEmpty && b != 'Eigenmarke' && !p.isPrivateLabel) set.add(b);
    }
    return set.toList()..sort((a, b) => b.length.compareTo(a.length));
  }

  /// Marke im Angebotstitel: bekannte Marke, sonst das erste Wort.
  static String brandOf(String title, List<String> known) {
    final lower = title.toLowerCase();
    for (final b in known) {
      if (RegExp('(^|\\s)${RegExp.escape(b.toLowerCase())}(?=\\s|\$)').hasMatch(lower)) return b;
    }
    final first = title.split(RegExp(r'\s+')).first.replaceAll(RegExp(r'[^\wÄÖÜäöüß&-]'), '');
    if (first.isEmpty) return 'Eigenmarke';
    // "RITTER" → "Ritter"
    return first.length > 1 && first == first.toUpperCase()
        ? first[0] + first.substring(1).toLowerCase()
        : first;
  }

  /// Größe aus der Angabe des Angebots, nur wenn sie eindeutig ist.
  static (double, String)? _infoSize(WeeklyOffer o) {
    final amounts = offerAmounts(o.unitInfo, o.discountPriceCents).amounts;
    if (amounts.length != 1 || amounts.single.min != amounts.single.max) return null;
    final a = amounts.single;
    if (a.min >= 1000) return (a.min / 1000, a.base == 'g' ? 'kg' : 'l');
    return (a.min, a.base);
  }

  /// Größe im Titel: (Menge, Einheit, gefundener Text), z. B. "100g".
  static (double, String, String)? _size(String title) {
    final m = RegExp(r'(\d+(?:[.,]\d+)?)\s*(kg|g|ml|l|Stück|St\.)(?=\s|$|[,)])', caseSensitive: false).firstMatch(title);
    if (m == null) return null;
    final amount = double.tryParse(m.group(1)!.replaceAll(',', '.'));
    if (amount == null) return null;
    final unit = switch (m.group(2)!.toLowerCase()) {
      'stück' || 'st.' => 'piece',
      final u => u,
    };
    return (amount, unit, m.group(0)!);
  }
}
