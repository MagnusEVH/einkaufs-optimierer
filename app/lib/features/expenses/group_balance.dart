// app/lib/features/expenses/group_balance.dart
//
// Gruppe im Tab Ausgaben: Saldo je Person aus allen Belegen und Ausgleichen,
// „wer zahlt wem“ mit möglichst wenigen Zahlungen, Ausgleich erfassen und die
// letzten Ausgleiche. Nur mit Konto (Gruppen gibt es nur dort).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/purchase.dart';
import '../../core/models/settlement.dart';
import '../../core/services/expense_rights.dart';
import '../../core/services/german_number.dart';
import '../../core/services/household_service.dart';
import '../../core/services/participant_service.dart';
import '../../core/services/settlement_service.dart';
import '../../core/services/split_calculator.dart';
import '../../core/theme/app_theme.dart';

class GroupBalanceCard extends ConsumerWidget {
  final String householdId;

  /// Alle Belege dieser Gruppe (nicht nur der Monat): Salden gelten über alles.
  final List<Purchase> purchases;

  /// Für die Rechte (null = unbekannt, dann entscheidet nur der Server).
  final Household? household;

  /// Holt die Belege der Gruppe frisch, bevor ein Ausgleich eingetragen wird
  /// (null = [purchases] gilt).
  final Future<List<Purchase>> Function()? reloadPurchases;

  const GroupBalanceCard({super.key, required this.householdId, required this.purchases, this.household, this.reloadPurchases});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parts = ref.watch(participantsProvider(householdId));
    final settlements = ref.watch(settlementsProvider(householdId));
    if (parts.isLoading || settlements.isLoading) {
      return const Padding(padding: EdgeInsets.all(AppSpace.l), child: LinearProgressIndicator());
    }
    if (parts.hasError || settlements.hasError) {
      return _Box(children: [
        const Text('Salden konnten nicht geladen werden. Bitte Verbindung prüfen.', style: AppText.small),
        TextButton(
          onPressed: () {
            ref.invalidate(participantsProvider(householdId));
            ref.invalidate(settlementsProvider(householdId));
          },
          child: const Text('Erneut laden'),
        ),
      ]);
    }
    final list = parts.value ?? const <Participant>[];
    final sets = settlements.value ?? const <Settlement>[];
    final byId = {for (final p in list) p.id: p};
    String name(String id) => byId[id]?.name ?? 'Unbekannt';
    final me = list.where((p) => p.isMe).firstOrNull?.id;
    final h = household;
    bool may(String from, String to) => h == null || ExpenseRights.canSettle(h, me, from, to);

    final balances = SplitCalculator.balances(purchases: purchases, settlements: sets);
    final transfers = SplitCalculator.settleUp(balances);
    final open = balances.values.any((v) => v != 0);

    return _Box(children: [
      const Text('Wer zahlt wem', style: AppText.section),
      const SizedBox(height: AppSpace.s),
      if (!open)
        const Text('Alles ausgeglichen.', key: Key('group-settled'), style: AppText.body)
      else ...[
        for (final p in list)
          if ((balances[p.id] ?? 0) != 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Expanded(child: Text(p.isMe ? '${p.label} (ich)' : p.label, style: AppText.body)),
                Text(
                  balances[p.id]! > 0 ? 'bekommt ${euro(balances[p.id]!)}' : 'schuldet ${euro(-balances[p.id]!)}',
                  key: Key('balance-${p.id}'),
                  style: AppText.price.copyWith(color: balances[p.id]! > 0 ? AppColors.primaryDark : AppColors.warning),
                ),
              ]),
            ),
        const Divider(height: AppSpace.xl),
        for (final t in transfers)
          Row(key: Key('transfer-${t.from}-${t.to}'), children: [
            Expanded(child: Text('${name(t.from)} → ${name(t.to)}', style: AppText.body)),
            Text(euro(t.amountCents), style: AppText.price),
            const SizedBox(width: AppSpace.s),
            TextButton(
              onPressed: may(t.from, t.to) ? () => _confirmTransfer(context, ref, t, name, sets) : null,
              child: Text('Erledigt', semanticsLabel: 'Erledigt, ${name(t.from)} an ${name(t.to)}'),
            ),
          ]),
      ],
      const SizedBox(height: AppSpace.s),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: const Key('settlement-add'),
          icon: const Icon(Icons.payments_outlined),
          label: const Text('Ausgleich erfassen'),
          onPressed: _selectable(list, sets).length < 2 ? null : () => _addSettlement(context, ref, list, h == null || h.isAdmin ? null : me, sets),
        ),
      ),
      if (sets.isNotEmpty) ...[
        const SizedBox(height: AppSpace.m),
        const Text('Letzte Ausgleiche', style: TextStyle(fontWeight: FontWeight.w600)),
        for (final s in sets.take(5))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${name(s.fromParticipant)} → ${name(s.toParticipant)}'),
            subtitle: Text('${_day(s.settledOn)}${s.note == null ? '' : ' · ${s.note}'}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(euro(s.amountCents), style: AppText.price),
              IconButton(
                tooltip: may(s.fromParticipant, s.toParticipant) ? 'Ausgleich ${name(s.fromParticipant)} an ${name(s.toParticipant)}, ${euro(s.amountCents)} löschen' : ExpenseRights.onlyInvolved,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                onPressed: may(s.fromParticipant, s.toParticipant) ? () => _delete(context, ref, s, name) : null,
              ),
            ]),
          ),
      ],
    ]);
  }

  Future<void> _confirmTransfer(BuildContext context, WidgetRef ref, Transfer t, String Function(String) name, List<Settlement> shown) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Als bezahlt eintragen?'),
        content: Text('${name(t.from)} hat ${name(t.to)} ${euro(t.amountCents)} gegeben.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Eintragen')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(
      context,
      () => SettlementActions.add(
        ref,
        householdId: householdId,
        from: t.from,
        to: t.to,
        amountCents: t.amountCents,
        shownPurchases: purchases,
        shownSettlements: shown,
        reloadPurchases: reloadPurchases,
        wholeDebt: true,
      ),
    );
  }

  /// Zur Wahl beim Ausgleich: Aktive, gelöschte Konten und Ausgetretene, bei
  /// denen noch etwas offen ist. So geht auch eine Teilzahlung.
  List<Participant> _selectable(List<Participant> list, List<Settlement> sets) {
    final open = SplitCalculator.balances(purchases: purchases, settlements: sets);
    return [
      for (final p in list)
        if (!p.isFormer || p.accountDeleted || (open[p.id] ?? 0) != 0) p
    ];
  }

  /// [mustInclude]: kein Admin, dann muss ich Zahler oder Empfänger sein.
  Future<void> _addSettlement(BuildContext context, WidgetRef ref, List<Participant> list, String? mustInclude, List<Settlement> shown) async {
    final result = await showDialog<({String from, String to, int cents, String note})>(
      context: context,
      builder: (_) => _SettlementDialog(participants: _selectable(list, shown), mustInclude: mustInclude),
    );
    if (result == null || !context.mounted) return;
    await _run(
      context,
      () => SettlementActions.add(
        ref,
        householdId: householdId,
        from: result.from,
        to: result.to,
        amountCents: result.cents,
        note: result.note,
        shownPurchases: purchases,
        shownSettlements: shown,
        reloadPurchases: reloadPurchases,
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Settlement s, String Function(String) name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ausgleich löschen?'),
        content: Text('${name(s.fromParticipant)} → ${name(s.toParticipant)}, ${euro(s.amountCents)}. Das lässt sich nicht rückgängig machen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Löschen')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, () => SettlementActions.remove(ref, s));
  }

  Future<void> _run(BuildContext context, Future<Object?> Function() job) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await job();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(settlementError(e))));
    }
  }
}

String _day(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

class _Box extends StatelessWidget {
  final List<Widget> children;
  const _Box({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: AppSpace.l),
        padding: const EdgeInsets.all(AppSpace.l),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.medium, border: Border.all(color: AppColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );
}

class _SettlementDialog extends StatefulWidget {
  final List<Participant> participants;
  final String? mustInclude;
  const _SettlementDialog({required this.participants, this.mustInclude});

  @override
  State<_SettlementDialog> createState() => _SettlementDialogState();
}

class _SettlementDialogState extends State<_SettlementDialog> {
  late String _from = (widget.participants.where((p) => p.isMe).firstOrNull ?? widget.participants.first).id;
  late String _to = widget.participants.firstWhere((p) => p.id != _from).id;
  final _amount = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  int? get _cents {
    final v = parseGermanNumber(_amount.text.replaceAll('€', ''));
    if (v == null || v <= 0 || v > 100000) return null;
    return (v * 100).round();
  }

  @override
  Widget build(BuildContext context) {
    DropdownButtonFormField<String> pick(String label, String value, ValueChanged<String> set, Key key) => DropdownButtonFormField<String>(
          key: key,
          initialValue: value,
          decoration: InputDecoration(labelText: label),
          items: [for (final p in widget.participants) DropdownMenuItem(value: p.id, child: Text(p.isMe ? '${p.name} (ich)' : p.name))],
          onChanged: (v) => setState(() => set(v!)),
        );
    final involved = widget.mustInclude == null || _from == widget.mustInclude || _to == widget.mustInclude;
    final valid = _cents != null && _from != _to && involved;
    return AlertDialog(
      title: const Text('Ausgleich erfassen'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          pick('Wer hat gezahlt?', _from, (v) => _from = v, const Key('settle-from')),
          pick('An wen?', _to, (v) => _to = v, const Key('settle-to')),
          TextField(
            key: const Key('settle-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: const InputDecoration(labelText: 'Betrag in €', hintText: 'z. B. 23,40'),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: _note,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Notiz (optional)', hintText: 'z. B. bar, PayPal'),
          ),
          if (_from == _to) const Text('Zahler und Empfänger sind gleich.', style: TextStyle(color: AppColors.danger)),
          if (!involved) const Text('Du kannst nur Ausgleiche eintragen, an denen du beteiligt bist.', style: TextStyle(color: AppColors.danger)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(
          key: const Key('settle-save'),
          onPressed: valid ? () => Navigator.pop(context, (from: _from, to: _to, cents: _cents!, note: _note.text)) : null,
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}
