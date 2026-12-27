// app/lib/core/services/chain_offer_service.dart
//
// Prospekt-Angebote ganzer Ketten (Tabelle chain_offers, jede Nacht von der
// Funktion `kettenangebote` aus der PrijsProfeet-API geholt). Nur mit Konto
// lesbar. Bedingung von PrijsProfeet: überall, wo die Daten erscheinen, ein
// sichtbarer Link "PrijsProfeet" (siehe [ChainOffer.attributionUrl]).
//
// Dazu Lidl, Kaufland und weitere aus der eigenen Prospekt-Pipeline (Tabelle
// leaflet_offers, per KI aus dem Prospekt gelesen, siehe supabase/functions/prospekt-eingang). Nur
// Anzeige: Der Optimierer rechnet damit nicht.

import 'package:flutter/foundation.dart';
import 'supabase_service.dart';

/// Woher ein Angebot stammt, bestimmt die Quellenangabe.
enum ChainOfferSource { prijsprofeet, leaflet }

class ChainOffer {
  final String id;
  final String retailer;
  final String name;
  final String? brand;
  final String? quantity;
  final int? priceCents;
  final int? originalPriceCents;
  final int? unitPriceCents;
  final String? unit;
  final String? category;
  final DateTime? validFrom;
  final DateTime? validUntil;
  final String? productUrl;

  /// Abruf durch den Server (Daten höchstens 24 h halten).
  final DateTime? fetchedAt;

  final ChainOfferSource source;

  /// Preis nur mit der Händler-App (z. B. Lidl Plus).
  final int? appPriceCents;

  /// Grundpreis wörtlich aus dem Prospekt, z. B. "1 kg = 4.98".
  final String? unitPriceText;

  /// Bedingungen aus dem Prospekt, z. B. Sorten oder Pfand.
  final String? note;

  static const attributionUrl = 'https://www.prijsprofeet.de';
  static const attributionText = 'Angebote via PrijsProfeet';
  static const leafletText = 'automatisch aus dem Prospekt gelesen, Preise je nach Region';

  /// Prospektseiten der Händler, zum Nachsehen beim Antippen.
  static const _leafletPages = {
    'lidl': 'https://www.lidl.de/c/online-prospekte/s10005610',
    'kaufland': 'https://filiale.kaufland.de/prospekte.html',
    'aldi_nord': 'https://www.aldi-nord.de/prospekte.html',
  };

  const ChainOffer({
    required this.id,
    required this.retailer,
    required this.name,
    this.brand,
    this.quantity,
    this.priceCents,
    this.originalPriceCents,
    this.unitPriceCents,
    this.unit,
    this.category,
    this.validFrom,
    this.validUntil,
    this.productUrl,
    this.fetchedAt,
    this.source = ChainOfferSource.prijsprofeet,
    this.appPriceCents,
    this.unitPriceText,
    this.note,
  });

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
  static int? _int(Object? v) => v is num ? v.toInt() : null;
  static String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  /// null bei unbrauchbaren Zeilen (ohne ID oder Namen).
  static ChainOffer? fromJson(Map<String, dynamic> j) {
    final id = _str(j['id']), retailer = _str(j['retailer']), name = _str(j['name']);
    if (id == null || retailer == null || name == null) return null;
    final url = _str(j['product_url']);
    return ChainOffer(
      id: id,
      retailer: retailer,
      name: name,
      brand: _str(j['brand']),
      quantity: _str(j['quantity']),
      priceCents: _int(j['price_cents']),
      originalPriceCents: _int(j['original_price_cents']),
      unitPriceCents: _int(j['unit_price_cents']),
      unit: _str(j['unit']),
      category: _str(j['category']),
      validFrom: _date(j['valid_from']),
      validUntil: _date(j['valid_until']),
      // nur https-Links öffnen
      productUrl: url != null && url.startsWith('https://') ? url : null,
      fetchedAt: _date(j['fetched_at']),
    );
  }

  /// Zeile aus leaflet_offers. null ohne Namen, Enddatum oder Preis.
  static ChainOffer? fromLeaflet(Map<String, dynamic> j) {
    final id = _int(j['id']), retailer = _str(j['retailer']), name = _str(j['name']);
    final price = _int(j['price_cents']), app = _int(j['app_price_cents']), until = _date(j['valid_until']);
    if (id == null || retailer == null || name == null || until == null || (price == null && app == null)) return null;
    return ChainOffer(
      id: 'prospekt-$id',
      retailer: retailer,
      name: name,
      brand: _str(j['brand']),
      quantity: _str(j['quantity']),
      priceCents: price,
      originalPriceCents: _int(j['original_price_cents']),
      appPriceCents: app,
      unitPriceText: _str(j['unit_price_text']),
      note: _str(j['note']),
      category: _str(j['category']),
      validFrom: _date(j['valid_from']),
      validUntil: until,
      productUrl: _leafletPages[retailer],
      source: ChainOfferSource.leaflet,
    );
  }

  /// Preis zum Sortieren: für alle, sonst der App-Preis.
  int get sortCents => priceCents ?? appPriceCents ?? 1 << 30;

  String get retailerLabel => chainOfferRetailerLabel(retailer);

  /// Läuft schon (oder ohne Datum) an diesem Tag.
  bool isCurrent(DateTime now) {
    final day = DateTime(now.year, now.month, now.day);
    return (validFrom == null || !validFrom!.isAfter(day)) && (validUntil == null || !validUntil!.isBefore(day));
  }

  bool isUpcoming(DateTime now) => validFrom != null && validFrom!.isAfter(DateTime(now.year, now.month, now.day));

  bool isOver(DateTime now) => validUntil != null && validUntil!.isBefore(DateTime(now.year, now.month, now.day));
}

/// Anzeigename der Kettenkennung. `netto_de` ist Netto (Nord) bei PrijsProfeet.
String chainOfferRetailerLabel(String retailer) => switch (retailer) {
      'aldi_sued' => 'ALDI SÜD',
      'aldi_nord' => 'ALDI Nord',
      'penny' => 'Penny',
      'netto_de' => 'Netto (Nord)',
      'lidl' => 'Lidl',
      'kaufland' => 'Kaufland',
      'rewe' => 'REWE',
      'edeka' => 'EDEKA',
      'netto' => 'Netto Marken-Discount',
      'norma' => 'NORMA',
      'dm' => 'dm',
      'rossmann' => 'Rossmann',
      'denns' => 'Denns BioMarkt',
      _ => retailer,
    };

/// Sichtbare Angebote: nicht abgelaufen, laufende vor kommenden, je Gruppe
/// nach Preis. Optional nur eine Kette und Suchtext (Name oder Marke).
List<ChainOffer> visibleChainOffers(List<ChainOffer> all, DateTime now, {String? retailer, String query = ''}) {
  final q = query.trim().toLowerCase();
  final list = all.where((o) {
    if (o.isOver(now)) return false;
    if (retailer != null && o.retailer != retailer) return false;
    if (q.isNotEmpty && !'${o.name} ${o.brand ?? ''}'.toLowerCase().contains(q)) return false;
    return true;
  }).toList()
    ..sort((a, b) {
      final c = (a.isCurrent(now) ? 0 : 1).compareTo(b.isCurrent(now) ? 0 : 1);
      if (c != 0) return c;
      return a.sortCents.compareTo(b.sortCents);
    });
  return list;
}

/// Zugriff auf den Server. Austauschbar für Tests.
class ChainOfferApi {
  const ChainOfferApi();

  static const _pageSize = 1000;
  static const _columns = 'id, retailer, name, brand, quantity, price_cents, original_price_cents, unit_price_cents, '
      'unit, category, valid_from, valid_until, product_url, fetched_at';
  static const _leafletColumns = 'id, retailer, name, brand, quantity, price_cents, original_price_cents, '
      'app_price_cents, unit_price_text, note, category, valid_from, valid_until';

  bool get available => !SupabaseService.isDemoMode && SupabaseService.isSignedIn;

  /// Alle Prospekt-Angebote beider Quellen für die Anzeige. Fällt eine aus,
  /// bleibt die andere sichtbar. Liefern beide dieselbe Kette, gilt
  /// PrijsProfeet (täglich frisch), sonst stünde jedes Angebot doppelt da.
  Future<List<ChainOffer>> loadAll() async {
    final parts = await Future.wait([load(), loadLeaflets()]);
    final covered = {for (final o in parts[0]) o.retailer};
    return [...parts[0], ...parts[1].where((o) => !covered.contains(o.retailer))];
  }

  /// Angebote aus der eigenen Pipeline (leaflet_offers).
  Future<List<ChainOffer>> loadLeaflets() => _pages('leaflet_offers', _leafletColumns, ChainOffer.fromLeaflet);

  /// Frische Angebote von PrijsProfeet. Fehlt die Tabelle noch (Migration nicht
  /// eingespielt) oder klappt es nicht, gibt es einfach keine. Nur benötigte
  /// Spalten; seitenweise, weil Supabase bei 1000 Zeilen kappt.
  Future<List<ChainOffer>> load({List<String>? retailers}) =>
      _pages('chain_offers', _columns, ChainOffer.fromJson, retailers: retailers);

  Future<List<ChainOffer>> _pages(String table, String columns, ChainOffer? Function(Map<String, dynamic>) parse,
      {List<String>? retailers}) async {
    final c = SupabaseService.client;
    if (c == null) return const [];
    try {
      final out = <ChainOffer>[];
      for (var from = 0;; from += _pageSize) {
        var query = c.from(table).select(columns);
        if (retailers != null) query = query.inFilter('retailer', retailers);
        final rows = await query.order('id').range(from, from + _pageSize - 1);
        out.addAll([for (final r in rows) if (parse(r) case final o?) o]);
        if (rows.length < _pageSize) return out;
      }
    } catch (e) {
      debugPrint('$table nicht geladen: $e');
      return const [];
    }
  }
}
