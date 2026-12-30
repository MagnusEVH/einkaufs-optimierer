// Prospektpreise in einer lange offenen App: nach 24 Stunden neu laden, beim
// Zurückkehren und vor einer Planung, höchstens ein Versuch je Stunde.
import 'dart:async';

import 'package:einkaufs_optimierer/core/models/price_info.dart';
import 'package:einkaufs_optimierer/core/models/product.dart';
import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/chain_offer_service.dart';
import 'package:einkaufs_optimierer/core/services/leaflet_price_service.dart';
import 'package:einkaufs_optimierer/core/services/optimizer_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/price_loader.dart';
import 'package:einkaufs_optimierer/features/optimizer/optimizer_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const sued = SupermarketChain.aldi_sued;

/// Server zum Zählen. Ohne Netz liefert der echte Zugriff eine leere Liste.
class FakeApi extends ChainOfferApi {
  int calls = 0;
  bool signedIn = true;
  List<ChainOffer> offers = const [];
  Completer<void>? gate;
  @override
  bool get available => signedIn;
  @override
  Future<List<ChainOffer>> load({List<String>? retailers}) async {
    calls++;
    await gate?.future;
    return offers;
  }
}

ChainOffer skyrOffer(DateTime fetchedAt, {int cents = 77}) => ChainOffer(
      id: 'a',
      retailer: 'aldi_sued',
      name: 'Skyr Natur',
      brand: 'Milsani',
      quantity: '500 g',
      priceCents: cents,
      validFrom: fetchedAt.subtract(const Duration(days: 3)),
      validUntil: fetchedAt.add(const Duration(days: 6)),
      fetchedAt: fetchedAt,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeApi api;
  late Product skyr;
  final monday = DateTime(2026, 12, 28, 8);

  setUpAll(() async => CatalogService.loadCatalog());
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    LeafletPriceService.setForTest({}, null);
    LeafletPriceService.api = api = FakeApi();
    skyr = CatalogService.products.firstWhere((p) => p.name == 'Skyr Natur 500g');
  });
  tearDown(() => LeafletPriceService.api = const ChainOfferApi());

  PriceInfo price(DateTime at) => OptimizerService.priceOf(skyr, sued, at)!;

  test('nach 24 Stunden neu geladen, vorher bleibt der Server unbehelligt', () async {
    api.offers = [skyrOffer(monday)];
    await LeafletPriceService.load(now: monday);
    expect((price(monday).cents, api.calls), (77, 1));

    await LeafletPriceService.refreshIfStale(now: monday.add(const Duration(hours: 23)));
    expect(api.calls, 1, reason: 'noch frisch');

    final later = monday.add(const Duration(hours: 25));
    expect(price(later).origin, PriceOrigin.estimate, reason: 'abgelaufen');
    api.offers = [skyrOffer(later, cents: 79)];
    await LeafletPriceService.refreshIfStale(now: later);
    expect((price(later).cents, price(later).origin, api.calls), (79, PriceOrigin.leaflet, 2));
  });

  test('ohne Netz höchstens ein Versuch je Stunde, danach wieder Preise', () async {
    for (final minutes in [0, 1, 30, 59]) {
      await LeafletPriceService.refreshIfStale(now: monday.add(Duration(minutes: minutes)));
    }
    expect(api.calls, 1);
    final later = monday.add(const Duration(minutes: 61));
    api.offers = [skyrOffer(later)];
    await LeafletPriceService.refreshIfStale(now: later);
    expect((api.calls, price(later).cents), (2, 77));
  });

  test('ohne Konto zählt nicht als Versuch', () async {
    api.signedIn = false;
    await LeafletPriceService.refreshIfStale(now: monday);
    api
      ..signedIn = true
      ..offers = [skyrOffer(monday)];
    await LeafletPriceService.refreshIfStale(now: monday.add(const Duration(minutes: 1)));
    expect((api.calls, price(monday).cents), (1, 77));
  });

  test('Start und Planung zugleich: ein Abruf, die Planung wartet darauf', () async {
    api
      ..gate = Completer<void>()
      ..offers = [skyrOffer(DateTime.now())];
    final start = LeafletPriceService.load();
    var planned = false;
    final plan = PriceLoader.beforePlanning().then((_) => planned = true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(planned, isFalse);
    api.gate!.complete();
    await Future.wait([start, plan]);
    expect((api.calls, price(DateTime.now()).cents), (1, 77));
  });

  test('hängendes Netz hält die Planung nicht auf', () async {
    api.gate = Completer<void>();
    await PriceLoader.beforePlanning(wait: const Duration(milliseconds: 50)).timeout(const Duration(seconds: 2));
    expect(api.calls, 1);
    api.gate!.complete();
  });

  testWidgets('zurück in der App: abgelaufene Preise werden geladen', (tester) async {
    PriceLoader.watchResume();
    api.offers = [skyrOffer(DateTime.now())];
    await tester.runAsync(() async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    expect((api.calls, price(DateTime.now()).cents), (1, 77));
  });

  testWidgets('Einkauf planen lädt abgelaufene Preise vorher', (tester) async {
    api.offers = [skyrOffer(DateTime.now())];
    await tester.runAsync(() async {
      await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: OptimizerResultScreen())));
      for (var i = 0; i < 50 && api.calls == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    expect((api.calls, price(DateTime.now()).cents), (1, 77));
    await tester.pumpWidget(const SizedBox());
  });
}
