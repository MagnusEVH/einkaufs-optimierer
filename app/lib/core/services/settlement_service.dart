// app/lib/core/services/settlement_service.dart
//
// Ausgleichszahlungen einer Gruppe („Ben hat Anna 23,40 € gegeben“), Tabelle
// public.settlements. Nur mit Konto und Netz: Speichern über save_settlement,
// Löschen über delete_settlement (Prüfungen auf dem Server). Salden und
// „wer zahlt wem“ rechnet SplitCalculator aus Belegen und Ausgleichen.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/purchase.dart' show SyncState;
import '../models/settlement.dart';
import 'supabase_service.dart';

/// Server-Zugang, austauschbar für Tests.
abstract class SettlementRemote {
  String? get userId;
  Future<List<Map<String, dynamic>>> fetch(String householdId);
  Future<Map<String, dynamic>> save(Map<String, dynamic> settlement);
  Future<void> delete(String id);
}

class SupabaseSettlementRemote implements SettlementRemote {
  @override
  String? get userId => SupabaseService.isSignedIn ? SupabaseService.currentUser!.id : null;

  SupabaseClient get _c => SupabaseService.client!;

  @override
  Future<List<Map<String, dynamic>>> fetch(String householdId) async {
    if (userId == null) return const [];
    final rows = await _c
        .from('settlements')
        .select()
        .eq('household_id', householdId)
        .order('settled_on', ascending: false)
        .limit(2000);
    return rows.map((r) => r.cast<String, dynamic>()).toList();
  }

  @override
  Future<Map<String, dynamic>> save(Map<String, dynamic> settlement) async {
    final r = await _c.rpc('save_settlement', params: {'p': settlement});
    return (r as Map).cast<String, dynamic>();
  }

  @override
  Future<void> delete(String id) => _c.rpc('delete_settlement', params: {'p_id': id});
}

final settlementRemoteProvider = Provider<SettlementRemote>((ref) => SupabaseSettlementRemote());

/// Ausgleiche einer Gruppe, neueste zuerst.
final settlementsProvider = FutureProvider.family<List<Settlement>, String>((ref, householdId) async {
  final rows = await ref.watch(settlementRemoteProvider).fetch(householdId);
  return rows.map((r) => Settlement.fromJson(r, sync: SyncState.synced)).toList();
});

class SettlementActions {
  SettlementActions._();

  /// Neuen Ausgleich speichern. Wirft bei Fehlern (Netz, Prüfung), die
  /// Oberfläche zeigt die Meldung.
  static Future<Settlement> add(
    WidgetRef ref, {
    required String householdId,
    required String from,
    required String to,
    required int amountCents,
    DateTime? on,
    String? note,
  }) async {
    final s = Settlement(
      id: const Uuid().v4(),
      householdId: householdId,
      fromParticipant: from,
      toParticipant: to,
      amountCents: amountCents,
      settledOn: on ?? DateTime.now(),
      note: note?.trim().isEmpty ?? true ? null : note!.trim(),
    );
    final row = await ref.read(settlementRemoteProvider).save(s.toServer());
    ref.invalidate(settlementsProvider(householdId));
    return Settlement.fromJson(row, sync: SyncState.synced);
  }

  static Future<void> remove(WidgetRef ref, Settlement s) async {
    await ref.read(settlementRemoteProvider).delete(s.id);
    ref.invalidate(settlementsProvider(s.householdId));
  }
}

/// Fehlermeldung vom Server lesbar machen.
String settlementError(Object e) {
  if (e is PostgrestException) return e.message;
  return 'Keine Verbindung. Bitte später erneut versuchen.';
}
