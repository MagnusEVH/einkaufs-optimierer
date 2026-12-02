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

class PurchaseLine {
  final String title;
  final int lineCents;
  final num quantity;
  final String kind;
  final String? productId;
  /// Warengruppe (ItemIcons-ID, z. B. "obst"), null bei Pfand & Co.
  final String? category;
  /// Teilnehmer, der die Position allein trägt (Schritt B); null = geteilt.
  final String? forParticipant;

  const PurchaseLine({
    required this.title,
    required this.lineCents,
    this.quantity = 1,
    this.kind = LineKind.artikel,
    this.productId,
    this.category,
    this.forParticipant,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'line_cents': lineCents,
        'quantity': quantity,
        'kind': kind,
        if (productId != null) 'product_id': productId,
        if (category != null) 'category': category,
        if (forParticipant != null) 'for': forParticipant,
      };

  factory PurchaseLine.fromJson(Map<String, dynamic> j) => PurchaseLine(
        title: (j['title'] ?? '').toString(),
        lineCents: (j['line_cents'] as num?)?.toInt() ?? 0,
        quantity: (j['quantity'] as num?) ?? 1,
        kind: LineKind.all.contains(j['kind']) ? j['kind'] as String : LineKind.artikel,
        productId: j['product_id']?.toString(),
        category: j['category']?.toString(),
        forParticipant: j['for']?.toString(),
      );
}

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

  const Purchase({
    required this.id,
    this.householdId,
    this.paidBy,
    required this.boughtOn,
    required this.chain,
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
  });

  bool get isPersonal => householdId == null;

  int get linesSum => lines.fold(0, (a, l) => a + l.lineCents);

  Purchase copyWith({
    List<PurchaseLine>? lines,
    int? totalCents,
    String? note,
    bool? deleted,
    SyncState? sync,
    String? syncError,
    bool clearSyncError = false,
    DateTime? updatedAt,
  }) =>
      Purchase(
        id: id,
        householdId: householdId,
        paidBy: paidBy,
        boughtOn: boughtOn,
        chain: chain,
        storeId: storeId,
        totalCents: totalCents ?? this.totalCents,
        source: source,
        weights: weights,
        shares: shares,
        splitVersion: splitVersion,
        lines: lines ?? this.lines,
        note: note ?? this.note,
        createdBy: createdBy,
        updatedBy: updatedBy,
        updatedAt: updatedAt ?? this.updatedAt,
        deleted: deleted ?? this.deleted,
        sync: sync ?? this.sync,
        syncError: clearSyncError ? null : (syncError ?? this.syncError),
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
    );
  }
}
