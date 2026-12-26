// app/lib/features/expenses/group_overview.dart
//
// Gruppenübersicht im Tab Ausgaben (Wunsch Magnus 25.12.): Ring („Kuchen“),
// wer wie viel bezahlt hat, im Monat oder insgesamt. Daneben je Person
// Name, bezahlt und Anteil als Text, so hängt nichts allein an der Farbe.
// Antippen eines Stücks oder einer Zeile hebt die Person hervor und zeigt
// ihren Betrag in der Mitte. Jede Person behält ihre Farbe auf allen Geräten
// (feste Reihenfolge nach Teilnehmer-ID, nie nach Rang).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/purchase.dart';
import '../../core/services/expense_stats.dart';
import '../../core/services/participant_service.dart';
import '../../core/services/split_calculator.dart';
import '../../core/theme/app_theme.dart';

/// Kategoriale Farben (geprüfte Standardpalette, helle Fläche), feste Reihenfolge.
const kPersonColors = <Color>[
  Color(0xFF257DE0), // blau
  Color(0xFFF47230), // orange
  Color(0xFF00B894), // aqua
  Color(0xFFF2A600), // gelb
  Color(0xFFEE7FAC), // magenta
  Color(0xFF008A17), // grün
  Color(0xFF6A4CE2), // violett
  Color(0xFFEC4647), // rot
];
const kOthersColor = Color(0xFF9C9C9C);

/// Farbe je Teilnehmer: Reihenfolge nach ID, damit sie überall gleich ist.
Map<String, Color> personColors(Iterable<String> ids) {
  final sorted = ids.toSet().toList()..sort();
  return {
    for (var i = 0; i < sorted.length; i++) sorted[i]: i < kPersonColors.length ? kPersonColors[i] : kOthersColor,
  };
}

/// Bezahlt und Anteil je Person in einem Zeitraum.
class PersonTotals {
  final String id;
  final int paid;
  final int share;
  const PersonTotals(this.id, this.paid, this.share);
}

List<PersonTotals> groupTotals(Iterable<Purchase> purchases) {
  final paid = <String, int>{};
  final share = <String, int>{};
  for (final p in purchases) {
    if (p.deleted || p.householdId == null || p.paidBy == null) continue;
    paid[p.paidBy!] = (paid[p.paidBy!] ?? 0) + p.totalCents;
    final s = p.shares != null && p.shares!.values.fold(0, (a, b) => a + b) == p.totalCents
        ? p.shares!
        : SplitCalculator.sharesForPurchase(p);
    for (final e in s.entries) {
      share[e.key] = (share[e.key] ?? 0) + e.value;
    }
  }
  final ids = {...paid.keys, ...share.keys}.toList()..sort();
  return [for (final id in ids) PersonTotals(id, paid[id] ?? 0, share[id] ?? 0)];
}

class GroupOverviewCard extends ConsumerStatefulWidget {
  final String householdId;

  /// Alle Belege der Gruppe; der Zeitraum wird hier gewählt.
  final List<Purchase> purchases;
  final Month month;

  const GroupOverviewCard({super.key, required this.householdId, required this.purchases, required this.month});

  @override
  ConsumerState<GroupOverviewCard> createState() => _GroupOverviewCardState();
}

class _GroupOverviewCardState extends ConsumerState<GroupOverviewCard> {
  bool _all = false;
  String? _focus;

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(participantsProvider(widget.householdId)).value ?? const <Participant>[];
    final byId = {for (final p in list) p.id: p};
    final scope = _all ? widget.purchases : ExpenseStats.inMonth(widget.purchases, widget.month);
    final totals = groupTotals(scope);
    final colors = personColors([...list.map((p) => p.id), ...totals.map((t) => t.id)]);
    final sum = totals.fold(0, (a, t) => a + t.paid);
    final slices = [for (final t in totals) if (t.paid > 0) t]..sort((a, b) => a.id.compareTo(b.id));
    final focus = slices.where((t) => t.id == _focus).firstOrNull;
    String name(String id) {
      final p = byId[id];
      if (p == null) return 'Unbekannt';
      return p.isMe ? '${p.name} (ich)' : p.label;
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: AppSpace.l),
      padding: const EdgeInsets.all(AppSpace.l),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.medium, border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Wer hat wie viel bezahlt', style: AppText.section),
        const SizedBox(height: AppSpace.s),
        Row(children: [
          SegmentedButton<bool>(
            key: const Key('overview-range'),
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              ButtonSegment(value: false, label: Text(widget.month.name)),
              const ButtonSegment(value: true, label: Text('Gesamt')),
            ],
            selected: {_all},
            onSelectionChanged: (v) => setState(() {
              _all = v.first;
              _focus = null;
            }),
          ),
        ]),
        const SizedBox(height: AppSpace.m),
        if (sum == 0)
          Text(_all ? 'Noch keine Gruppenbelege.' : 'In diesem Monat noch keine Gruppenbelege.', style: AppText.small)
        else ...[
          Center(
            child: SizedBox(
              width: 180,
              height: 180,
              child: GestureDetector(
                key: const Key('overview-ring'),
                onTapDown: (d) => setState(() {
                  final hit = _hitSlice(d.localPosition, const Size(180, 180), slices, sum);
                  _focus = hit == _focus ? null : hit;
                }),
                child: CustomPaint(
                  painter: _RingPainter(
                    slices: [for (final t in slices) (t.paid / sum, colors[t.id]!, t.id == _focus || _focus == null)],
                  ),
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(focus == null ? 'Zusammen' : name(focus.id),
                          style: AppText.small, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(euro(focus?.paid ?? sum), key: const Key('overview-center'), style: AppText.figure.copyWith(fontSize: 20)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.m),
          for (final t in totals)
            InkWell(
              key: Key('overview-row-${t.id}'),
              onTap: () => setState(() => _focus = _focus == t.id ? null : t.id),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                color: t.id == _focus ? AppColors.surfaceAlt : null,
                child: Row(children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: colors[t.id], shape: BoxShape.circle)),
                  const SizedBox(width: AppSpace.s),
                  Expanded(child: Text(name(t.id), style: AppText.body, overflow: TextOverflow.ellipsis)),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('bezahlt ${euro(t.paid)}', style: AppText.price),
                    Text('Anteil ${euro(t.share)}', style: AppText.small),
                  ]),
                ]),
              ),
            ),
          const SizedBox(height: AppSpace.xs),
          const Text('Anteil = was die Person nach der Aufteilung trägt. Offene Beträge stehen unter „Wer zahlt wem“.',
              style: AppText.small),
        ],
      ]),
    );
  }
}

/// Welches Stück liegt unter dem Finger? (Ring, im Uhrzeigersinn ab 12 Uhr)
String? _hitSlice(Offset pos, Size size, List<PersonTotals> slices, int sum) {
  final c = size.center(Offset.zero);
  final v = pos - c;
  final r = v.distance;
  final outer = size.shortestSide / 2;
  if (r < outer * 0.55 || r > outer) return null;
  var a = math.atan2(v.dy, v.dx) + math.pi / 2;
  if (a < 0) a += 2 * math.pi;
  var acc = 0.0;
  for (final t in slices) {
    acc += t.paid / sum * 2 * math.pi;
    if (a <= acc) return t.id;
  }
  return null;
}

class _RingPainter extends CustomPainter {
  /// (Anteil 0..1, Farbe, hervorgehoben)
  final List<(double, Color, bool)> slices;
  _RingPainter({required this.slices});

  @override
  void paint(Canvas canvas, Size size) {
    const thickness = 28.0;
    final r = size.shortestSide / 2 - thickness / 2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
    // 2 px Lücke zwischen den Stücken (Flächenfarbe), nur bei mehr als einem Stück
    final gap = slices.length > 1 ? 2 / r : 0.0;
    var start = -math.pi / 2;
    for (final (frac, color, on) in slices) {
      final sweep = frac * 2 * math.pi;
      if (sweep - gap > 0) {
        canvas.drawArc(
          rect,
          start + gap / 2,
          sweep - gap,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = thickness
            ..color = on ? color : color.withValues(alpha: 0.3),
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.slices.toString() != slices.toString();
}
