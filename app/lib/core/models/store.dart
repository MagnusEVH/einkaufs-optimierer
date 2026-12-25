// app/lib/core/models/store.dart

enum SupermarketChain {
  lidl,
  aldi_nord,
  aldi_sued,
  netto,
  rewe,
  dm,
  rossmann,
  // Ab 2026-11-29 aus OpenStreetMap: auf Karte und Route, Preise noch keine.
  edeka,
  kaufland,
  penny,
  norma,
  globus,
  mueller,
  bio,
  asia,
  international,
  other;

  String get displayName {
    switch (this) {
      case SupermarketChain.lidl:
        return 'Lidl';
      case SupermarketChain.aldi_nord:
        return 'ALDI Nord';
      case SupermarketChain.aldi_sued:
        return 'ALDI SÜD';
      case SupermarketChain.netto:
        return 'Netto';
      case SupermarketChain.rewe:
        return 'REWE';
      case SupermarketChain.dm:
        return 'dm-drogerie markt';
      case SupermarketChain.rossmann:
        return 'Rossmann';
      case SupermarketChain.edeka:
        return 'EDEKA';
      case SupermarketChain.kaufland:
        return 'Kaufland';
      case SupermarketChain.penny:
        return 'Penny';
      case SupermarketChain.norma:
        return 'Norma';
      case SupermarketChain.globus:
        return 'Globus';
      case SupermarketChain.mueller:
        return 'Müller';
      case SupermarketChain.bio:
        return 'Bio-Laden';
      case SupermarketChain.asia:
        return 'Asia-Markt';
      case SupermarketChain.international:
        return 'Internationaler Markt';
      case SupermarketChain.other:
        return 'Weitere Märkte';
    }
  }

  /// Ketten mit Preisen im Katalog. Alle anderen zeigt die App auf Karte und
  /// Route, der Optimierer kann sie aber (noch) nicht vergleichen.
  static const pricedChains = {lidl, aldi_nord, aldi_sued, netto, rewe, dm, rossmann};

  bool get hasPrices => pricedChains.contains(this);

  bool get isDiscounter => this == aldi_sued || this == aldi_nord || this == lidl || this == netto || this == penny || this == norma;
  bool get isSupermarket => this == rewe || this == edeka || this == kaufland || this == globus;
  bool get isDrugstore => this == dm || this == rossmann || this == mueller;
  bool get isSpecialty => this == asia || this == international;

  static SupermarketChain fromString(String val) {
    final key = val.toLowerCase().replaceAll(' ', '_');
    switch (key) {
      case 'aldi':
        return SupermarketChain.aldi_sued;
      case 'aldi_süd':
        return SupermarketChain.aldi_sued;
      case 'dm_drogerie_markt':
        return SupermarketChain.dm;
      case 'müller':
        return SupermarketChain.mueller;
    }
    for (final c in SupermarketChain.values) {
      if (c.name == key) return c;
    }
    // Unbekannt ist nicht REWE: sonst bekäme ein fremder Laden REWE-Preise.
    return SupermarketChain.other;
  }
}

/// Ladengröße aus OpenStreetMap (Format, Kette oder Gebäudeumriss, siehe
/// scrapers/osm_stores.js). Fehlt sie, ist [Store.size] null und der Laden zählt als mittel.
enum StoreSize {
  small,
  medium,
  large;

  /// Kürzel im Kachel-Format: 'S', 'M', 'L'; alles andere = unbekannt (null).
  static StoreSize? fromCode(String? code) => switch (code) {
        'S' => small,
        'M' => medium,
        'L' => large,
        _ => null,
      };

  String get code => switch (this) { small => 'S', medium => 'M', large => 'L' };
}

class Store {
  final String id;
  final SupermarketChain chain;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final int? clusterNum;
  final double? distanceMeters;
  final String? postalCode;
  final String? city;
  final String? district;
  final String? openingHours;

  /// Bundesland ("Rheinland-Pfalz", "Bayern" …).
  final String? region;

  /// Größe; null = unbekannt (gilt als mittel).
  final StoreSize? size;

  const Store({
    required this.id,
    required this.chain,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.clusterNum,
    this.distanceMeters,
    this.postalCode,
    this.city,
    this.district,
    this.openingHours,
    this.region,
    this.size,
  });

  /// Öffnungszeiten im OSM-Format ("Mo-Sa 07:00-22:00; PH off") lesbarer machen.
  String get displayOpeningHours {
    if (openingHours != null && openingHours!.isNotEmpty) {
      return openingHours!
          .replaceAll('; PH off', '')
          .replaceAll('PH off', '')
          .replaceAllMapped(RegExp(r'(dd:dd)-(dd:dd)'), (m) => '${m[1]}–${m[2]}')
          .replaceAll('Mo-', 'Mo–')
          .replaceAll(';', ',')
          .trim();
    }
    return 'Öffnungszeiten unbekannt';
  }

  factory Store.fromJson(Map<String, dynamic> json) {
    return Store(
      id: json['id'] ?? '',
      chain: SupermarketChain.fromString(json['chain'] ?? 'rewe'),
      name: json['name'] ?? '',
      address: json['address'] ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 50.9335,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 6.9942,
      clusterNum: json['cluster_num'] ?? json['cluster_id'],
      distanceMeters: (json['distance_meters'] as num?)?.toDouble(),
      postalCode: json['postal_code']?.toString(),
      city: json['city']?.toString(),
      district: json['district']?.toString(),
      openingHours: json['opening_hours']?.toString(),
      region: json['region']?.toString(),
      size: StoreSize.fromCode(json['size']?.toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'chain': chain.name,
      'name': name,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'cluster_num': clusterNum,
      'distance_meters': distanceMeters,
      'postal_code': postalCode,
      'city': city,
      'district': district,
      'opening_hours': openingHours,
      'region': region,
      'size': size?.code,
    };
  }
}
