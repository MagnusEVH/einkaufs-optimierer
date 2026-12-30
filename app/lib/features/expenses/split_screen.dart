// app/lib/features/expenses/split_screen.dart
//
// Bon in der Gruppe aufteilen (Plan „Kosten teilen und Ausgaben“, Schritt B):
// Wer hat bezahlt, Positionen auf eine Person, auf mehrere (z. B. 2 von 3)
// oder auf alle. Pfand und Rabatt folgen ihrem Artikel. Unten steht
// live der Anteil je Person (SplitCalculator, auf den Cent genau). Hier lassen
// sich auch Menge und Preis je Einheit korrigieren (z. B. Liter beim Tanken).
//
// Gibt den geänderten Einkauf zurück (Zuordnung, Zahler, Gewichte, Anteile)
// oder null bei Abbruch. Gespeichert wird beim Aufrufer.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/purchase.dart';
import '../../core/services/german_number.dart';
import '../../core/services/participant_service.dart';
import '../../core/services/split_calculator.dart';
import '../../core/theme/app_theme.dart';

/// Liegt schon auf dem Server (nicht nur auf diesem Handy).
bool _onServer(Purchase p) => p.sync == SyncState.synced || p.createdBy != null || p.updatedBy != null;

/// Wer bei diesem Beleg bisher mitzählt.
Set<String> _counted(Purchase p) => {...?(p.weights ?? p.shares)?.keys};

/// Anteil am Gemeinsamen, solange nichts eingestellt ist: 1. Wer bei einem alten
/// Beleg nicht dabei war (neues Mitglied), startet mit 0.
num _startWeight(Purchase p, String id) {
  final set = p.weights?[id];
  if (set != null) return set;
  final counted = _counted(p);
  return _onServer(p) && counted.isNotEmpty && !counted.contains(id) ? 0 : 1;
}

/// Wer bei diesem Einkauf zur Wahl steht: die Aktiven. Bei Belegen, die schon
/// auf dem Server liegen, auch Ehemalige, die dort mitzählen – sonst
/// verschiebt „Aufteilung ändern“ alte Schulden. Einen neuen Bon mit ihnen
/// lehnt der Server ab.
List<Participant> splitMembers(Purchase p, List<Participant> participants) {
  final counted = _onServer(p) ? _counted(p) : const <String>{};
  return [
    for (final x in participants)
      if (!x.isFormer || counted.contains(x.id)) x
  ];
}

/// Rechnet Gewichte und Anteile für einen Gruppen-Einkauf neu.
Purchase applySplit(Purchase p, {required List<Participant> participants, required String paidBy, Map<String, num>? weights}) {
  final active = [for (final x in splitMembers(p, participants)) x.id];
  final w = <String, num>{for (final id in active) id: weights?[id] ?? _startWeight(p, id)};
  final shares = SplitCalculator.computeShares(
    lines: p.lines,
    totalCents: p.totalCents,
    participants: active,
    weights: w,
    tieBreakSeed: p.id,
  );
  return p.copyWith(paidBy: paidBy, weights: w, shares: shares, splitVersion: 1);
}

class SplitScreen extends StatefulWidget {
  final Purchase purchase;
  final List<Participant> participants;
  final String paidBy;

  /// false: In dieser Gruppe legen nur Admins den Zahler fest (ich bleibe Zahler).
  final bool canChoosePayer;

  const SplitScreen({super.key, required this.purchase, required this.participants, required this.paidBy, this.canChoosePayer = true});

  @override
  State<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends State<SplitScreen> {
  late final List<PurchaseLine> _lines = [...widget.purchase.lines];
  late String _paidBy = widget.paidBy;
  late final Map<String, num> _weights = {
    for (final p in _active) p.id: _startWeight(widget.purchase, p.id),
  };

  late final List<Participant> _active = splitMembers(widget.purchase, widget.participants);

  Participant? _byId(String id) {
    for (final p in widget.participants) {
      if (p.id == id) return p;
    }
    return null;
  }

  Purchase get _draft => applySplit(
        widget.purchase.copyWith(lines: _lines),
        participants: widget.participants,
        paidBy: _paidBy,
        weights: _weights,
      );

  bool get _equalWeights => _weights.values.every((w) => w == 1);

  Future<void> _editLine(int index) async {
    final updated = await showModalBottomSheet<PurchaseLine>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _LineSheet(line: _lines[index], participants: widget.participants, active: _active),
    );
    if (updated != null) setState(() => _lines[index] = updated);
  }

  Future<void> _editWeights() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.l),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Schlüssel für gemeinsame Positionen', style: AppText.section),
              const SizedBox(height: AppSpace.xs),
              const Text('Wer 2 hat, trägt doppelt so viel wie jemand mit 1. Mit 0 zahlt jemand bei gemeinsamen Positionen nichts.', style: AppText.small),
              const SizedBox(height: AppSpace.s),
              for (final p in _active)
                Row(children: [
                  Expanded(child: Text(p.isMe ? '${p.name} (ich)' : p.name)),
                  IconButton(
                    tooltip: 'Weniger für ${p.name}',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: (_weights[p.id] ?? 1) <= 0 ? null : () => set(() => setState(() => _weights[p.id] = (_weights[p.id] ?? 1) - 1)),
                  ),
                  SizedBox(width: 28, child: Text('${_weights[p.id] ?? 1}', textAlign: TextAlign.center, style: AppText.section)),
                  IconButton(
                    tooltip: 'Mehr für ${p.name}',
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: (_weights[p.id] ?? 1) >= 9 ? null : () => set(() => setState(() => _weights[p.id] = (_weights[p.id] ?? 1) + 1)),
                  ),
                ]),
              if (_weights.values.every((w) => w == 0)) const Text('Mindestens eine Person braucht mehr als 0.', style: TextStyle(color: AppColors.danger)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final shares = draft.shares ?? const {};
    final eff = SplitCalculator.effectiveFor(_lines);
    final weightsOk = _weights.values.any((w) => w > 0);

    return Scaffold(
      appBar: AppBar(title: const Text('Aufteilen')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.xxxl),
        children: [
          const Text('Wer hat bezahlt?', style: AppText.section),
          const SizedBox(height: AppSpace.xs),
          if (!widget.canChoosePayer)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpace.xs),
              child: Text('In dieser Gruppe legen nur Admins fest, wer bezahlt hat. Du bist als Zahler eingetragen.', style: AppText.small),
            ),
          Wrap(spacing: AppSpace.s, runSpacing: AppSpace.xs, children: [
            for (final p in _active)
              if (widget.canChoosePayer || p.id == _paidBy)
                ChoiceChip(
                  key: Key('paid-by-${p.id}'),
                  label: Text(p.isMe ? '${p.name} (ich)' : p.name),
                  selected: _paidBy == p.id,
                  onSelected: (_) => setState(() => _paidBy = p.id),
                ),
          ]),
          const SizedBox(height: AppSpace.m),
          ListTile(
            key: const Key('split-weights'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.balance_rounded),
            title: const Text('Gemeinsame Positionen'),
            subtitle: Text(_equalWeights ? 'Gleich auf alle verteilt' : 'Schlüssel ${[for (final p in _active) '${p.name} ${_weights[p.id]}'].join(' · ')}'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _editWeights,
          ),
          const Divider(),
          const Text('Positionen antippen, um sie Personen zuzuordnen.', style: AppText.small),
          const SizedBox(height: AppSpace.xs),
          for (var i = 0; i < _lines.length; i++)
            _LineTile(
              key: Key('split-line-$i'),
              line: _lines[i],
              who: [
                for (final id in eff[i])
                  if (_byId(id) != null) _byId(id)!
              ],
              inherited: !_lines[i].isAssigned && eff[i].isNotEmpty,
              onTap: () => _editLine(i),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.m),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: AppSpace.m, runSpacing: AppSpace.xs, children: [
              for (final e in shares.entries)
                if (e.value != 0 || !(_byId(e.key)?.isFormer ?? true))
                  Text('${_byId(e.key)?.name ?? 'Unbekannt'} ${euro(e.value)}',
                      key: Key('share-${e.key}'), style: AppText.small.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink)),
            ]),
            const SizedBox(height: AppSpace.s),
            FilledButton(
              key: const Key('split-done'),
              onPressed: weightsOk ? () => Navigator.pop(context, draft) : null,
              child: const Text('Übernehmen'),
            ),
          ]),
        ),
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  final PurchaseLine line;
  final List<Participant> who;
  final bool inherited;
  final VoidCallback onTap;

  const _LineTile({super.key, required this.line, required this.who, required this.inherited, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final amount = line.amountLabel;
    final kind = line.kind == LineKind.artikel ? null : LineKind.label(line.kind);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(line.title, style: const TextStyle(fontWeight: FontWeight.w500)),
              if (amount != null || kind != null) Text([if (kind != null) kind, if (amount != null) amount].join(' · '), style: AppText.small),
              const SizedBox(height: 4),
              Wrap(spacing: 4, runSpacing: 4, children: [
                if (who.isEmpty)
                  const _Badge(text: 'Alle', muted: true)
                else
                  for (final p in who) _Badge(text: p.initials, tooltip: p.label, muted: inherited),
                if (inherited) const Text('wie der Artikel darüber', style: TextStyle(fontSize: 11, color: AppColors.inkSubtle)),
              ]),
            ]),
          ),
          Text(euro(line.lineCents), style: AppText.price),
        ]),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final String? tooltip;
  final bool muted;
  const _Badge({required this.text, this.tooltip, this.muted = false});

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: muted ? AppColors.surfaceAlt : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted ? AppColors.inkMuted : AppColors.primaryDark)),
    );
    return tooltip == null ? chip : Tooltip(message: tooltip!, child: chip);
  }
}

/// Auswahl: wer teilt sich die Position, dazu Menge und Preis je Einheit.
class _LineSheet extends StatefulWidget {
  final PurchaseLine line;
  final List<Participant> participants;
  final List<Participant> active;
  const _LineSheet({required this.line, required this.participants, required this.active});

  @override
  State<_LineSheet> createState() => _LineSheetState();
}

class _LineSheetState extends State<_LineSheet> {
  late final Set<String> _who = {...widget.line.forParticipants};
  late final TextEditingController _qty = TextEditingController(
    text: widget.line.unit != null || widget.line.quantity != 1 ? PurchaseLine.germanNumber(widget.line.quantity) : '',
  );
  late final TextEditingController _price = TextEditingController(
    text: widget.line.unitPriceMills == null ? '' : PurchaseLine.germanNumber(widget.line.unitPriceMills! / 1000),
  );
  late String? _unit = widget.line.unit;

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  // Ehemalige nur, wenn sie hier schon stehen
  List<Participant> get _choices => [
        ...widget.active,
        for (final p in widget.participants)
          if (p.isFormer && !widget.active.contains(p) && widget.line.forParticipants.contains(p.id)) p,
      ];

  // „1.200“ g oder Stück sind 1200; kg und Liter stehen auf Bons mit drei
  // Nachkommastellen („1.234 kg“), ebenso der Preis je Einheit („1.799“ €/l).
  num? get _quantity => parseGermanNumber(_qty.text, threeDecimals: _unit == LineUnit.kg || _unit == LineUnit.l);
  num? get _unitPrice => parseGermanNumber(_price.text, threeDecimals: true);

  String? get _error {
    final q = _quantity;
    if (_qty.text.trim().isNotEmpty && (q == null || q <= 0 || q > 100000)) return 'Menge prüfen';
    final p = _unitPrice;
    if (_price.text.trim().isNotEmpty && (p == null || p < 0 || p > 100000)) return 'Preis je Einheit prüfen';
    return null;
  }

  void _done() {
    final q = _quantity;
    final p = _unitPrice;
    Navigator.pop(
      context,
      widget.line.copyWith(
        forParticipants: _who,
        quantity: q ?? (widget.line.unit == null ? widget.line.quantity : 1),
        unit: q == null ? null : _unit,
        unitPriceMills: p == null ? null : (p * 1000).round(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.line;
    final showAmount = l.kind == LineKind.artikel;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, MediaQuery.viewInsetsOf(context).bottom + AppSpace.l),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(l.title, style: AppText.section)),
              Text(euro(l.lineCents), style: AppText.price),
            ]),
            const SizedBox(height: AppSpace.m),
            const Text('Wer teilt sich das?', style: TextStyle(fontWeight: FontWeight.w600)),
            CheckboxListTile(
              key: const Key('line-all'),
              contentPadding: EdgeInsets.zero,
              value: _who.isEmpty,
              title: const Text('Alle (gemeinsam)'),
              subtitle: l.kind == LineKind.pfand || l.kind == LineKind.rabatt ? const Text('Pfand und Rabatt folgen sonst dem Artikel darüber') : null,
              onChanged: (_) => setState(_who.clear),
            ),
            for (final p in _choices)
              CheckboxListTile(
                key: Key('line-who-${p.id}'),
                contentPadding: EdgeInsets.zero,
                value: _who.contains(p.id),
                title: Text(p.isMe ? '${p.label} (ich)' : p.label),
                onChanged: (v) => setState(() => v == true ? _who.add(p.id) : _who.remove(p.id)),
              ),
            if (showAmount) ...[
              const SizedBox(height: AppSpace.m),
              const Text('Menge und Preis je Einheit (optional)', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: AppSpace.xs),
              Row(children: [
                Expanded(
                  child: TextField(
                    key: const Key('line-qty'),
                    controller: _qty,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    decoration: const InputDecoration(labelText: 'Menge', hintText: 'z. B. 45,32'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                DropdownButton<String?>(
                  key: const Key('line-unit'),
                  value: _unit,
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Stück')),
                    DropdownMenuItem(value: LineUnit.l, child: Text('Liter')),
                    DropdownMenuItem(value: LineUnit.kg, child: Text('kg')),
                    DropdownMenuItem(value: LineUnit.g, child: Text('g')),
                    DropdownMenuItem(value: LineUnit.ml, child: Text('ml')),
                  ],
                  onChanged: (v) => setState(() => _unit = v),
                ),
                const SizedBox(width: AppSpace.s),
                Expanded(
                  child: TextField(
                    key: const Key('line-price'),
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    decoration: InputDecoration(
                        labelText: '€ je ${_unit == null ? 'Stück' : _unit == LineUnit.l ? 'Liter' : _unit}',
                        hintText: 'z. B. 1,799'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ]),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_error!, style: const TextStyle(color: AppColors.danger))),
            ],
            const SizedBox(height: AppSpace.l),
            FilledButton(key: const Key('line-done'), onPressed: _error == null ? _done : null, child: const Text('Fertig')),
          ]),
        ),
      ),
    );
  }
}
