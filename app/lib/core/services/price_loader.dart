// app/lib/core/services/price_loader.dart
//
// Holt alle Preise, die der Optimierer braucht: beim Start und nach einer
// Anmeldung. Prospektpreise gelten nur 24 Stunden, sie werden auch beim
// Zurückkehren in die App und vor einer Planung erneuert. Läuft im Hintergrund,
// der Start wartet nicht darauf. Vorher muss der Katalog geladen sein
// (Zuordnung).

import 'dart:async';
import 'package:flutter/widgets.dart';
import 'community_price_service.dart';
import 'leaflet_price_service.dart';
import 'open_price_service.dart';
import 'supabase_service.dart';
import 'wallet_service.dart';

class PriceLoader {
  static String? _loadedFor;
  static StreamSubscription<String?>? _sub;
  static AppLifecycleListener? _lifecycle;

  static void start() {
    // Übernommene Angebote liegen lokal und gelten auch ohne Konto
    unawaited(WalletService.loadScrapedOffers());
    _loadedFor = SupabaseService.currentUser?.id;
    unawaited(loadServerPrices());
    watch(SupabaseService.authChanges.map((s) => s.session?.user.id), loadServerPrices);
    watchResume();
  }

  /// Zurück in der App: abgelaufene Prospektpreise neu laden.
  static void watchResume() {
    _lifecycle?.dispose();
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(LeafletPriceService.refreshIfStale()));
  }

  /// Vor einer Planung. Bei schlechtem Netz höchstens [wait] warten, dann mit
  /// den vorhandenen Preisen rechnen.
  static Future<void> beforePlanning({Duration wait = const Duration(seconds: 4)}) =>
      LeafletPriceService.refreshIfStale().timeout(wait, onTimeout: () {});

  /// Lädt neu, sobald ein anderes Konto angemeldet ist. Erneuerte Tokens und
  /// die gespeicherte Sitzung beim Start lösen nichts aus.
  static void watch(Stream<String?> userIds, Future<void> Function() reload) {
    _sub?.cancel();
    _sub = userIds.listen((id) {
      if (id == _loadedFor) return;
      _loadedFor = id;
      if (id != null) unawaited(reload());
    }, onError: (_) {});
  }

  /// Preise vom Server, nur angemeldet (sonst sofort fertig).
  static Future<void> loadServerPrices() => Future.wait([
        CommunityPriceService.load(), // Median aller Konten
        OpenPriceService.load(), // Open Prices (ODbL)
        LeafletPriceService.load(), // Prospekte (PrijsProfeet)
      ]);
}
