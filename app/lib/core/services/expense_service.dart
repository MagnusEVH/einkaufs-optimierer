// app/lib/core/services/expense_service.dart
//
// Ausgabenbuch (Plan „Kosten teilen und Ausgaben“, Schritt A):
// - PurchaseBuilder: Bon (ImportBatch) → Einkauf mit Endpreis und Positionen.
// - ExpensesController: sofort lokal speichern, dann über eine Warteschlange
//   zum Server (save_purchase). Ohne Konto bleibt alles lokal und wird beim
//   Anmelden hochgeladen. Vom Server abgelehnte Einkäufe bleiben als
//   „nicht gespeichert“ sichtbar, statt zu verschwinden.
//
// Schritt A kennt nur das persönliche Buch; Gruppen kommen mit Schritt B.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/purchase.dart';
import 'expense_stats.dart';
import 'item_icons.dart';
import 'offer_import_service.dart';
import 'preferences_storage.dart';
import 'supabase_service.dart';
import 'telemetry.dart';

/// Bon → Einkauf.
class PurchaseBuilder {
  PurchaseBuilder._();

  static const _uuid = Uuid();
  // Fester Namensraum: derselbe Bon ergibt dieselbe ID (zweimal übernehmen verdoppelt nichts)
  static const _namespace = '6f1d3c3e-6c1e-4b8e-9a51-0b1f6b2a7c11';

  /// [owner] = angemeldetes Konto (sonst null): geht in die ID ein, damit zwei
  /// Konten mit demselben Bon nicht auf dieselbe Zeile treffen.
  static Purchase fromReceipt(ImportBatch batch, {String? owner, DateTime? now}) {
    final byTitle = {for (final c in batch.candidates) c.title: c};
    final lines = <PurchaseLine>[];

    final raw = batch.receiptLines;
    if (raw != null && raw.isNotEmpty) {
      for (final m in raw) {
        final title = (m['title'] ?? '').toString().trim();
        final cents = (m['line_cents'] as num?)?.toInt();
        if (cents == null || cents == 0) continue;
        final kind = LineKind.all.contains(m['kind']) && m['kind'] != LineKind.differenz ? m['kind'] as String : LineKind.unbekannt;
        final product = kind == LineKind.artikel ? byTitle[title]?.product : null;
        // Universelle Bons (z. B. Tanken): Menge mit Einheit und Preis je Einheit
        final unit = LineUnit.all.contains(m['unit']) ? m['unit'] as String : null;
        final mills = (m['unit_price_mills'] as num?)?.round();
        lines.add(PurchaseLine(
          title: _clip(title.isEmpty ? LineKind.label(kind) : title),
          lineCents: cents,
          quantity: (m['quantity'] as num?) ?? 1,
          kind: kind,
          productId: product?.id,
          // Kraftstoff vom Tankbeleg behält seine Kategorie (Auswertung „Tanken“)
          category: kind != LineKind.artikel
              ? null
              : m['category'] == ExpenseStats.fuelId
                  ? ExpenseStats.fuelId
                  : ItemIcons.categoryFor(title, product: product).id,
          unit: unit,
          unitPriceMills: mills != null && mills > 0 ? mills : null,
        ));
      }
    } else {
      // Ältere Bon-Seite (Version 1): nur Stückpreise, keine Mengen
      for (final c in batch.candidates) {
        lines.add(PurchaseLine(
          title: _clip(c.title),
          lineCents: c.priceCents,
          productId: c.product?.id,
          category: ItemIcons.categoryFor(c.title, product: c.product).id,
        ));
      }
    }

    final sum = lines.fold<int>(0, (a, l) => a + l.lineCents);
    final total = batch.receiptTotalCents ?? sum;
    if (total != sum) {
      // Endpreis zählt (Entscheidung E9): Differenz als eigene, geteilte Zeile
      lines.add(PurchaseLine(title: LineKind.label(LineKind.differenz), lineCents: total - sum, kind: LineKind.differenz));
    }

    final day = DateTime(batch.validFrom.year, batch.validFrom.month, batch.validFrom.day);
    final key = '${owner ?? 'lokal'}|${batch.chain.name}|${day.toIso8601String()}|$total|${lines.map((l) => '${l.title}:${l.lineCents}').join(',')}';
    return Purchase(
      id: _uuid.v5(_namespace, key),
      boughtOn: day,
      chain: batch.chain.name,
      merchant: batch.receiptMerchant,
      totalCents: total,
      source: batch.sourceUrl == 'ebon' ? 'ebon' : 'bon',
      lines: lines,
      updatedAt: now ?? DateTime.now(),
    );
  }

  /// ID für das Buch [book] (null = persönlich). Liegt derselbe Bon schon in
  /// einem anderen Buch, bekommt er hier eine eigene, sonst lehnt der Server ihn
  /// ab. Noch einmal im selben Buch ergibt wieder dieselbe ID.
  static String idForBook(String id, String? book, Iterable<Purchase> existing) {
    final own = _uuid.v5(_namespace, '$id|${book ?? 'persönlich'}');
    final taken = existing.any((p) => p.id == own || (p.id == id && p.householdId != book));
    return taken ? own : id;
  }

  static String _clip(String s) => s.length > 120 ? s.substring(0, 120) : s;
}

/// Der Server hat den Einkauf abgelehnt (Prüfung in save_purchase).
class ExpenseRejected implements Exception {
  final String message;
  const ExpenseRejected(this.message);
  @override
  String toString() => message;
}

/// Server-Zugang, austauschbar für Tests.
abstract class ExpenseRemote {
  /// Angemeldetes Konto, sonst null (dann nur lokal).
  String? get userId;
  Stream<void> get changes;
  Future<Map<String, dynamic>> save(Map<String, dynamic> purchase);
  Future<void> delete(String id);
  /// Alle Einkäufe, die das Konto sehen darf: persönliches Buch und die
  /// Bücher seiner Gruppen (begrenzt der Server per RLS).
  Future<List<Map<String, dynamic>>> fetchVisible();
}

class SupabaseExpenseRemote implements ExpenseRemote {
  @override
  String? get userId => SupabaseService.isSignedIn ? SupabaseService.currentUser!.id : null;

  @override
  Stream<void> get changes => SupabaseService.authChanges.map((_) {});

  SupabaseClient get _c => SupabaseService.client!;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (e) {
      // Nur inhaltliche Ablehnungen (Prüfung in save_purchase, Rechte) bleiben
      // als „nicht gespeichert“ stehen. Abgelaufene Anmeldung, Serverfehler und
      // die Drossel gelten als vorübergehend: später automatisch erneut.
      if (isRejection(e.code)) throw ExpenseRejected(e.message);
      rethrow;
    }
  }

  /// Postgres-Fehlercodes, bei denen erneutes Senden nichts ändert.
  @visibleForTesting
  static bool isRejection(String? code) =>
      code != null && (code.startsWith('22') || code.startsWith('23') || code == '42501');

  @override
  Future<Map<String, dynamic>> save(Map<String, dynamic> purchase) => _guard(() async {
        final r = await _c.rpc('save_purchase', params: {'p': purchase});
        return (r as Map).cast<String, dynamic>();
      });

  @override
  Future<void> delete(String id) => _guard(() => _c.rpc('delete_purchase', params: {'p_id': id}));

  @override
  Future<List<Map<String, dynamic>>> fetchVisible() async {
    final uid = userId;
    if (uid == null) return const [];
    return allPages((from, to) async {
      final rows = await _c
          .from('purchases')
          .select()
          .isFilter('deleted_at', null)
          .order('bought_on', ascending: false)
          .order('id')
          .range(from, to);
      return rows.map((r) => r.cast<String, dynamic>()).toList();
    });
  }

  /// Supabase liefert höchstens 1000 Zeilen je Abfrage, ohne Fehler. Fehlende
  /// Belege würden den Saldo still verfälschen, also Seite für Seite holen.
  @visibleForTesting
  static Future<List<Map<String, dynamic>>> allPages(
      Future<List<Map<String, dynamic>>> Function(int from, int to) page) async {
    const size = 1000;
    final byId = <String, Map<String, dynamic>>{};
    for (var from = 0;; from += size) {
      final rows = await page(from, from + size - 1);
      for (final r in rows) {
        byId[r['id'].toString()] = r;
      }
      if (rows.length < size) return byId.values.toList();
    }
  }
}

final expenseRemoteProvider = Provider<ExpenseRemote>((ref) => SupabaseExpenseRemote());

/// Schalter E7: Bon automatisch als Ausgabe speichern (Standard an).
class ExpenseSettings {
  ExpenseSettings._();
  static const _key = 'expense_auto_save_v1';

  static Future<bool> autoSave() async => await PreferencesStorage.loadJson(_key) != false;
  static Future<void> setAutoSave(bool on) => PreferencesStorage.saveJson(_key, on);
}

class ExpensesState {
  final List<Purchase> all;
  final bool loaded;
  const ExpensesState({this.all = const [], this.loaded = false});

  /// Sichtbare Einkäufe, neueste zuerst.
  List<Purchase> get visible => all.where((p) => !p.deleted).toList()
    ..sort((a, b) {
      final d = b.boughtOn.compareTo(a.boughtOn);
      return d != 0 ? d : b.updatedAt.compareTo(a.updatedAt);
    });

  int get unsaved => all.where((p) => !p.deleted && p.sync == SyncState.rejected && !p.deleteFailed).length;

  /// Belege, deren Löschen der Server abgelehnt hat.
  int get undeleted => all.where((p) => !p.deleted && p.sync == SyncState.rejected && p.deleteFailed).length;

  /// Sichtbare Einkäufe eines Buchs: null = persönlich, sonst die Gruppe.
  List<Purchase> inBook(String? householdId) =>
      visible.where((p) => householdId == null ? p.householdId == null : p.householdId == householdId).toList();
}

final expensesProvider = NotifierProvider<ExpensesController, ExpensesState>(ExpensesController.new);

class ExpensesController extends Notifier<ExpensesState> {
  static const _localKey = 'purchases_v1_local';
  static String _keyFor(String? uid) => uid == null ? _localKey : 'purchases_v1_$uid';

  late ExpenseRemote _remote;
  String? _uid;
  Future<void>? _loading;
  bool _syncing = false;
  bool _syncAgain = false;

  /// Serverfassung der Belege, deren Änderung oder Löschen abgelehnt wurde
  /// (Stand des letzten Abgleichs). Sie zählt nicht mit, siehe [discard].
  Map<String, Purchase> _serverVersions = const {};

  @override
  ExpensesState build() {
    _remote = ref.watch(expenseRemoteProvider);
    final sub = _remote.changes.listen((_) {
      if (_remote.userId != _uid) _loading = _load();
    });
    ref.onDispose(sub.cancel);
    _loading = _load();
    return const ExpensesState();
  }

  /// Wartet, bis der lokale Stand geladen ist (Tests, erster Aufruf).
  Future<void> ready() => _loading ?? Future.value();

  Future<List<Purchase>> _read(String key) async {
    final raw = await PreferencesStorage.loadJson(key);
    if (raw is! List) return [];
    final out = <Purchase>[];
    for (final m in raw.whereType<Map>()) {
      try {
        out.add(Purchase.fromJson(m.cast<String, dynamic>()));
      } catch (e) {
        debugPrint('[Expenses] Eintrag übersprungen: $e');
      }
    }
    return out;
  }

  /// Je ID ein Eintrag, die eigene, nicht gespeicherte Fassung geht vor.
  /// Frühere Versionen haben nach einer Ablehnung beide Fassungen abgelegt.
  static List<Purchase> _onePerId(List<Purchase> list) {
    final byId = <String, Purchase>{};
    for (final p in list) {
      final known = byId[p.id];
      if (known == null || (known.sync == SyncState.synced && p.sync != SyncState.synced)) byId[p.id] = p;
    }
    return byId.values.toList();
  }

  Future<void> _persist() => PreferencesStorage.saveJson(_keyFor(_uid), state.all.map((p) => p.toJson()).toList());

  /// Läuft der Abgleich noch für dasselbe Konto? (Abmelden/Wechsel mittendrin)
  bool _same(String runUid) => _remote.userId == runUid && _uid == runUid;

  Future<void> _load() async {
    _uid = _remote.userId;
    _serverVersions = const {};
    var list = _onePerId(await _read(_keyFor(_uid)));
    if (_uid != null) {
      // Ohne Konto erfasste Ausgaben gehen beim Anmelden ins persönliche Buch
      final local = await _read(_localKey);
      if (local.isNotEmpty) {
        final ids = list.map((p) => p.id).toSet();
        list = [...list, ...local.where((p) => !ids.contains(p.id)).map((p) => p.copyWith(sync: SyncState.pending))];
        await PreferencesStorage.saveJson(_localKey, const []);
      }
    }
    state = ExpensesState(all: list, loaded: true);
    await _persist();
    await sync();
  }

  /// Neuer oder geänderter Einkauf: sofort lokal, dann zum Server.
  Future<void> save(Purchase p) async {
    await ready();
    final next = p.copyWith(
        sync: SyncState.pending, clearSyncError: true, deleteFailed: false, updatedAt: DateTime.now());
    state = ExpensesState(all: [next, ...state.all.where((x) => x.id != p.id)], loaded: true);
    await _persist();
    Telemetry.track('expense_saved', props: {'lines': p.lines.length});
    await sync();
  }

  Future<void> delete(String id) async {
    await ready();
    final p = state.all.where((x) => x.id == id).firstOrNull;
    if (p == null) return;
    // Ohne Konto: einfach weg. Mit Konto immer auch auf dem Server löschen,
    // denn ein Senden kann gerade unterwegs sein (Löschen ist dort ein No-op,
    // falls er nie ankam).
    final localOnly = _remote.userId == null;
    state = ExpensesState(
      all: localOnly
          ? state.all.where((x) => x.id != id).toList()
          : state.all.map((x) => x.id == id ? x.copyWith(deleted: true, deleteFailed: false, sync: SyncState.pending, clearSyncError: true) : x).toList(),
      loaded: true,
    );
    await _persist();
    await sync();
  }

  /// Serverfassung eines abgelehnten Belegs, null = dort nicht (bekannt).
  Purchase? serverVersion(String id) => _serverVersions[id];

  /// Abgelehnte Änderung aufgeben: Es gilt wieder die Fassung vom Server.
  Future<void> discard(String id) async {
    final server = _serverVersions[id];
    final own = state.all.where((x) => x.id == id).firstOrNull;
    if (server == null || own?.sync != SyncState.rejected) return;
    _replace(server);
    await _persist();
  }

  /// Abgelehnten Einkauf erneut senden, abgelehntes Löschen erneut versuchen.
  Future<void> retry(String id) async {
    if (state.all.any((x) => x.id == id && x.deleteFailed)) return delete(id);
    state = ExpensesState(
      all: state.all.map((x) => x.id == id ? x.copyWith(sync: SyncState.pending, clearSyncError: true) : x).toList(),
      loaded: true,
    );
    await _persist();
    await sync();
  }

  void _replace(Purchase p) {
    state = ExpensesState(all: state.all.map((x) => x.id == p.id ? p : x).toList(), loaded: true);
  }

  /// Warteschlange senden, dann Serverstand holen. Ohne Konto: nichts.
  Future<void> sync() async {
    final runUid = _remote.userId;
    if (runUid == null || runUid != _uid) return;
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _syncAgain = false;
        if (!await _flush(runUid)) return; // offline oder Konto gewechselt
        if (!await _pull(runUid)) return;
      } while (_syncAgain);
    } finally {
      _syncing = false;
      // Nur in den Speicher des Kontos schreiben, für das der Lauf galt
      if (_uid == runUid) await _persist();
    }
  }

  /// Belege eines Buchs nach einem Abgleich. Ohne Netz der bekannte Stand.
  Future<List<Purchase>> syncedBook(String? householdId) async {
    await sync();
    return state.inBook(householdId);
  }

  /// Ersetzt den lokalen Eintrag nur, wenn er seit dem Senden unverändert ist
  /// (sonst gewinnt die neuere lokale Änderung, z. B. Löschen).
  bool _replaceIfUnchanged(Purchase sent, Purchase next) {
    final now = state.all.where((x) => x.id == sent.id).firstOrNull;
    if (now == null || now.updatedAt != sent.updatedAt || now.deleted != sent.deleted) {
      _syncAgain = true;
      return false;
    }
    _replace(next);
    return true;
  }

  Future<bool> _flush(String runUid) async {
    for (final p in state.all.where((x) => x.sync == SyncState.pending).toList()) {
      if (!_same(runUid)) return false;
      try {
        if (p.deleted) {
          await _remote.delete(p.id);
          if (!_same(runUid)) return false;
          state = ExpensesState(all: state.all.where((x) => x.id != p.id).toList(), loaded: true);
        } else {
          final row = await _remote.save(p.toServer());
          if (!_same(runUid)) return false;
          _replaceIfUnchanged(p, Purchase.fromJson(row, sync: SyncState.synced));
        }
      } on ExpenseRejected catch (e) {
        if (!_same(runUid)) return false;
        // Abgelehntes Löschen: Der Beleg gilt weiter, also wieder zeigen
        _replaceIfUnchanged(
            p, p.copyWith(deleted: false, deleteFailed: p.deleted, sync: SyncState.rejected, syncError: e.message));
      } catch (e) {
        debugPrint('[Expenses] Offline, später erneut: $e');
        return false;
      }
    }
    return true;
  }

  Future<bool> _pull(String runUid) async {
    List<Map<String, dynamic>> rows;
    try {
      rows = await _remote.fetchVisible();
    } catch (e) {
      debugPrint('[Expenses] Laden fehlgeschlagen: $e');
      return false;
    }
    if (!_same(runUid)) return false;
    final server = {for (final r in rows) r['id'].toString(): Purchase.fromJson(r, sync: SyncState.synced)};
    final next = <Purchase>[];
    final kept = <String, Purchase>{};
    for (final p in state.all) {
      if (p.sync != SyncState.synced) {
        // Eigene, noch nicht gesendete Änderung geht vor. Die Serverfassung
        // kommt nicht zusätzlich in die Liste, sonst zählt der Beleg doppelt.
        final theirs = server.remove(p.id);
        if (theirs != null) kept[p.id] = theirs;
        if (!p.deleteFailed) {
          next.add(p);
        } else if (theirs != null) {
          next.add(theirs.copyWith(sync: p.sync, syncError: p.syncError, deleteFailed: true));
        }
        // Löschen abgelehnt, aber inzwischen anderswo gelöscht → weg
      } else if (server.containsKey(p.id)) {
        next.add(server.remove(p.id)!);
      }
      // synced, aber nicht mehr auf dem Server: anderswo gelöscht → weg
    }
    next.addAll(server.values);
    _serverVersions = kept;
    state = ExpensesState(all: next, loaded: true);
    return true;
  }
}
