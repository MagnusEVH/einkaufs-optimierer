// app/lib/core/services/community_price_service.dart
//
// Gemeinschaftspreise: Bonpreise aller Konten, die zugestimmt haben, gebündelt
// als Median je Artikel und Kette (Server: community_prices, erst ab 2 Konten).
// Im Optimierer nach dem eigenen Bonpreis und vor dem Katalogpreis.
//
// Teilen nur mit Einwilligung (Profil → Datenschutz). Aus = Server löscht
// alles Eigene. Ohne Konto, im Demo-Modus oder ohne Server: nichts passiert.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/store.dart';
import 'observed_price_service.dart';
import 'supabase_service.dart';

class CommunityPrice {
  final int medianCents;
  final int contributors;
  final DateTime? lastSeen;
  const CommunityPrice(this.medianCents, this.contributors, this.lastSeen);
}

/// Zugriff auf den Server. Austauschbar für Tests.
class CommunityPriceApi {
  const CommunityPriceApi();

  bool get available =>
      !SupabaseService.isDemoMode && SupabaseService.isSignedIn;

  Future<List<Map<String, dynamic>>> fetch(String? region) async {
    final rows = await SupabaseService.client!
        .rpc('community_prices', params: {'p_region': region});
    return [for (final r in (rows as List)) (r as Map).cast<String, dynamic>()];
  }

  Future<bool> enabled() async =>
      (await SupabaseService.client!.rpc('price_sharing_enabled')) == true;

  Future<void> setEnabled(bool on) =>
      SupabaseService.client!.rpc('set_price_sharing', params: {'enabled': on});

  Future<int> share(List<Map<String, dynamic>> items) async {
    final n = await SupabaseService.client!
        .rpc('share_observed_prices', params: {'items': items});
    return n is int ? n : 0;
  }

  /// PLZ aus dem Angebotsmelder (falls gesetzt), daraus die Region.
  Future<String?> zip() async =>
      (await SharedPreferences.getInstance()).getString('offer_zip_v1');
}

/// "55411" → "55"; sonst null.
String? regionOf(String? zip) => zip != null && RegExp(r'^\d{5}$').hasMatch(zip)
    ? zip.substring(0, 2)
    : null;

String _day(DateTime d) =>
    '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

/// Bonpreise im Format von share_observed_prices (höchstens 100).
List<Map<String, dynamic>> shareItems(
        List<ObservedPrice> prices, String? region) =>
    [
      for (final p in prices.take(100))
        {
          'product_id': p.productId,
          'chain': p.chain.name,
          'price_cents': p.priceCents,
          'observed_on': _day(p.date),
          if (region != null) 'region': region,
        },
    ];

class CommunityPriceService {
  static CommunityPriceApi api = const CommunityPriceApi();
  static Map<String, CommunityPrice> _byKey = {};

  static String _key(String productId, SupermarketChain chain) =>
      '$productId|${chain.name}';

  /// Median der Gemeinschaft für Produkt und Kette, sonst null.
  static CommunityPrice? of(String productId, SupermarketChain chain) =>
      _byKey[_key(productId, chain)];

  @visibleForTesting
  static void setForTest(Map<String, CommunityPrice> data) => _byKey = data;

  /// Gemeinschaftspreise laden (Region aus der PLZ, sonst ganz Deutschland).
  static Future<void> load() async {
    if (!api.available) return;
    try {
      final region = regionOf(await api.zip());
      final rows = await api.fetch(region);
      final next = <String, CommunityPrice>{};
      for (final r in rows) {
        final id = r['product_id'],
            chain = r['chain'],
            median = r['median_cents'];
        if (id is! String || chain is! String || median is! int) continue;
        next['$id|$chain'] = CommunityPrice(
          median,
          (r['contributors'] as num?)?.toInt() ?? 0,
          r['last_seen'] is String
              ? DateTime.tryParse(r['last_seen'] as String)
              : null,
        );
      }
      _byKey = next;
    } catch (e) {
      // Migration noch nicht eingespielt oder offline: ohne Gemeinschaftspreise
      debugPrint('Gemeinschaftspreise nicht geladen: $e');
    }
  }

  /// Eingewilligt? null = unbekannt (kein Konto oder kein Server).
  static Future<bool?> sharingEnabled() async {
    if (!api.available) return null;
    try {
      return await api.enabled();
    } catch (_) {
      return null;
    }
  }

  /// Einwilligung setzen. false = Server löscht alles Eigene.
  static Future<bool> setSharing(bool on) async {
    if (!api.available) return false;
    try {
      await api.setEnabled(on);
      return true;
    } catch (e) {
      debugPrint('Preise teilen: $e');
      return false;
    }
  }

  /// Nach dem Bon: teilen, wenn eingewilligt. Fehler stören nie den Bon.
  static Future<int> shareIfEnabled(List<ObservedPrice> prices) async {
    if (prices.isEmpty || !api.available) return 0;
    try {
      if (!await api.enabled()) return 0;
      return await api.share(shareItems(prices, regionOf(await api.zip())));
    } catch (e) {
      debugPrint('Preise nicht geteilt: $e');
      return 0;
    }
  }
}
