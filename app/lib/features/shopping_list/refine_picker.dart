// app/lib/features/shopping_list/refine_picker.dart
//
// "Anpassen" im Artikel-Blatt (Wunsch Magnus 12.12.): Stufe für Stufe genauer
// werden, z. B. Schokolade → Milka → Alpenmilch. Oben der Pfad der bisherigen
// Wahl (antippen = zurück), darunter die nächste Stufe mit "Egal" und nur den
// Werten, die zur Wahl passen. Ist nichts mehr offen, steht da, was gilt.

import 'package:flutter/material.dart';
import '../../core/models/store.dart';
import '../../core/services/product_facets.dart';
import '../../core/theme/app_theme.dart';
import 'variant_picker.dart';

class RefinePicker extends StatefulWidget {
  /// Wahl beim Öffnen (aus dem Namen auf der Liste).
  final Refinement initial;
  final ValueChanged<Refinement> onChanged;

  const RefinePicker({super.key, required this.initial, required this.onChanged});

  @override
  State<RefinePicker> createState() => _RefinePickerState();
}

class _RefinePickerState extends State<RefinePicker> {
  // "Egal" steht nicht im Namen auf der Liste, deshalb merkt sich das Blatt
  // die Wahl selbst, solange es offen ist.
  late Refinement _r = widget.initial;

  /// Wert nur aus einem übernommenen Angebot: "Im Angebot bei REWE".
  static String? _offerNote(List<String> chains) {
    if (chains.isEmpty) return null;
    final names = [
      for (final c in chains) SupermarketChain.values.where((x) => x.name == c).firstOrNull?.displayName ?? c,
    ];
    return 'Im Angebot bei ${names.join(', ')}';
  }

  void _set(Refinement r) {
    setState(() => _r = r);
    widget.onChanged(r);
  }

  @override
  Widget build(BuildContext context) {
    final next = _r.next;
    final crumbs = <Widget>[
      _Crumb(
        key: const Key('refine_crumb_0'),
        label: _r.group.name,
        active: _r.picks.isEmpty,
        onTap: _r.picks.isEmpty ? null : () => _set(_r.upTo(0)),
      ),
      for (var i = 0; i < _r.picks.length; i++)
        _Crumb(
          key: Key('refine_crumb_${i + 1}'),
          label: _r.picks.values.elementAt(i) == anyValue
              ? '${_r.picks.keys.elementAt(i).title} egal'
              : _r.picks.values.elementAt(i),
          active: i == _r.picks.length - 1,
          onTap: i == _r.picks.length - 1 ? null : () => _set(_r.upTo(i + 1)),
        ),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Anpassen', style: AppText.round),
      const SizedBox(height: AppSpace.s),
      Wrap(
        spacing: AppSpace.xs,
        runSpacing: AppSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var i = 0; i < crumbs.length; i++) ...[
            if (i > 0) const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.primary),
            crumbs[i],
          ],
        ],
      ),
      const SizedBox(height: AppSpace.m),
      if (next != null) ...[
        Text('${next.title} wählen', style: AppText.small.copyWith(color: AppColors.slate)),
        const SizedBox(height: AppSpace.s),
        ChoiceRow(
          key: Key('refine_any_${next.name}'),
          title: 'Egal',
          subtitle: 'Die App nimmt die günstigste',
          price: _r.fromPriceAll == null ? null : 'ab ${formatCents(_r.fromPriceAll!)}',
          selected: false,
          onTap: () => _set(_r.pick(next, anyValue)),
        ),
        for (final v in _r.values(next)) ...[
          const SizedBox(height: AppSpace.xs),
          ChoiceRow(
            key: Key('refine_${next.name}_$v'),
            title: v,
            subtitle: _r.isListedOnly(next, v) ? 'Noch ohne Preis' : _offerNote(_r.offerOnlyChains(next, v)),
            price: switch (_r.fromPrice(next, v)) {
              null => null,
              final c => _r.pick(next, v).unique != null ? formatCents(c) : 'ab ${formatCents(c)}',
            },
            selected: false,
            onTap: () => _set(_r.pick(next, v)),
          ),
        ],
      ] else
        _Done(refinement: _r),
    ]);
  }
}

/// Ein Schritt im Pfad der Wahl. Antippbar, außer dem letzten.
class _Crumb extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback? onTap;
  const _Crumb({super.key, required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: active ? AppColors.sky : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.small,
          side: BorderSide(color: active ? Colors.transparent : AppColors.marineLine),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.m),
            child: Text(
              label,
              style: AppText.body.copyWith(
                color: AppColors.primary,
                fontFamily: active ? AppText.strong : null, fontWeight: active ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          ),
        ),
      );
}

/// Nichts mehr offen: zeigt, was auf der Liste steht und was es kostet.
class _Done extends StatelessWidget {
  final Refinement refinement;
  const _Done({required this.refinement});

  @override
  Widget build(BuildContext context) {
    final unique = refinement.unique;
    final price = refinement.fromPriceAll;
    final detail = unique != null
        ? [unique.name, if (price != null) formatCents(price)].join(' · ')
        : refinement.products.isEmpty
            // Marke nur aus der Markenliste: kein eigener Preis
            ? 'Noch ohne Preis, gerechnet wird mit dem günstigsten Angebot für ${refinement.group.name}'
            : [
            '${refinement.products.length} passende Produkte',
            if (price != null) 'ab ${formatCents(price)}',
          ].join(' · ');
    return Container(
      key: const Key('refine_done'),
      padding: const EdgeInsets.all(AppSpace.m),
      decoration: BoxDecoration(color: AppColors.sky, borderRadius: AppRadius.medium),
      child: Row(children: [
        const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 22),
        const SizedBox(width: AppSpace.m),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(refinement.label, style: AppText.bodyStrong.copyWith(fontSize: 16, color: AppColors.primary)),
            const SizedBox(height: 1),
            Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(color: AppColors.slate)),
          ]),
        ),
      ]),
    );
  }
}
