// app/lib/core/models/settlement.dart
//
// Ausgleichszahlung in einer Gruppe (Plan „Kosten teilen und Ausgaben“,
// Schritt B): [fromParticipant] hat [toParticipant] [amountCents] gezahlt
// (bar, Überweisung …). Tabelle public.settlements. Geld in ganzen Cent.

import 'purchase.dart' show SyncState;

class Settlement {
  final String id;
  final String householdId;
  final String fromParticipant;
  final String toParticipant;
  final int amountCents;
  final DateTime settledOn;
  final String? note;
  final String? createdBy;
  final DateTime? createdAt;
  final bool deleted;

  // Nur lokal
  final SyncState sync;
  final String? syncError;

  const Settlement({
    required this.id,
    required this.householdId,
    required this.fromParticipant,
    required this.toParticipant,
    required this.amountCents,
    required this.settledOn,
    this.note,
    this.createdBy,
    this.createdAt,
    this.deleted = false,
    this.sync = SyncState.pending,
    this.syncError,
  });

  Settlement copyWith({
    bool? deleted,
    SyncState? sync,
    String? syncError,
    bool clearSyncError = false,
  }) =>
      Settlement(
        id: id,
        householdId: householdId,
        fromParticipant: fromParticipant,
        toParticipant: toParticipant,
        amountCents: amountCents,
        settledOn: settledOn,
        note: note,
        createdBy: createdBy,
        createdAt: createdAt,
        deleted: deleted ?? this.deleted,
        sync: sync ?? this.sync,
        syncError: clearSyncError ? null : (syncError ?? this.syncError),
      );

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Was an den Server geht (ohne Stempel und lokale Felder).
  Map<String, dynamic> toServer() => {
        'id': id,
        'household_id': householdId,
        'from_participant': fromParticipant,
        'to_participant': toParticipant,
        'amount_cents': amountCents,
        'settled_on': _date(settledOn),
        if (note != null && note!.isNotEmpty) 'note': note,
      };

  /// Lokale Ablage: Serverfelder plus Stempel und Sync-Stand.
  Map<String, dynamic> toJson() => {
        ...toServer(),
        if (createdBy != null) 'created_by': createdBy,
        if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
        if (deleted) 'deleted': true,
        'sync': sync.name,
        if (syncError != null) 'sync_error': syncError,
      };

  /// Aus lokaler Ablage oder einer Serverzeile (settlements).
  factory Settlement.fromJson(Map<String, dynamic> j, {SyncState? sync}) => Settlement(
        id: j['id'].toString(),
        householdId: j['household_id'].toString(),
        fromParticipant: j['from_participant'].toString(),
        toParticipant: j['to_participant'].toString(),
        amountCents: (j['amount_cents'] as num).toInt(),
        settledOn: DateTime.parse(j['settled_on'].toString()),
        note: j['note']?.toString(),
        createdBy: j['created_by']?.toString(),
        createdAt: DateTime.tryParse(j['created_at']?.toString() ?? ''),
        deleted: j['deleted'] == true || j['deleted_at'] != null,
        sync: sync ?? SyncState.values.firstWhere((s) => s.name == j['sync'], orElse: () => SyncState.pending),
        syncError: j['sync_error']?.toString(),
      );
}
