// app/lib/core/models/purchase.dart
//
// Ausgabenbuch: ein Einkauf mit Endpreis und Positionen (Plan „Kosten teilen
// und Ausgaben“, Schritt A). Geld in ganzen Cent. Die Summe der Positionen ist
// immer der Endpreis (eine Zeile „Differenz“ gleicht Lesefehler aus).
//
// Ein Einkauf gehört entweder einer Gruppe (householdId) oder der Person selbst
// (persönliches Buch, householdId == null). paidBy/weights/shares/for sind für
// Schritt B (Teilen) und im persönlichen Buch leer.

/// Art einer Bonzeile. Muss zur Prüfung in save_purchase passen.
class LineKind {
  static const artikel = 'artikel';
  static const pfand = 'pfand';
  static const leergut = 'leergut';
  static const rabatt = 'rabatt';
  static const differenz = 'differenz';
  static const unbekannt = 'unbekannt';
  static const all = {artikel, pfand, leergut, rabatt, differenz, unbekannt};

  static String label(String kind) => switch (kind) {
        pfand => 'Pfand',
        leergut => 'Leergut',
        rabatt => 'Rabatt',
        differenz => 'Differenz zur Bonsumme',
        unbekannt => 'Nicht lesbar',
        _ => 'Artikel',
      };
}

/// Einheit der Menge einer Bonzeile (z. B. Liter beim Tanken).
class LineUnit {
  static const stk = 'stk';
  static const kg = 'kg';
  static const g = 'g';
  static const l = 'l';
  static const ml = 'ml';
  static const all = {stk, kg, g, l, ml};
}

/// Höchstzahl Teilnehmer in `for` (wie save_purchase).
const maxForParticipants = 50;

class PurchaseLine {
  final String title;
  final int lineCents;
  final num quantity;
  final String kind;
  final String? productId;
  /// Warengruppe (ItemIcons-ID, z. B. "obst"), null bei Pfand & Co.
  final String? category;
  /// Wer die Position trägt (Schritt B): leer = alle (nach Gewichten),
  /// sonst zu gleichen Teilen genau diese Teilnehmer.
  final Set<String> forParticipants;
  /// Einheit der Menge (LineUnit), null = unbekannt/Stück.
  final String? unit;
  /// Preis je Einheit in 1/1000 € (z. B. 1799 = 1,799 €/l), null = unbekannt.
  final int? unitPriceMills;

  const PurchaseLine({
    required this.title,
    required this.lineCents,
    this.quantity = 1,
    this.kind = LineKind.artikel,
    this.productId,
    this.category,
    this.forParticipants = const {},
    this.unit,
    this.unitPriceMills,
  });

  /// Genau ein Träger, sonst null (geteilt oder mehrere).
  String? get forParticipant => forParticipants.length == 1 ? forParticipants.first : null;

  bool get isAssigned => forParticipants.isNotEmpty;

  PurchaseLine copyWith({
    String? title,
    int? lineCents,
    num? quantity,
    String? kind,
    Set<String>? forParticipants,
    Object? unit = _keep,
    Object? unitPriceMills = _keep,
    Object? category = _keep,
  }) =>
      PurchaseLine(
        title: title ?? this.title,
        lineCents: lineCents ?? this.lineCents,
        quantity: quantity ?? this.quantity,
        kind: kind ?? this.kind,
        productId: productId,
        category: identical(category, _keep) ? this.category : category as String?,
        forParticipants: forParticipants ?? this.forParticipants,
        unit: identical(unit, _keep) ? this.unit : unit as String?,
        unitPriceMills: identical(unitPriceMills, _keep) ? this.unitPriceMills : unitPriceMills as int?,
      );

  /// `for` im JSON: fehlt = alle, String = eine Person, Liste = mehrere.
  static Object? forToJson(Set<String> ids) {
    if (ids.isEmpty) return null;
    if (ids.length == 1) return ids.first;
    return (ids.toList()..sort());
  }

  static Set<String> forFromJson(Object? raw) {
    if (raw is String) return raw.isEmpty ? const {} : {raw};
    if (raw is List) {
      return raw.where((e) => e != null).map((e) => e.toString()).where((s) => s.isNotEmpty).take(maxForParticipants).toSet();
    }
    return const {};
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'line_cents': lineCents,
        'quantity': quantity,
        'kind': kind,
        if (productId != null) 'product_id': productId,
        if (category != null) 'category': category,
        if (forParticipants.isNotEmpty) 'for': forToJson(forParticipants),
        if (unit != null) 'unit': unit,
        if (unitPriceMills != null) 'unit_price_mills': unitPriceMills,
      };

  factory PurchaseLine.fromJson(Map<String, dynamic> j) => PurchaseLine(
        title: (j['title'] ?? '').toString(),
        lineCents: (j['line_cents'] as num?)?.toInt() ?? 0,
        quantity: (j['quantity'] as num?) ?? 1,
        kind: LineKind.all.contains(j['kind']) ? j['kind'] as String : LineKind.artikel,
        productId: j['product_id']?.toString(),
        category: j['category']?.toString(),
        forParticipants: forFromJson(j['for']),
        unit: LineUnit.all.contains(j['unit']) ? j['unit'] as String : null,
        unitPriceMills: (j['unit_price_mills'] as num?)?.round(),
      );

  /// Menge × Preis je Einheit für die Anzeige, z. B. „45,32 l × 1,799 €/l“,
  /// „0,452 kg × 2,99 €/kg“ oder „2 × 0,99 €“. null, wenn es nichts zu zeigen gibt.
  String? get amountLabel {
    final u = unit;
    final measured = u != null && u != LineUnit.stk;
    if (measured) {
      final q = '${germanNumber(quantity)} $u';
      if (unitPriceMills == null) return q;
      return '$q × ${millsLabel(unitPriceMills!)}/$u';
    }
    // Stück: nur bei Menge ≠ 1 interessant
    if (quantity == 1 || quantity <= 0) return null;
    // Ohne Angabe vom Bon: aus dem Zeilenbetrag, auf 1/10 Cent gerundet
    final mills = unitPriceMills ?? (lineCents.abs() * 10 / quantity).round();
    return '${germanNumber(quantity)} × ${millsLabel(mills)}';
  }

  /// Zahl im deutschen Format, höchstens 3 Nachkommastellen, ohne Nullen am Ende.
  static String germanNumber(num v) {
    var s = v.toStringAsFixed(3);
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
    return s.replaceAll('.', ',');
  }

  /// Betrag in 1/1000 €: 3 Nachkommastellen nur, wenn nötig („1,799 €“, „2,99 €“).
  static String millsLabel(int mills) {
    final neg = mills < 0;
    final a = mills.abs();
    final euros = a ~/ 1000;
    final rest = a % 1000;
    final frac = rest % 10 == 0 ? (rest ~/ 10).toString().padLeft(2, '0') : rest.toString().padLeft(3, '0');
    return '${neg ? '-' : ''}$euros,$frac €';
  }
}

/// Markiert „nicht ändern“ in copyWith (damit null gesetzt werden kann).
const Object _keep = Object();

/// Stand gegenüber dem Server.
enum SyncState {
  /// Auf dem Server gespeichert.
  synced,
  /// Nur auf dem Gerät, wird gesendet, sobald es geht (oder ohne Konto: bleibt lokal).
  pending,
  /// Der Server hat abgelehnt; bleibt sichtbar, damit nichts verloren geht.
  rejected,
}

class Purchase {
  final String id;
  final String? householdId;
  final String? paidBy;
  final DateTime boughtOn;
  final String chain;
  /// Händler im Klartext (≤ 60 Zeichen), z. B. „Aral“ oder ein Laden bei chain = other.
  final String? merchant;
  final String? storeId;
  final int totalCents;
  /// bon, ebon, manuell, einkauf
  final String source;
  final Map<String, num>? weights;
  final Map<String, int>? shares;
  final int? splitVersion;
  final List<PurchaseLine> lines;
  final String? note;
  final String? createdBy;
  final String? updatedBy;
  final DateTime updatedAt;
  final bool deleted;

  // Nur lokal
  final SyncState sync;
  final String? syncError;
  /// Der Server hat das Löschen abgelehnt: Der Beleg gilt weiter.
  final bool deleteFailed;

  const Purchase({
    required this.id,
    this.householdId,
    this.paidBy,
    required this.boughtOn,
    required this.chain,
    this.merchant,
    this.storeId,
    required this.totalCents,
    this.source = 'bon',
    this.weights,
    this.shares,
    this.splitVersion,
    required this.lines,
    this.note,
    this.createdBy,
    this.updatedBy,
    required this.updatedAt,
    this.deleted = false,
    this.sync = SyncState.pending,
    this.syncError,
    this.deleteFailed = false,
  });

  bool get isPersonal => householdId == null;

  int get linesSum => lines.fold(0, (a, l) => a + l.lineCents);

  /// householdId, paidBy, merchant, weights, shares, splitVersion: weglassen =
  /// unverändert, ausdrücklich `null` = leeren.
  Purchase copyWith({
    String? id,
    List<PurchaseLine>? lines,
    int? totalCents,
    String? note,
    bool? deleted,
    SyncState? sync,
    String? syncError,
    bool clearSyncError = false,
    bool? deleteFailed,
    DateTime? updatedAt,
    Object? householdId = _keep,
    Object? paidBy = _keep,
    Object? merchant = _keep,
    Object? weights = _keep,
    Object? shares = _keep,
    Object? splitVersion = _keep,
  }) =>
      Purchase(
        id: id ?? this.id,
        householdId: identical(householdId, _keep) ? this.householdId : householdId as String?,
        paidBy: identical(paidBy, _keep) ? this.paidBy : paidBy as String?,
        boughtOn: boughtOn,
        chain: chain,
        merchant: identical(merchant, _keep) ? this.merchant : merchant as String?,
        storeId: storeId,
        totalCents: totalCents ?? this.totalCents,
        source: source,
        weights: identical(weights, _keep) ? this.weights : weights as Map<String, num>?,
        shares: identical(shares, _keep) ? this.shares : shares as Map<String, int>?,
        splitVersion: identical(splitVersion, _keep) ? this.splitVersion : splitVersion as int?,
        lines: lines ?? this.lines,
        note: note ?? this.note,
        createdBy: createdBy,
        updatedBy: updatedBy,
        updatedAt: updatedAt ?? this.updatedAt,
        deleted: deleted ?? this.deleted,
        sync: sync ?? this.sync,
        syncError: clearSyncError ? null : (syncError ?? this.syncError),
        deleteFailed: deleteFailed ?? this.deleteFailed,
      );

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Was an save_purchase geht (ohne Stempel und lokale Felder).
  Map<String, dynamic> toServer() => {
        'id': id,
        if (householdId != null) 'household_id': householdId,
        if (paidBy != null) 'paid_by': paidBy,
        'bought_on': _date(boughtOn),
        'chain': chain,
        if (merchant != null && merchant!.isNotEmpty) 'merchant': merchant,
        if (storeId != null) 'store_id': storeId,
        'total_cents': totalCents,
        'source': source,
        if (weights != null) 'weights': weights,
        if (shares != null) 'shares': shares,
        if (splitVersion != null) 'split_version': splitVersion,
        'items': lines.map((l) => l.toJson()).toList(),
        if (note != null && note!.isNotEmpty) 'note': note,
      };

  /// Lokale Ablage: Serverfelder plus Stempel und Sync-Stand.
  Map<String, dynamic> toJson() => {
        ...toServer(),
        if (createdBy != null) 'created_by': createdBy,
        if (updatedBy != null) 'updated_by': updatedBy,
        'updated_at': updatedAt.toIso8601String(),
        if (deleted) 'deleted': true,
        'sync': sync.name,
        if (syncError != null) 'sync_error': syncError,
        if (deleteFailed) 'delete_failed': true,
      };

  /// Aus lokaler Ablage oder einer Serverzeile (purchases).
  factory Purchase.fromJson(Map<String, dynamic> j, {SyncState? sync}) {
    Map<String, T>? mapOf<T>(Object? raw, T Function(num) conv) =>
        raw is Map ? raw.map((k, v) => MapEntry(k.toString(), conv(v as num))) : null;
    return Purchase(
      id: j['id'].toString(),
      householdId: j['household_id']?.toString(),
      paidBy: j['paid_by']?.toString(),
      boughtOn: DateTime.parse(j['bought_on'].toString()),
      chain: (j['chain'] ?? 'other').toString(),
      merchant: j['merchant']?.toString(),
      storeId: j['store_id']?.toString(),
      totalCents: (j['total_cents'] as num).toInt(),
      source: (j['source'] ?? 'bon').toString(),
      weights: mapOf<num>(j['weights'], (v) => v),
      shares: mapOf<int>(j['shares'], (v) => v.toInt()),
      splitVersion: (j['split_version'] as num?)?.toInt(),
      lines: ((j['items'] as List?) ?? const [])
          .whereType<Map>()
          .map((m) => PurchaseLine.fromJson(m.cast<String, dynamic>()))
          .toList(),
      note: j['note']?.toString(),
      createdBy: j['created_by']?.toString(),
      updatedBy: j['updated_by']?.toString(),
      updatedAt: DateTime.tryParse(j['updated_at']?.toString() ?? '') ?? DateTime.now(),
      deleted: j['deleted'] == true || j['deleted_at'] != null,
      sync: sync ?? SyncState.values.firstWhere((s) => s.name == j['sync'], orElse: () => SyncState.pending),
      syncError: j['sync_error']?.toString(),
      deleteFailed: j['delete_failed'] == true,
    );
  }
}
