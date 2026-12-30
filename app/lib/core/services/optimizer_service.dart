// app/lib/core/services/optimizer_service.dart

import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'store_directory.dart';
import '../models/item_amount.dart';
import '../models/list_item.dart';
import '../models/optimization_result.dart';
import '../models/price_info.dart';
import '../models/product.dart';
import '../models/store.dart';
import '../models/user_preferences.dart';
import 'catalog_service.dart';
import 'chain_offer_service.dart';
import 'grundartikel.dart';
import 'item_icons.dart';
import 'known_price_service.dart';
import 'leaflet_price_service.dart';
import 'location_service.dart';
import 'my_stores_service.dart';
import 'observed_price_service.dart';
import 'community_price_service.dart';
import 'open_price_service.dart';
import 'opening_hours.dart';
import 'supabase_service.dart';
import 'wallet_service.dart';

/// Entfernung in Metern zwischen zwei Punkten.
typedef DistanceFn = double Function(double lat1, double lon1, double lat2, double lon2);

/// Rahmen einer Einkaufsfahrt: von [start] über die Märkte nach [end].
///
/// Gezählt wird der **Umweg**: Start → Stopps → Ziel minus direkter Weg
/// Start → Ziel. Bei Start = Ziel (normaler Einkauf ab Standort) ist der
/// direkte Weg 0 und es bleibt das bekannte Hin-und-zurück.
class TripFrame {
  final UserLocation start;
  final UserLocation end;

  /// Straßenentfernung (z. B. aus der OpenRouteService-Matrix). Fehlt ein
  /// Wert oder die ganze Funktion, gilt Luftlinie × [estimateFactor].
  final double? Function(double lat1, double lon1, double lat2, double lon2)? roadDistance;

  /// Aufschlag auf die Luftlinie, wenn keine Straßenentfernung bekannt ist.
  final double estimateFactor;

  /// Abfahrt: Märkte, die laut Öffnungszeiten dann zu sind, fallen raus.
  /// Angebote und Prospekte zählen nur, wenn sie dann gelten.
  final DateTime? departure;

  const TripFrame({
    required this.start,
    required this.end,
    this.roadDistance,
    this.estimateFactor = 1.0,
    this.departure,
  });

  /// Einkauf ab Standort und zurück (bisheriges Verhalten, Luftlinie).
  factory TripFrame.roundTrip(UserLocation at) => TripFrame(start: at, end: at);

  /// Weg zwischen zwei Orten; ohne Straßendaten geschätzt (Luftlinie × 1,3).
  factory TripFrame.commute(
    UserLocation from,
    UserLocation to, {
    double? Function(double lat1, double lon1, double lat2, double lon2)? roadDistance,
    DateTime? departure,
  }) =>
      TripFrame(start: from, end: to, roadDistance: roadDistance, estimateFactor: 1.3, departure: departure);

  bool get isRoundTrip => start.latitude == end.latitude && start.longitude == end.longitude;

  /// Mindestens ein Abschnitt wurde geschätzt statt über Straßen berechnet.
  bool get usesEstimate => roadDistance == null;

  /// Wurde für diese Route mindestens eine Strecke geschätzt?
  bool anyEstimated(List<Store> route) {
    final road = roadDistance;
    if (road == null) return true;
    final pts = [
      (start.latitude, start.longitude),
      for (final s in route) (s.latitude, s.longitude),
      (end.latitude, end.longitude),
    ];
    for (var i = 1; i < pts.length; i++) {
      if (road(pts[i - 1].$1, pts[i - 1].$2, pts[i].$1, pts[i].$2) == null) return true;
    }
    return !isRoundTrip && road(start.latitude, start.longitude, end.latitude, end.longitude) == null;
  }

  double dist(double lat1, double lon1, double lat2, double lon2) {
    final road = roadDistance?.call(lat1, lon1, lat2, lon2);
    return road ?? OptimizerService.haversineMeters(lat1, lon1, lat2, lon2) * estimateFactor;
  }

  double get directMeters => isRoundTrip ? 0 : dist(start.latitude, start.longitude, end.latitude, end.longitude);

  /// Umweg über einen einzelnen Markt (Luftlinie, für die Vorauswahl).
  double crowDetour(Store s) {
    double h(double a, double b, double c, double d) => OptimizerService.haversineMeters(a, b, c, d);
    return h(start.latitude, start.longitude, s.latitude, s.longitude) +
        h(s.latitude, s.longitude, end.latitude, end.longitude) -
        (isRoundTrip ? 0 : h(start.latitude, start.longitude, end.latitude, end.longitude));
  }
}

/// Lokale Einkaufs-Optimierung.
///
/// Grundsätze (siehe Review 2026-11-22):
/// * Eine Kette ohne Preis für ein Produkt bietet es nicht an. Es gibt keine
///   Pauschalpreise; Artikel ohne Preis landen in [OptimizationResult.unpricedItems].
/// * Filialen kommen aus demselben Datensatz wie die Karte und werden nach
///   Umkreis um den echten Standort und nach bevorzugten Ketten gefiltert.
/// * Fahrtkosten gelten für jede Route ab dem Standort. Nur der Fußweg
///   zwischen zwei Nachbarmärkten (≤ [walkableMeters]) ist kostenfrei.
/// * Ersparnis = bester einzelner erreichbarer Markt minus Route, jeweils
///   inklusive Fahrtkosten.
/// * Nur echte Preise begründen etwas ([PriceInfo.isReal]). Ein Artikel zählt
///   für die Ersparnis und für einen weiteren Stopp nur, wenn sein Preis in
///   beiden verglichenen Märkten echt ist; sonst gilt der Unterschied als 0.
///   Bei der Wahl des Markts zählt ein Schätzwert so viel wie der Median der
///   echten Preise dieses Artikels, also weder günstig noch teuer. Kennt die App
///   gar keinen echten Preis, entscheiden Abdeckung und Weg.
class OptimizerService {
  /// Abstand, bis zu dem zwei Märkte zu Fuß verbunden werden (Auto bleibt stehen).
  static const double walkableMeters = 800;

  /// Mindest-Nettovorteil, ab dem ein zweiter Stopp empfohlen wird.
  static const int minMultiStopBenefitCents = 50;

  /// Bonus für die bevorzugte Kette einer Kategorie bei der Artikel-Zuteilung.
  /// Beeinflusst nur die Zuteilung, nie die ausgewiesenen Preise.
  static const int categoryPreferenceBonusCents = 50;

  static Future<OptimizationResult> optimizeShoppingList({
    required UserLocation userLocation,
    required List<ShoppingListItem> items,
    required UserPreferences preferences,
    List<Store>? availableStores,
    Store? anchorStore,
    List<Store>? fixedRoute,
    Set<String>? excludedStoreIds,
    DateTime? now,
    TripFrame? frame,
  }) async {
    if (items.isEmpty) {
      throw Exception('Einkaufsliste ist leer.');
    }
    final openItems = items.where((it) => !it.isChecked).toList();
    if (openItems.isEmpty) {
      throw Exception('Alle Artikel sind bereits abgehakt.');
    }

    // Try Remote Edge Function if Supabase is active (nur ohne eigene Marktwahl)
    if (fixedRoute == null && frame == null && SupabaseService.legacyBackend && SupabaseService.client != null) {
      try {
        final payload = {
          'user_location': {
            'latitude': userLocation.latitude,
            'longitude': userLocation.longitude,
          },
          'items': openItems.map((it) => {
            'raw_text': it.rawText,
            'matched_product_id': it.matchedProduct?.id,
            'quantity': it.quantity,
          }).toList(),
          'preferences': preferences.toJson(),
        };

        final response = await SupabaseService.client!.functions.invoke(
          'optimize-route',
          body: payload,
        );

        if (response.status == 200 && response.data != null) {
          final data = response.data is String ? json.decode(response.data as String) : response.data;
          return OptimizationResult.fromJson(data as Map<String, dynamic>);
        }
      } catch (e) {
        debugPrint('Remote optimizer failed: $e. Falling back to local optimization engine.');
      }
    }

    // Läden kommen kachelweise: Umkreis um den Startpunkt sicher laden.
    if (availableStores == null) {
      await StoreDirectory.ensureAround(userLocation.latitude, userLocation.longitude, nearbyRadiusKm(preferences));
    }
    return runLocal(
      userLocation: userLocation,
      items: openItems,
      preferences: preferences,
      stores: availableStores ?? StoreDirectory.all,
      anchorStore: anchorStore,
      fixedRoute: fixedRoute,
      excludedStoreIds: excludedStoreIds ?? MyStoresService.disabledStoreIds,
      now: now ?? DateTime.now(),
      frame: frame,
    );
  }

  /// Umkreis, für den Läden geladen werden: Suchradius plus Rand, mindestens 10 km.
  static double nearbyRadiusKm(UserPreferences preferences) =>
      max(10.0, preferences.searchRadiusMeters / 1000 + 5);

  // --- LOCAL OPTIMIZATION ENGINE ---

  static double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371000.0;
    final dLat = (lat2 - lat1) * (pi / 180.0);
    final dLon = (lon2 - lon1) * (pi / 180.0);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * (pi / 180.0)) * cos(lat2 * (pi / 180.0)) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return r * c;
  }

  /// Kurzform von [priceOf]: nur der Betrag.
  static int? unitPrice(Product? prod, SupermarketChain chain, DateTime now) => priceOf(prod, chain, now)?.cents;

  /// Stückpreis samt Herkunft, oder null, wenn die Kette keinen Preis dafür hat.
  ///
  /// Regalpreis: eigener Bon > Gemeinschaft > Open Prices > Händlermeldung >
  /// Schätzwert; eine neuere Händlermeldung schlägt alle drei davor.
  /// Angebote und Prospekte (nur sicher zugeordnet und im Zeitraum) gelten, wenn
  /// sie günstiger sind als ein echter Regalpreis. Einen Schätzwert ersetzen sie
  /// immer. [shopAt]: Zeitpunkt des Einkaufs, für den die Angebote gelten müssen
  /// (ohne Angabe jetzt). Wie frisch die Daten sind, misst immer [now].
  static PriceInfo? priceOf(Product? prod, SupermarketChain chain, DateTime now, {DateTime? shopAt}) {
    if (prod == null) return null;
    var price = _shelfPrice(prod, chain, now) ?? _estimate(prod, chain, now);
    void consider(PriceInfo offer) {
      final p = price;
      if (offer.cents > 0 && (p == null || !p.isReal || offer.cents < p.cents)) price = offer;
    }

    for (final o in WalletService.weeklyOffers) {
      if (o.chain != chain || o.productId != prod.id || !o.isValidAt(shopAt ?? now)) continue;
      consider(PriceInfo(o.discountPriceCents, PriceOrigin.offer, validUntil: o.validTo));
    }
    final leaflet = LeafletPriceService.of(prod.id, chain, now, shopAt: shopAt);
    if (leaflet != null) {
      consider(PriceInfo(leaflet.cents, PriceOrigin.leaflet, validUntil: leaflet.until, sourceUrl: ChainOffer.attributionUrl));
    }
    return price;
  }

  /// Echter Regalpreis dieser Kette ohne Angebote, sonst null.
  static PriceInfo? _shelfPrice(Product prod, SupermarketChain chain, DateTime now) {
    final known = KnownPriceService.of(prod.id, chain);
    final notice = known != null && known.isCurrent(now)
        ? PriceInfo(known.priceCents, PriceOrigin.notice, date: known.validFrom, sourceUrl: known.sourceUrl)
        : null;
    PriceInfo newer(PriceInfo p) =>
        notice != null && p.date != null && notice.date!.isAfter(p.date!) ? notice : p;

    final bon = ObservedPriceService.latest(prod.id, chain, now);
    if (bon != null) return newer(PriceInfo(bon.priceCents, PriceOrigin.receipt, date: bon.date));
    final community = CommunityPriceService.of(prod.id, chain);
    if (community != null) return newer(PriceInfo(community.medianCents, PriceOrigin.community, date: community.lastSeen));
    final open = _openPrice(prod, chain, now);
    return open == null ? notice : newer(open);
  }

  static PriceInfo? _openPrice(Product prod, SupermarketChain chain, DateTime now) {
    final open = OpenPriceService.of(prod.id, chain);
    if (open == null || now.difference(open.lastSeen) > OpenPriceService.maxAge) return null;
    return PriceInfo(open.medianCents, PriceOrigin.openPrices, date: open.lastSeen);
  }

  /// Schätzwert: abgelaufene Händlermeldung dieser Kette, sonst Median der
  /// echten Preise anderer Ketten (Händlermeldung, Open Prices), sonst der
  /// Katalogwert. Führt die Kette den Artikel laut Katalog nicht: null.
  static PriceInfo? _estimate(Product prod, SupermarketChain chain, DateTime now) {
    final old = KnownPriceService.of(prod.id, chain);
    if (old != null && !old.validFrom.isAfter(now)) return PriceInfo.estimate(old.priceCents);
    final catalog = prod.getPriceForChain(chain.name);
    if (catalog == null) return null;
    final others = <int>[];
    for (final c in SupermarketChain.pricedChains) {
      if (c == chain) continue;
      final known = KnownPriceService.of(prod.id, c);
      final open = _openPrice(prod, c, now);
      if (known != null && known.isCurrent(now) && (open == null || known.validFrom.isAfter(open.date!))) {
        others.add(known.priceCents);
      } else if (open != null) {
        others.add(open.cents);
      }
    }
    return PriceInfo.estimate(others.isEmpty ? catalog : median(others));
  }

  /// Filialen, die für die Optimierung in Frage kommen.
  static List<Store> candidateStores({
    required UserLocation userLocation,
    required UserPreferences preferences,
    required List<Store> stores,
    Store? anchorStore,
    Set<String> excludedStoreIds = const {},
    TripFrame? frame,
  }) {
    final allowed = preferences.preferredChains.map((c) => c.toLowerCase()).toSet();
    final commute = frame != null && !frame.isRoundTrip;
    final departure = frame?.departure;
    final result = stores.where((s) {
      if (excludedStoreIds.contains(s.id)) return false;
      // Ketten ohne Preise (EDEKA, Asia-Märkte … aus OSM) kann die Planung nicht vergleichen.
      if (!s.chain.hasPrices) return false;
      if (allowed.isNotEmpty && !allowed.contains(s.chain.name)) return false;
      // Laut Öffnungszeiten zu: raus. Unbekannte Öffnungszeiten bleiben drin.
      if (departure != null && OpeningHours.isOpenAt(s.openingHours, departure) == false) return false;
      if (commute) {
        // Auf dem Weg: Umweg (Luftlinie) höchstens so groß wie der Umkreis.
        return frame.crowDetour(s) <= preferences.searchRadiusMeters;
      }
      final d = haversineMeters(userLocation.latitude, userLocation.longitude, s.latitude, s.longitude);
      return d <= preferences.searchRadiusMeters;
    }).toList();
    if (anchorStore != null && !result.any((s) => s.id == anchorStore.id)) {
      result.insert(0, anchorStore);
    }
    return result;
  }

  static String _categoryKey(Product? prod, String rawText) {
    final n = (prod?.name ?? rawText).toLowerCase();
    bool any(List<String> words) => words.any(n.contains);
    // „Erdbeerkonfitüre“ und „Kartoffelchips“ sind weder Obst noch Gemüse
    final fresh = (prod?.categoryId ?? ItemIcons.categoryFor(rawText).id) == Warengruppe.obst;
    if (fresh && any(['apfel', 'äpfel', 'banane', 'beere', 'zitrone', 'erdbeer', 'obst'])) return 'obst';
    if (fresh && any(['gurke', 'tomate', 'brokkoli', 'salat', 'möhre', 'karotte', 'zwiebel', 'kartoffel', 'gemüse', 'gemuese'])) {
      return 'gemuese';
    }
    if (any(['toilettenpapier', 'klopapier', 'duschgel', 'shampoo', 'zahnpasta', 'seife', 'windel', 'waschmittel', 'drogerie'])) {
      return 'drogerie';
    }
    return 'allgemein';
  }

  static OptimizationResult runLocal({
    required UserLocation userLocation,
    required List<ShoppingListItem> items,
    required UserPreferences preferences,
    required List<Store> stores,
    Store? anchorStore,
    List<Store>? fixedRoute,
    Set<String> excludedStoreIds = const {},
    required DateTime now,
    TripFrame? frame,
  }) {
    final trip = frame ?? TripFrame.roundTrip(userLocation);
    final open = items.where((it) => !it.isChecked).toList();
    if (open.isEmpty) {
      throw Exception('Alle Artikel sind bereits abgehakt.');
    }

    final candidates = candidateStores(
      userLocation: userLocation,
      preferences: preferences,
      stores: stores,
      anchorStore: anchorStore,
      excludedStoreIds: excludedStoreIds,
      frame: trip,
    );
    // Selbst gewählte Märkte gehören immer dazu, auch außerhalb des Umkreises.
    final fixed = fixedRoute ?? const <Store>[];
    for (final s in fixed) {
      if (!candidates.any((c) => c.id == s.id)) candidates.add(s);
    }
    if (candidates.isEmpty) {
      if (!trip.isRoundTrip) {
        throw Exception(
          'Kein passender Markt mit höchstens ${(preferences.searchRadiusMeters / 1000).toStringAsFixed(1)} km Umweg '
          '(oder alle haben zu dieser Zeit geschlossen). Umkreis in den Einstellungen vergrößern.',
        );
      }
      throw Exception(
        'Keine passende Filiale im Umkreis von ${(preferences.searchRadiusMeters / 1000).toStringAsFixed(1)} km. '
        'Umkreis oder Ketten in den Einstellungen anpassen.',
      );
    }

    // 1. Artikel auflösen. Freitext wird mit den Präferenzen neu zugeordnet,
    //    damit Bio- und Marken-Einstellungen wirken. Ausdrücklich gewählte
    //    Produkte (gewählte Sorte) bleiben unverändert.
    final resolved = open.map((it) {
      final chosen = it.matchedProduct;
      final isExplicit = chosen != null && (it.pinned || chosen.name == it.rawText);
      final prod = isExplicit
          ? chosen
          : CatalogService.matchRawText(
                it.rawText,
                brandPreference: preferences.brandPreference,
                bioPreference: preferences.bioPreference,
              ) ??
              chosen;
      final byChain = {for (final c in candidates.map((s) => s.chain).toSet()) c: priceOf(prod, c, now, shopAt: trip.departure)};
      final real = [for (final p in byChain.values) if (p != null && p.isReal) p.cents];
      return _ResolvedItem(
        listItemId: it.id,
        rawText: it.rawText,
        product: prod,
        // Packungen: "750 g" bei 500-g-Schalen = 2, "3 Stück" = 3
        quantity: packsNeeded(it.amount, prod, name: it.rawText).toDouble(),
        category: _categoryKey(prod, it.rawText),
        pricesByStore: {for (final s in candidates) if (byChain[s.chain] case final p?) s.id: p},
        neutralCents: real.isEmpty ? 0 : median(real),
      );
    }).toList();

    // 2. Pläne mit 1 bis maxStops Märkten bewerten.
    final plans = <_Plan>[];
    final anchorId = anchorStore?.id;
    for (final s in candidates) {
      if (anchorId != null && s.id != anchorId) continue;
      plans.add(_evaluate([s], resolved, trip, preferences));
    }
    if (plans.isEmpty) {
      throw Exception('Ausgangsfiliale ist nicht verfügbar.');
    }
    final bestSingle = plans.reduce(_better);

    // Mehrere Stopps: Bei Start ≠ Ziel zählt die Reihenfolge (erst der Markt
    // nahe am Start). Für 3 Stopps nur die besten Einzelmärkte, sonst wird es
    // zu viel Rechnerei.
    final maxStops = preferences.maxStops.clamp(1, 3);
    final ordered = !trip.isRoundTrip;
    final bestByStops = <int, _Plan>{1: bestSingle};
    for (var k = 2; k <= maxStops && k <= candidates.length; k++) {
      var pool = candidates;
      if (k >= 3 && pool.length > maxPoolForThreeStops) {
        final single = {for (final c in candidates) c.id: _evaluate([c], resolved, trip, preferences)};
        int rank(Store x, Store y) {
          final a = single[x.id]!, b = single[y.id]!;
          if (a.coveredCount != b.coveredCount) return b.coveredCount.compareTo(a.coveredCount);
          return a.neutralCostCents.compareTo(b.neutralCostCents);
        }

        final ranked = [...candidates]..sort(rank);
        pool = ranked.take(maxPoolForThreeStops).toList();
        if (anchorStore != null && !pool.any((c) => c.id == anchorId)) {
          pool = [anchorStore, ...pool.take(maxPoolForThreeStops - 1)];
        }
      }
      _Plan? best;
      // Ab 3 Stopps ist auch bei Hin-und-zurück die Reihenfolge nicht egal (A→B→C ≠ A→C→B).
      for (final route in _routes(pool, k, ordered: ordered || k >= 3, anchorId: anchorId)) {
        final plan = _evaluate(route, resolved, trip, preferences);
        if (plan.allocations.values.any((l) => l.isEmpty)) continue;
        if (best == null || _betterRoute(plan, best, bestSingle)) best = plan;
      }
      if (best != null) bestByStops[k] = best;
    }
    // Ein weiterer Stopp lohnt nur, wenn er mehr Artikel abdeckt oder mit echten
    // Preisen spürbar spart.
    _Plan choice = bestSingle;
    for (var k = 2; k <= maxStops; k++) {
      final p = bestByStops[k];
      if (p == null) continue;
      if (p.coveredCount > choice.coveredCount ||
          (p.coveredCount == choice.coveredCount && p.provenNetSaving(choice) > minMultiStopBenefitCents)) {
        choice = p;
      }
    }
    final _Plan? bestMulti = identical(choice, bestSingle) ? null : choice;

    // 3. Zweiter Stopp nur, wenn er mehr Artikel abdeckt oder spürbar günstiger ist.
    final bool useMulti;
    final _Plan chosen;
    if (fixed.isNotEmpty) {
      // Eigene Wahl: Artikel auf genau diese Märkte verteilen, leere Stopps entfallen.
      final full = _evaluate(fixed, resolved, trip, preferences);
      final used = fixed.where((s) => full.allocations[s.id]!.isNotEmpty).toList();
      chosen = used.isEmpty || used.length == fixed.length
          ? full
          : _evaluate(used, resolved, trip, preferences);
      useMulti = chosen.stores.length > 1;
    } else {
      useMulti = bestMulti != null;
      chosen = bestMulti ?? bestSingle;
    }
    final comparable = chosen.coveredCount == bestSingle.coveredCount;

    final stops = <RouteStop>[];
    for (int i = 0; i < chosen.stores.length; i++) {
      final store = chosen.stores[i];
      final storeItems = chosen.allocations[store.id] ?? const <AllocatedItem>[];
      stops.add(RouteStop(
        stopIndex: i + 1,
        storeId: store.id,
        chain: store.chain,
        storeName: store.name,
        address: store.address,
        latitude: store.latitude,
        longitude: store.longitude,
        clusterId: store.clusterNum,
        itemsCount: storeItems.length,
        stopSubtotalCents: storeItems.fold<int>(0, (acc, it) => acc + it.totalPriceCents),
        items: storeItems,
      ));
    }

    final differs = !identical(chosen, bestSingle);
    final grossSavings = differs && comparable ? chosen.provenSaving(bestSingle) : 0;
    final extraTravel = differs && comparable ? chosen.travelCents - bestSingle.travelCents : 0;

    return OptimizationResult(
      recommendationMode: useMulti ? 'MULTI_STORE' : 'SINGLE_STORE',
      summary: OptimizationSummary(
        totalBasketPriceCents: chosen.basketCents,
        grossSavingsCents: grossSavings,
        travelPenaltyCents: extraTravel,
        netSavingsCents: grossSavings - extraTravel,
        totalRouteDistanceMeters: chosen.distanceMeters.round(),
        totalStops: stops.length,
        totalTravelCents: chosen.travelCents,
      ),
      stops: stops,
      baselineSingleStore: {
        'store_id': bestSingle.stores.first.id,
        'name': bestSingle.stores.first.name,
        'chain': bestSingle.stores.first.chain.name,
        'total_basket_price_cents': bestSingle.basketCents,
        'travel_cost_cents': bestSingle.travelCents,
        'missing_items_count': resolved.length - bestSingle.coveredCount,
      },
      unpricedItems: chosen.missing,
      isCommute: !trip.isRoundTrip,
      distanceEstimated: trip.anyEstimated(chosen.stores),
    );
  }

  /// Höchstens so viele Märkte gehen in die Suche nach 3-Stopp-Routen.
  static const int maxPoolForThreeStops = 14;

  /// Alle Routen mit [k] verschiedenen Märkten aus [pool]. [ordered]: jede
  /// Reihenfolge (Start ≠ Ziel), sonst eine Reihenfolge je Auswahl. Mit Anker
  /// steht er vorn.
  static Iterable<List<Store>> _routes(List<Store> pool, int k, {required bool ordered, String? anchorId}) sync* {
    final n = pool.length;
    final idx = List<int>.filled(k, 0);
    final used = List<bool>.filled(n, false);
    Iterable<List<Store>> rec(int depth) sync* {
      if (depth == k) {
        yield [for (final i in idx) pool[i]];
        return;
      }
      for (var i = 0; i < n; i++) {
        if (used[i]) continue;
        if (depth == 0 && anchorId != null && pool[i].id != anchorId) continue;
        // Ohne Reihenfolge: aufsteigende Indizes (bei Anker erst nach ihm)
        if (!ordered && depth >= (anchorId != null ? 2 : 1) && i < idx[depth - 1]) continue;
        used[i] = true;
        idx[depth] = i;
        yield* rec(depth + 1);
        used[i] = false;
      }
    }
    yield* rec(0);
  }

  /// Mehr abgedeckte Artikel gewinnen, danach die geringeren Kosten inkl. Fahrt
  /// (Schätzwerte neutral).
  static _Plan _better(_Plan a, _Plan b) {
    if (a.coveredCount != b.coveredCount) return a.coveredCount > b.coveredCount ? a : b;
    return a.neutralCostCents <= b.neutralCostCents ? a : b;
  }

  /// Ist Route [a] besser als [b]? Decken sie nicht mehr ab als der beste
  /// Einzelmarkt, zählt die belegte Ersparnis ihm gegenüber.
  static bool _betterRoute(_Plan a, _Plan b, _Plan single) {
    if (a.coveredCount != b.coveredCount) return a.coveredCount > b.coveredCount;
    if (a.coveredCount == single.coveredCount) {
      final sa = a.provenNetSaving(single), sb = b.provenNetSaving(single);
      if (sa != sb) return sa > sb;
    }
    return a.neutralCostCents < b.neutralCostCents;
  }

  static _Plan _evaluate(
    List<Store> route,
    List<_ResolvedItem> items,
    TripFrame trip,
    UserPreferences prefs,
  ) {
    final allocations = {for (final s in route) s.id: <AllocatedItem>[]};
    final missing = <String>[];
    final picks = <({PriceInfo price, double quantity})?>[];
    int basket = 0;
    int neutral = 0;
    int covered = 0;

    for (final it in items) {
      // Ein Schätzwert gilt nie als günstiger als ein echter Preis auf der Route:
      // gleichauf mit dem günstigsten echten, bei Gleichstand gewinnt der echte.
      // Ganz ohne echte Preise entscheidet die Schätzung, das löst aber nie
      // einen Stopp aus (siehe provenNetSaving).
      final real = [for (final s in route) if (it.pricesByStore[s.id] case final p? when p.isReal) p.cents];
      final cheapestReal = real.isEmpty ? null : real.reduce(min);
      Store? bestStore;
      int? bestScore;
      PriceInfo? bestPrice;
      for (final s in route) {
        final p = it.pricesByStore[s.id];
        if (p == null) continue;
        var score = p.isReal ? p.cents : cheapestReal ?? p.cents;
        final pref = prefs.categoryStorePreferences[it.category];
        if (route.length > 1 && pref != null && s.chain.name.contains(pref.toLowerCase())) {
          score -= categoryPreferenceBonusCents;
        }
        if (bestScore == null || score < bestScore || (score == bestScore && p.isReal && !bestPrice!.isReal)) {
          bestScore = score;
          bestStore = s;
          bestPrice = p;
        }
      }
      if (bestStore == null || bestPrice == null) {
        missing.add(it.product?.name ?? it.rawText);
        picks.add(null);
        continue;
      }
      final total = (bestPrice.cents * it.quantity).round();
      picks.add((price: bestPrice, quantity: it.quantity));
      allocations[bestStore.id]!.add(AllocatedItem(
        listItemId: it.listItemId,
        productId: it.product?.id,
        itemName: it.product?.name ?? it.rawText,
        rawText: it.rawText,
        brand: it.product?.brand,
        quantity: it.quantity,
        unitPriceCents: bestPrice.cents,
        totalPriceCents: total,
        price: bestPrice,
      ));
      basket += total;
      neutral += bestPrice.isReal ? total : (it.neutralCents * it.quantity).round();
      covered++;
    }

    // Route: Start → Stopp 1 (→ …) → Ziel. Gezählt wird der Umweg gegenüber
    // dem direkten Weg; bei Start = Ziel ist das Hin und zurück.
    final st = trip.start, en = trip.end;
    double distance = trip.dist(st.latitude, st.longitude, route.first.latitude, route.first.longitude) +
        trip.dist(route.last.latitude, route.last.longitude, en.latitude, en.longitude);
    double paidDistance = distance;
    for (int k = 1; k < route.length; k++) {
      final leg = trip.dist(route[k - 1].latitude, route[k - 1].longitude, route[k].latitude, route[k].longitude);
      distance += leg;
      if (leg > walkableMeters) paidDistance += leg;
    }
    final direct = trip.directMeters;
    distance = max(0.0, distance - direct);
    paidDistance = max(0.0, paidDistance - direct);
    final travel = (paidDistance / 1000.0 * prefs.costPerKmCents).round();

    return _Plan(
      stores: route,
      allocations: allocations,
      missing: missing,
      picks: picks,
      basketCents: basket,
      neutralBasketCents: neutral,
      travelCents: travel,
      distanceMeters: distance,
      coveredCount: covered,
    );
  }
}

class _ResolvedItem {
  final String listItemId;
  final String rawText;
  final Product? product;
  final double quantity;
  final String category;
  final Map<String, PriceInfo> pricesByStore;

  /// Median der echten Preise der erreichbaren Ketten; so viel zählt ein
  /// Schätzwert beim Vergleich der Märkte (0 = keiner bekannt).
  final int neutralCents;

  const _ResolvedItem({
    required this.listItemId,
    required this.rawText,
    required this.product,
    required this.quantity,
    required this.category,
    required this.pricesByStore,
    required this.neutralCents,
  });
}

class _Plan {
  final List<Store> stores;
  final Map<String, List<AllocatedItem>> allocations;
  final List<String> missing;

  /// Je Artikel (Reihenfolge der Liste) der gewählte Preis, null = ohne Preis.
  final List<({PriceInfo price, double quantity})?> picks;
  final int basketCents;

  /// Warenkorb mit neutral gezählten Schätzwerten, nur zum Vergleichen.
  final int neutralBasketCents;
  final int travelCents;
  final double distanceMeters;
  final int coveredCount;

  const _Plan({
    required this.stores,
    required this.allocations,
    required this.missing,
    required this.picks,
    required this.basketCents,
    required this.neutralBasketCents,
    required this.travelCents,
    required this.distanceMeters,
    required this.coveredCount,
  });

  int get neutralCostCents => neutralBasketCents + travelCents;

  /// Belegte Ersparnis bei den Waren gegenüber [other]: nur Artikel, deren Preis
  /// in beiden Plänen echt ist.
  int provenSaving(_Plan other) {
    var sum = 0;
    for (var i = 0; i < picks.length; i++) {
      final a = picks[i], b = other.picks[i];
      if (a == null || b == null || !a.price.isReal || !b.price.isReal) continue;
      sum += ((b.price.cents - a.price.cents) * a.quantity).round();
    }
    return sum;
  }

  int provenNetSaving(_Plan other) => provenSaving(other) - (travelCents - other.travelCents);
}
