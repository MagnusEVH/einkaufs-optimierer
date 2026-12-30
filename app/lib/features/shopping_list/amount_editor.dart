// app/lib/features/shopping_list/amount_editor.dart
//
// Menge im Artikel-Blatt: freiwillig. Oben der aktuelle Wert mit Plus/Minus,
// darunter Einheit und Schnellwahl. "Keine Angabe" setzt zurück.

import 'package:flutter/material.dart';
import '../../core/models/item_amount.dart';
import '../../core/theme/app_theme.dart';

class AmountEditor extends StatelessWidget {
  final ItemAmount amount;

  /// Einheit, die vorgeschlagen wird, solange nichts angegeben ist.
  final AmountUnit suggested;
  final ValueChanged<ItemAmount> onChanged;

  const AmountEditor({super.key, required this.amount, required this.suggested, required this.onChanged});

  // Zwei Reihen: Gezähltes, darunter Gewicht und Volumen
  static const _units = [
    [AmountUnit.stk, AmountUnit.pck, AmountUnit.bund],
    [AmountUnit.g, AmountUnit.kg, AmountUnit.ml, AmountUnit.l],
  ];

  /// Startwert beim Wechsel der Einheit.
  static double _start(AmountUnit u) => switch (u) {
        AmountUnit.g || AmountUnit.ml => 500,
        _ => 1,
      };

  @override
  Widget build(BuildContext context) {
    final none = amount.isDefault;
    final unit = none ? suggested : amount.effectiveUnit;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Kopf: "Menge", rechts Zurücksetzen (nur wenn etwas angegeben ist)
      SizedBox(
        height: 44,
        child: Row(children: [
          const Text('Menge', style: AppText.round),
          const SizedBox(width: AppSpace.s),
          const Expanded(
            child: Text('freiwillig',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: AppColors.slate)),
          ),
          if (!none)
            TextButton(
              key: const Key('amount_clear'),
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s),
                textStyle: AppText.button.copyWith(fontSize: 15, decoration: TextDecoration.underline),
              ),
              onPressed: () => onChanged(ItemAmount.none),
              child: const Text('Keine Angabe'),
            ),
        ]),
      ),
      const SizedBox(height: AppSpace.xs),
      // Wert mit Plus/Minus
      Container(
        padding: const EdgeInsets.all(AppSpace.xs),
        decoration: BoxDecoration(color: AppColors.sand, borderRadius: AppRadius.basket(28, top: 12)),
        child: Row(children: [
          _StepButton(
            key: const Key('amount_minus'),
            tooltip: 'Weniger',
            icon: Icons.remove_rounded,
            onPressed: none ? null : () => onChanged(amount.stepBy(-1)),
          ),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                none ? 'keine Angabe' : amount.label,
                key: const Key('amount_value'),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: none
                    ? AppText.body.copyWith(fontSize: 16, color: AppColors.slate)
                    : AppText.round.copyWith(fontSize: 22),
              ),
            ),
          ),
          _StepButton(
            key: const Key('amount_plus'),
            tooltip: 'Mehr',
            icon: Icons.add_rounded,
            onPressed: () =>
                onChanged(none ? ItemAmount(_start(unit) + (unit.isCount ? 1 : 0), unit).normalized() : amount.stepBy(1)),
          ),
        ]),
      ),
      const SizedBox(height: AppSpace.m),
      // Einheit
      for (final row in _units)
        Row(children: [
          for (final (i, u) in row.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: _Pill(
                key: Key('amount_unit_${u.code}'),
                label: u.label,
                selected: !none && u == unit,
                fit: true,
                onTap: () => onChanged(ItemAmount(_start(u), u).normalized()),
              ),
            ),
          ],
        ]),
      const SizedBox(height: AppSpace.xs),
      // Schnellwahl
      Wrap(spacing: 6, children: [
        for (final q in unit.quick)
          _Pill(
            key: Key('amount_quick_${unit.code}_${ItemAmount.formatNumber(q)}'),
            label: ItemAmount(q, unit).label.isEmpty ? '1×' : ItemAmount(q, unit).label,
            selected: !none && amount == ItemAmount(q, unit).normalized(),
            outlined: true,
            onTap: () => onChanged(ItemAmount(q, unit).normalized()),
          ),
      ]),
    ]);
  }
}

/// Plus/Minus-Knopf in Korbform, 48 px hoch.
class _StepButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  const _StepButton({super.key, required this.tooltip, required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        fixedSize: const Size(76, 48),
        minimumSize: const Size(76, 48),
        backgroundColor: AppColors.primary,
        disabledBackgroundColor: AppColors.off,
        foregroundColor: AppColors.ivory,
        disabledForegroundColor: AppColors.offInk,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.basket(24)),
      ),
    );
  }
}

/// Auswahlknopf, 44 px hoch. Gewählt: marineblauer Grund und fette Schrift.
class _Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool outlined;

  /// Feste Breite: Passt das Wort bei großer Schrift nicht, wird es kleiner statt abgeschnitten.
  final bool fit;
  final VoidCallback onTap;
  const _Pill({super.key, required this.label, required this.selected, required this.onTap, this.outlined = false, this.fit = false});

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      style: TextStyle(
        fontSize: 15,
        fontFeatures: AppText.tab,
        fontFamily: selected ? AppText.strong : null, fontWeight: FontWeight.w500,
        color: selected ? AppColors.ivory : AppColors.primary,
      ),
    );
    final bg = selected ? AppColors.primary : (outlined ? AppColors.surface : AppColors.sand);
    final border = selected ? AppColors.primary : (outlined ? AppColors.marineLine : Colors.transparent);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap, // excludeSemantics nimmt sonst auch die Tipp-Aktion weg
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            padding: EdgeInsets.symmetric(horizontal: fit ? AppSpace.xs : AppSpace.m),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: outlined ? AppRadius.basket(18, top: 8) : AppRadius.basket(9),
              border: Border.all(color: border),
            ),
            // widthFactor 1: so breit wie der Text, nicht wie die Zeile
            child: Align(
              widthFactor: 1,
              heightFactor: 1,
              child: fit ? FittedBox(fit: BoxFit.scaleDown, child: text) : text,
            ),
          ),
        ),
      ),
    );
  }
}
