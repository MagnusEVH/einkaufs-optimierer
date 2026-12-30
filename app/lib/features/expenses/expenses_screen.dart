// app/lib/features/expenses/expenses_screen.dart
//
// „Ausgaben“: Monat mit Summe und Vergleich zum Vormonat, je Woche, nach Markt
// und Warengruppe, alle Belege mit Positionen (Plan „Kosten teilen und
// Ausgaben“, Schritt A). Jede Balkenzeile zeigt Name und Betrag als Text, der
// Balken ist nur die Größenordnung (eine Reihe, eine Farbe, keine Legende).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/purchase.dart';
import '../../core/services/app_links.dart';
import '../../core/services/expense_export.dart';
import '../../core/services/expense_service.dart';
import '../../core/services/expense_stats.dart';
import '../../core/services/expense_rights.dart';
import '../../core/services/household_service.dart';
import '../../core/services/item_icons.dart';
import '../../core/services/participant_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/item_icon.dart';
import '../export/export_sheet.dart';
import 'group_balance.dart';
import 'group_overview.dart';
import 'split_screen.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  /// Für Tests: Startmonat (sonst der aktuelle).
  final DateTime? today;
  const ExpensesScreen({super.key, this.today});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  late Month _month = Month.of(widget.today ?? DateTime.now());
  bool? _autoSave;

  /// Angezeigtes Buch: null = meine Ausgaben, sonst eine Gruppe.
  String? _book;

  @override
  void initState() {
    super.initState();
    ExpenseSettings.autoSave().then((v) {
      if (mounted) setState(() => _autoSave = v);
    });
    // Beim Öffnen abgleichen (Warteschlange senden, Stand anderer Geräte holen)
    Future.microtask(() => ref.read(expensesProvider.notifier).sync());
  }

  String _diffText(int now, int before, Month prev) {
    if (before == 0) return 'Im ${prev.name} nichts erfasst';
    final d = now - before;
    if (d == 0) return 'Gleich viel wie im ${prev.name}';
    return '${d > 0 ? '+' : '−'}${euro(d.abs())} gegenüber ${prev.name}';
  }

  /// Auszug fürs gerade gezeigte Buch. Bei Gruppen mit Namen, sonst stünden dort IDs.
  Future<void> _export(List<Purchase> all, Household? group) async {
    var people = const <Participant>[];
    if (group != null) {
      try {
        people = await ref.read(participantsProvider(group.id).future);
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Die Namen der Gruppe laden gerade nicht. Prüfe die Verbindung.')),
        );
        return;
      }
    }
    if (!mounted) return;
    final names = {for (final p in people) p.id: p.label};
    await showExpenseExportSheet(context, month: _month, report: (range) {
      final inRange = all.where((p) => range.contains(p.boughtOn));
      return ExpenseReport(
        book: group?.name ?? 'Meine Ausgaben',
        range: range,
        purchases: all,
        names: names,
        persons: group == null
            ? const []
            : [for (final t in groupTotals(inRange)) PersonLine(names[t.id] ?? 'Unbekannt', t.paid, t.share)],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(expensesProvider);
    final expenses = ref.read(expensesProvider.notifier);
    final households = SupabaseService.isSignedIn ? ref.watch(householdProvider).households : const <Household>[];
    final book = households.any((h) => h.id == _book) ? _book : null;
    final all = state.inBook(book);
    final inMonth = ExpenseStats.inMonth(all, _month);
    final total = ExpenseStats.total(inMonth);
    final before = ExpenseStats.total(ExpenseStats.inMonth(all, _month.previous));
    final today = Month.of(widget.today ?? DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ausgaben'),
        actions: [
          IconButton(
            key: const Key('expenses-export'),
            tooltip: 'Auszug erstellen',
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: state.loaded ? () => _export(all, book == null ? null : households.firstWhere((h) => h.id == book)) : null,
          ),
          PopupMenuButton<String>(
            key: const Key('expenses-menu'),
            onSelected: (v) async {
              if (v == 'auto') {
                final on = !(_autoSave ?? true);
                await ExpenseSettings.setAutoSave(on);
                setState(() => _autoSave = on);
              }
            },
            itemBuilder: (_) => [
              CheckedPopupMenuItem(value: 'auto', checked: _autoSave ?? true, child: const Text('Bons automatisch als Ausgabe speichern')),
            ],
          ),
        ],
      ),
      body: !state.loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.xxxl),
              children: [
                if (households.isNotEmpty) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      ChoiceChip(
                        key: const Key('expenses-book-personal'),
                        label: const Text('Meine'),
                        selected: book == null,
                        onSelected: (_) => setState(() => _book = null),
                      ),
                      for (final h in households) ...[
                        const SizedBox(width: AppSpace.s),
                        ChoiceChip(
                          key: Key('expenses-book-${h.id}'),
                          avatar: const Icon(Icons.group_outlined, size: 18),
                          label: Text(h.name),
                          selected: book == h.id,
                          onSelected: (_) => setState(() => _book = h.id),
                        ),
                      ],
                    ]),
                  ),
                  const SizedBox(height: AppSpace.s),
                ],
                Row(children: [
                  IconButton(
                    key: const Key('month-prev'),
                    tooltip: 'Vormonat',
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () => setState(() => _month = _month.previous),
                  ),
                  Expanded(child: Text(_month.label, textAlign: TextAlign.center, style: AppText.title)),
                  IconButton(
                    key: const Key('month-next'),
                    tooltip: 'Nächster Monat',
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: _month == today ? null : () => setState(() => _month = _month.next),
                  ),
                ]),
                const SizedBox(height: AppSpace.s),
                _Hero(
                  total: total,
                  diff: before == 0 ? null : total - before,
                  compare: Text(
                    '${inMonth.length} ${inMonth.length == 1 ? 'Einkauf' : 'Einkäufe'} · ${_diffText(total, before, _month.previous)}',
                    key: const Key('month-compare'),
                    style: AppText.small.copyWith(color: AppColors.primaryDark),
                  ),
                ),
                if (book != null) ...[
                  GroupOverviewCard(householdId: book, purchases: all, month: _month),
                  GroupBalanceCard(
                    householdId: book,
                    purchases: all,
                    household: households.firstWhere((h) => h.id == book),
                    reloadPurchases: () => expenses.syncedBook(book),
                  ),
                ],
                if (!SupabaseService.isSignedIn) ...[
                  const SizedBox(height: AppSpace.m),
                  const Text(
                    'Mit Konto kannst du Bons in deiner Gruppe aufteilen: Positionen auf einzelne Personen ziehen, '
                    'auf mehrere verteilen und sehen, wer wem wie viel schuldet.',
                    key: Key('expenses-group-hint'),
                    style: AppText.small,
                  ),
                ],
                if (state.unsaved > 0) ...[
                  const SizedBox(height: AppSpace.m),
                  _Notice(text: '${state.unsaved} ${state.unsaved == 1 ? 'Einkauf ist' : 'Einkäufe sind'} nicht gespeichert. Unten antippen und erneut senden.'),
                ],
                if (state.undeleted > 0) ...[
                  const SizedBox(height: AppSpace.m),
                  _Notice(text: '${state.undeleted} ${state.undeleted == 1 ? 'Einkauf ließ' : 'Einkäufe ließen'} sich nicht löschen. Unten antippen und erneut versuchen.'),
                ],
                if (inMonth.isEmpty) ...[
                  const SizedBox(height: AppSpace.xl),
                  const Text('In diesem Monat noch keine Ausgaben.', textAlign: TextAlign.center, style: AppText.body),
                  const SizedBox(height: AppSpace.xs),
                  const Text('Scanne nach dem Einkauf den Kassenbon, dann landet er hier.', textAlign: TextAlign.center, style: AppText.small),
                  const SizedBox(height: AppSpace.m),
                  Center(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.receipt_long_rounded),
                      label: const Text('Kassenbon scannen'),
                      onPressed: AppLinks.openReceiptScan,
                    ),
                  ),
                ] else ...[
                  _Section('Je Woche', ExpenseStats.byWeek(inMonth, _month), keepEmpty: true),
                  _Section('Nach Markt', ExpenseStats.byChain(inMonth)),
                  _Section('Nach Warengruppe', ExpenseStats.byCategory(inMonth)),
                  const SizedBox(height: AppSpace.l),
                  const Text('Belege', style: AppText.section),
                  const SizedBox(height: AppSpace.s),
                  for (final p in inMonth) _ReceiptTile(p),
                ],
              ],
            ),
    );
  }
}

/// Monatssumme groß auf ruhiger blauer Fläche, Trend zum Vormonat als Chip.
class _Hero extends StatelessWidget {
  final int total;
  final int? diff;
  final Widget compare;
  const _Hero({required this.total, required this.diff, required this.compare});

  @override
  Widget build(BuildContext context) {
    final d = diff;
    return Container(
      padding: const EdgeInsets.all(AppSpace.xxl),
      decoration: BoxDecoration(
        color: AppColors.primaryFaint,
        borderRadius: AppRadius.large,
        border: Border.all(color: AppColors.primarySoft),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Ausgegeben', style: AppText.small.copyWith(color: AppColors.primaryDark)),
          const Spacer(),
          if (d != null && d != 0)
            Container(
              key: const Key('month-trend'),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s, vertical: 2),
              decoration: BoxDecoration(
                color: d > 0 ? AppColors.warningSoft : AppColors.primarySoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(d > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                    size: 14, color: d > 0 ? AppColors.warning : AppColors.primary),
                const SizedBox(width: 4),
                Text('${d > 0 ? '+' : '−'}${euro(d.abs())}',
                    style: AppText.tiny.copyWith(
                      fontWeight: FontWeight.w500,
                      fontFeatures: AppText.tab,
                      color: d > 0 ? AppColors.warning : AppColors.primaryDark,
                    )),
              ]),
            ),
        ]),
        const SizedBox(height: AppSpace.xs),
        Text(euro(total), key: const Key('month-total'), style: AppText.figure.copyWith(fontSize: 34, color: AppColors.ink)),
        const SizedBox(height: AppSpace.xs),
        compare,
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  final List<Widget> children;
  const _Tile({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpace.l),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.medium, border: Border.all(color: AppColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );
}

class _Notice extends StatelessWidget {
  final String text;
  const _Notice({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpace.m),
        decoration: BoxDecoration(color: AppColors.warningSoft, borderRadius: AppRadius.medium, border: Border.all(color: AppColors.warningLine)),
        child: Row(children: [
          const Icon(Icons.cloud_off_rounded, size: 18, color: AppColors.warning),
          const SizedBox(width: AppSpace.s),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: AppColors.ink))),
        ]),
      );
}

/// Abschnitt mit Balkenzeilen. Name und Betrag stehen als Text daneben.
class _Section extends StatelessWidget {
  final String title;
  final List<Share> shares;
  final bool keepEmpty;
  const _Section(this.title, this.shares, {this.keepEmpty = false});

  @override
  Widget build(BuildContext context) {
    final rows = keepEmpty ? shares : shares.where((s) => s.cents != 0).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    final max = rows.map((s) => s.cents.abs()).fold(0, (a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.l),
      child: _Tile(children: [
        Text(title, style: AppText.section),
        const SizedBox(height: AppSpace.s),
        for (final s in rows) _BarRow(share: s, max: max),
      ]),
    );
  }
}

class _BarRow extends StatelessWidget {
  final Share share;
  final int max;
  const _BarRow({required this.share, required this.max});

  @override
  Widget build(BuildContext context) {
    final frac = max == 0 ? 0.0 : (share.cents.abs() / max).clamp(0.0, 1.0);
    return Tooltip(
      message: '${share.label}: ${euro(share.cents)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (share.icon != null) ...[ItemIcon(share.icon!, size: 15), const SizedBox(width: 6)],
            Expanded(child: Text(share.label, style: AppText.body, overflow: TextOverflow.ellipsis)),
            Text(euro(share.cents), style: AppText.price),
          ]),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, box) => Align(
              alignment: Alignment.centerLeft,
              child: Container(
                height: 6,
                width: frac == 0 ? 0 : (box.maxWidth * frac).clamp(4.0, box.maxWidth),
                // Negativ (z. B. mehr Leergut als Pfand): zurückhaltend, der Betrag steht als Text daneben
                decoration: BoxDecoration(
                  color: share.cents < 0 ? AppColors.lineStrong : AppColors.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

String _day(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.';

class _ReceiptTile extends ConsumerWidget {
  final Purchase p;
  const _ReceiptTile(this.p);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = switch (p.sync) {
      SyncState.synced => null,
      SyncState.pending => 'nur auf diesem Gerät',
      SyncState.rejected => p.deleteFailed ? 'nicht gelöscht' : 'nicht gespeichert',
    };
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        key: Key('receipt-${p.id}'),
        title: Text('${ExpenseStats.shopName(p)} · ${_day(p.boughtOn)}', style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text(
          '${p.lines.where((l) => l.kind == LineKind.artikel).length} Artikel${p.householdId != null ? ' · geteilt' : ''}${status == null ? '' : ' · $status'}',
          style: TextStyle(fontSize: 13, color: p.sync == SyncState.rejected ? AppColors.danger : AppColors.inkMuted),
        ),
        trailing: Text(euro(p.totalCents), style: AppText.price),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PurchaseDetailScreen(purchaseId: p.id))),
      ),
    );
  }
}

/// Ein Beleg mit allen Positionen.
class PurchaseDetailScreen extends ConsumerWidget {
  final String purchaseId;
  const PurchaseDetailScreen({super.key, required this.purchaseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(expensesProvider).visible.where((x) => x.id == purchaseId).firstOrNull;
    if (p == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Beleg gelöscht.')));
    }
    final household = _householdOf(ref, p);
    final canEdit = household == null || ExpenseRights.canEditPurchase(household, p, SupabaseService.currentUser?.id);
    return Scaffold(
      appBar: AppBar(
        title: Text('${ExpenseStats.shopName(p)} · ${_day(p.boughtOn)}'),
        actions: [
          IconButton(
            key: const Key('purchase-delete'),
            tooltip: canEdit ? 'Beleg löschen' : ExpenseRights.onlyAdmins,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: !canEdit ? null : () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Beleg löschen?'),
                  content: Text('${ExpenseStats.shopName(p)} vom ${_day(p.boughtOn)} über ${euro(p.totalCents)}. Die gelernten Bonpreise bleiben.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Löschen')),
                  ],
                ),
              );
              if (ok == true) {
                await ref.read(expensesProvider.notifier).delete(p.id);
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.xxxl),
        children: [
          if (p.sync == SyncState.rejected) _RejectedBox(p),
          _Tile(children: [
            Text(euro(p.totalCents), style: AppText.figure),
            const SizedBox(height: AppSpace.xs),
            Text('Endpreis laut Bon${p.sync == SyncState.pending ? ' · nur auf diesem Gerät' : ''}', style: AppText.small),
          ]),
          if (p.householdId != null) _GroupSplitTile(purchase: p, household: household),
          const SizedBox(height: AppSpace.m),
          for (final l in p.lines)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: ItemIcon(
                l.kind != LineKind.artikel
                    ? '·'
                    : l.category == ExpenseStats.fuelId
                        ? ExpenseStats.fuelIcon
                        : ItemIcons.byId(l.category ?? 'sonstiges').icon,
                size: 20,
              ),
              title: Text(l.title),
              subtitle: l.amountLabel == null && l.kind == LineKind.artikel
                  ? null
                  : Text([if (l.amountLabel != null) l.amountLabel!, if (l.kind != LineKind.artikel) LineKind.label(l.kind)].join(' · ')),
              trailing: Text(euro(l.lineCents), style: AppText.price),
            ),
        ],
      ),
    );
  }
}

/// Vom Server abgelehnt: Grund, erneut versuchen oder die eigene Änderung aufgeben.
class _RejectedBox extends ConsumerWidget {
  final Purchase p;
  const _RejectedBox(this.p);

  Future<void> _discard(BuildContext context, ExpensesController ctrl) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Änderung verwerfen?'),
        content: const Text('Deine Änderung geht verloren. Es gilt wieder die gespeicherte Fassung.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Verwerfen')),
        ],
      ),
    );
    if (ok == true) await ctrl.discard(p.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(expensesProvider.notifier);
    final server = ctrl.serverVersion(p.id);
    final reason = p.syncError ?? 'vom Server abgelehnt';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Notice(
          text: p.deleteFailed
              ? 'Nicht gelöscht: $reason'
              : 'Nicht gespeichert: $reason${server == null ? '' : '\nHier siehst du deine Änderung. Gespeichert ist noch die alte Fassung über ${euro(server.totalCents)}.'}',
        ),
        const SizedBox(height: AppSpace.s),
        OutlinedButton(
          key: const Key('purchase-retry'),
          onPressed: () => ctrl.retry(p.id),
          child: Text(p.deleteFailed ? 'Erneut löschen' : 'Erneut senden'),
        ),
        if (server != null)
          TextButton(
            key: const Key('purchase-discard'),
            onPressed: () => p.deleteFailed ? ctrl.discard(p.id) : _discard(context, ctrl),
            child: Text(p.deleteFailed ? 'Beleg behalten' : 'Änderung verwerfen'),
          ),
      ]),
    );
  }
}

/// Gruppenbeleg: wer hat bezahlt, Anteil je Person, Aufteilung ändern.
/// Gruppe eines Belegs (null = persönlich oder nicht mehr Mitglied).
Household? _householdOf(WidgetRef ref, Purchase p) {
  if (p.householdId == null) return null;
  for (final h in ref.watch(householdProvider).households) {
    if (h.id == p.householdId) return h;
  }
  return null;
}

class _GroupSplitTile extends ConsumerWidget {
  final Purchase purchase;
  final Household? household;
  const _GroupSplitTile({required this.purchase, required this.household});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = purchase;
    final parts = ref.watch(participantsProvider(p.householdId!));
    final list = parts.value ?? const <Participant>[];
    String name(String? id) => list.where((x) => x.id == id).firstOrNull?.name ?? 'Unbekannt';
    final shares = p.shares ?? const <String, int>{};
    final h = household;
    final canEdit = h == null || ExpenseRights.canEditPurchase(h, p, SupabaseService.currentUser?.id);
    final canChoosePayer = h == null || ExpenseRights.canChoosePayer(h);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.m),
      child: _Tile(children: [
        Text('Bezahlt von ${name(p.paidBy)}', key: const Key('purchase-paid-by'), style: AppText.section),
        const SizedBox(height: AppSpace.xs),
        if (parts.isLoading) const LinearProgressIndicator(),
        for (final e in shares.entries)
          if (e.value != 0)
            Row(children: [
              Expanded(child: Text(name(e.key), style: AppText.body)),
              Text(euro(e.value), style: AppText.price),
            ]),
        const SizedBox(height: AppSpace.s),
        if (!canEdit)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpace.xs),
            child: Text('Ändern dürfen hier nur Admins und wer den Bon eingetragen hat.', style: AppText.small),
          ),
        OutlinedButton.icon(
          key: const Key('purchase-split'),
          icon: const Icon(Icons.call_split_rounded),
          label: const Text('Aufteilung ändern'),
          onPressed: list.isEmpty || p.paidBy == null || !canEdit
              ? null
              : () async {
                  final result = await Navigator.push<Purchase>(
                    context,
                    MaterialPageRoute(
                        builder: (_) => SplitScreen(purchase: p, participants: list, paidBy: p.paidBy!, canChoosePayer: canChoosePayer)),
                  );
                  if (result != null) await ref.read(expensesProvider.notifier).save(result);
                },
        ),
      ]),
    );
  }
}
