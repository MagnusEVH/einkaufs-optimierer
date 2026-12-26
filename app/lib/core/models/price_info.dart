// app/lib/core/models/price_info.dart
//
// Ein Preis samt Herkunft. Nur echte Preise dürfen eine Ersparnis begründen;
// Schätzwerte zeigt die App als "geschätzt" (siehe OptimizerService).

/// Woher ein Preis stammt.
enum PriceOrigin {
  /// Eigener Kassenbon.
  receipt,

  /// Median geteilter Bonpreise anderer Konten.
  community,

  /// Open Prices (Open Food Facts).
  openPrices,

  /// Preis aus einer Meldung des Händlers oder einem Pressebericht
  /// (assets/known_prices.json).
  notice,

  /// Übernommenes Angebot.
  offer,

  /// Prospekt über PrijsProfeet (verlangt einen sichtbaren Link).
  leaflet,

  /// Kein echter Preis: Median anderer Ketten oder Katalogwert.
  estimate,
}

class PriceInfo {
  final int cents;
  final PriceOrigin origin;

  /// Tag der Beobachtung, soweit bekannt.
  final DateTime? date;

  /// Letzter Tag eines Angebots, soweit bekannt.
  final DateTime? validUntil;

  /// Quelle zum Nachlesen (Händlermeldung, PrijsProfeet).
  final String? sourceUrl;

  const PriceInfo(this.cents, this.origin, {this.date, this.validUntil, this.sourceUrl});

  const PriceInfo.estimate(this.cents)
      : origin = PriceOrigin.estimate,
        date = null,
        validUntil = null,
        sourceUrl = null;

  bool get isReal => origin != PriceOrigin.estimate;

  /// Pressemitteilung des Händlers selbst (presseportal.de, eigene Seite) oder
  /// ein Bericht darüber.
  bool get _fromRetailer =>
      RegExp(r'(^|\.)(presseportal|aldi-sued|aldi-nord|lidl|netto-online|rewe)\.de$').hasMatch(Uri.tryParse(sourceUrl ?? '')?.host ?? '');

  static String _day(DateTime d) => '${d.day}.${d.month}.';

  /// Kurzer Hinweis neben dem Preis. Das Jahr fehlt, weil kein echter Preis
  /// älter als 180 Tage ist.
  String get label {
    final seen = date == null ? '' : ' ${_day(date!)}';
    final until = validUntil == null ? '' : ' bis ${_day(validUntil!)}';
    return switch (origin) {
      PriceOrigin.receipt => 'Bon$seen',
      PriceOrigin.community => 'Gemeinschaft$seen',
      PriceOrigin.openPrices => 'Open Prices$seen',
      PriceOrigin.notice => '${_fromRetailer ? 'Händlermeldung' : 'Pressebericht'}$seen',
      PriceOrigin.offer => 'Angebot$until',
      PriceOrigin.leaflet => 'Prospekt (PrijsProfeet)$until',
      PriceOrigin.estimate => 'geschätzt',
    };
  }

  Map<String, dynamic> toJson() => {
        'cents': cents,
        'origin': origin.name,
        if (date != null) 'date': date!.toIso8601String(),
        if (validUntil != null) 'valid_until': validUntil!.toIso8601String(),
        if (sourceUrl != null) 'source_url': sourceUrl,
      };

  /// null bei fehlenden Angaben (ältere gespeicherte Einkäufe).
  static PriceInfo? tryParse(Object? j) {
    if (j is! Map || j['cents'] is! num) return null;
    final origin = PriceOrigin.values.where((o) => o.name == j['origin']).firstOrNull;
    if (origin == null) return null;
    DateTime? day(Object? v) => v is String ? DateTime.tryParse(v) : null;
    final url = j['source_url'];
    return PriceInfo(
      (j['cents'] as num).toInt(),
      origin,
      date: day(j['date']),
      validUntil: day(j['valid_until']),
      sourceUrl: url is String && url.startsWith('https://') ? url : null,
    );
  }
}
