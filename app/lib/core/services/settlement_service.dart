// app/lib/core/services/settlement_service.dart
//
// Ausgleichszahlungen einer Gruppe („Ben hat Anna 23,40 € gegeben“), Tabelle
// public.settlements. Nur mit Konto und Netz: Speichern über save_settlement,
// Löschen über delete_settlement (Prüfungen auf dem Server). Salden und
// „wer zahlt wem“ rechnet SplitCalculator aus Belegen und Ausgleichen.

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/purchase.dart';
import '../models/settlement.dart';
import '../theme/app_theme.dart' show euro;
import 'split_calculator.dart';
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
  return _parse(rows);
});

List<Settlement> _parse(List<Map<String, dynamic>> rows) =>
    rows.map((r) => Settlement.fromJson(r, sync: SyncState.synced)).toList();

/// Der Stand hat sich seit der Anzeige geändert, es wurde nichts eingetragen.
class SettlementOutdated implements Exception {
  final String message;
  const SettlementOutdated(this.message);
  @override
  String toString() => message;
}

class SettlementActions {
  SettlementActions._();

  /// Laufendes Eintragen je Gruppe: Das nächste wartet und sieht dann dessen Ergebnis.
  static final _running = <String, Future<void>>{};

  /// Neuen Ausgleich speichern, vorher den aktuellen Stand holen. Wirft
  /// [SettlementOutdated], wenn die Schuld inzwischen ausgeglichen ist, sonst
  /// bei Fehlern (Netz, Prüfung). Die Oberfläche zeigt die Meldung.
  ///
  /// [shownPurchases], [shownSettlements]: Stand, den der Nutzer beim Tippen sah.
  /// [reloadPurchases]: aktuelle Belege der Gruppe, null = [shownPurchases].
  /// [wholeDebt]: „Erledigt“ über die ganze Schuld statt frei eingegebener Betrag.
  ///
  /// Tippen zwei Handys im selben Augenblick, sieht keines den Ausgleich des
  /// anderen. Das kann nur der Server verhindern.
  static Future<Settlement> add(
    WidgetRef ref, {
    required String householdId,
    required String from,
    required String to,
    required int amountCents,
    required List<Purchase> shownPurchases,
    required List<Settlement> shownSettlements,
    Future<List<Purchase>> Function()? reloadPurchases,
    bool wholeDebt = false,
    DateTime? on,
    String? note,
  }) async {
    // Der Container überlebt, wenn die Seite während des Sendens verlassen wird
    final container = ProviderScope.containerOf(ref.context, listen: false);
    final before = _running[householdId];
    final done = Completer<void>();
    _running[householdId] = done.future;
    try {
      await before;
      final remote = container.read(settlementRemoteProvider);
      final purchases = await reloadPurchases?.call() ?? shownPurchases;
      final settlements = _parse(await remote.fetch(householdId));
      final problem = outdated(
        from: from,
        to: to,
        amountCents: amountCents,
        shownPurchases: shownPurchases,
        shownSettlements: shownSettlements,
        purchases: purchases,
        settlements: settlements,
        wholeDebt: wholeDebt,
      );
      if (problem != null) {
        container.invalidate(settlementsProvider(householdId));
        throw SettlementOutdated(problem);
      }
      final s = Settlement(
        id: const Uuid().v4(),
        householdId: householdId,
        fromParticipant: from,
        toParticipant: to,
        amountCents: amountCents,
        settledOn: on ?? DateTime.now(),
        note: note?.trim().isEmpty ?? true ? null : note!.trim(),
      );
      final row = await remote.save(s.toServer());
      container.invalidate(settlementsProvider(householdId));
      return Settlement.fromJson(row, sync: SyncState.synced);
    } finally {
      done.complete();
      if (identical(_running[householdId], done.future)) _running.remove(householdId);
    }
  }

  /// Passt der Ausgleich noch zum aktuellen Stand? null = eintragen, sonst die
  /// Meldung. Was der Nutzer schon beim Tippen sah, hält ihn nicht auf: Wer
  /// bewusst mehr zahlt oder denselben Betrag noch einmal, darf das.
  @visibleForTesting
  static String? outdated({
    required String from,
    required String to,
    required int amountCents,
    required Iterable<Purchase> shownPurchases,
    required Iterable<Settlement> shownSettlements,
    required Iterable<Purchase> purchases,
    required Iterable<Settlement> settlements,
    bool wholeDebt = false,
  }) {
    final openBefore = _open(from, to, shownPurchases, shownSettlements);
    final openNow = _open(from, to, purchases, settlements);
    final known = {for (final s in shownSettlements) s.id};
    final added = settlements
        .where((s) =>
            !s.deleted &&
            !known.contains(s.id) &&
            s.fromParticipant == from &&
            s.toParticipant == to &&
            (wholeDebt || s.amountCents == amountCents))
        .firstOrNull;
    final fitsNoMore = amountCents <= openBefore && amountCents > openNow;
    if (added == null && !fitsNoMore) return null;
    if (openNow == 0) return 'Das ist schon ausgeglichen. Es wurde nichts eingetragen.';
    if (fitsNoMore) return 'Der Stand hat sich geändert. Offen sind noch ${euro(openNow)}. Es wurde nichts eingetragen.';
    return '${euro(added!.amountCents)} wurden gerade schon eingetragen. Bitte prüfe den neuen Stand.';
  }

  /// So viel kann [from] an [to] zahlen, ohne dass sich eine Schuld umdreht.
  static int _open(String from, String to, Iterable<Purchase> purchases, Iterable<Settlement> settlements) {
    final b = SplitCalculator.balances(purchases: purchases, settlements: settlements);
    return max(0, min(-(b[from] ?? 0), b[to] ?? 0));
  }

  static Future<void> remove(WidgetRef ref, Settlement s) async {
    await ref.read(settlementRemoteProvider).delete(s.id);
    ref.invalidate(settlementsProvider(s.householdId));
  }
}

/// Fehlermeldung vom Server lesbar machen.
String settlementError(Object e) {
  if (e is SettlementOutdated) return e.message;
  if (e is PostgrestException) return e.message;
  return 'Keine Verbindung. Bitte später erneut versuchen.';
}
