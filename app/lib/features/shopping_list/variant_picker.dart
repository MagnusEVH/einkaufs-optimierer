// app/lib/features/shopping_list/variant_picker.dart
//
// Gemeinsame Bausteine der Auswahl im Artikel-Blatt: Preisformat und die
// wählbare Zeile (Auswahlkreis, Name, Untertitel, Preis). Die Stufen
// (Marke → Sorte → Größe) baut refine_picker.dart daraus.

import 'package:flutter/material.dart';
import '../../core/models/product.dart';
import '../../core/theme/app_theme.dart';

String formatCents(int cents) => '${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')} €';

int? cheapest(Product p) => p.prices.values.isEmpty ? null : p.prices.values.reduce((a, b) => a < b ? a : b);

/// Eine wählbare Zeile: Auswahlkreis, Name, darunter der volle Produktname,
/// rechts der Preis in Tabellenziffern.
class ChoiceRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? price;
  final bool selected;
  final VoidCallback onTap;

  const ChoiceRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.price,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      label: [title, if (subtitle != null) subtitle!, if (price != null) price!].join(', '),
      onTap: onTap, // excludeSemantics nimmt sonst auch die Tipp-Aktion weg
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.sky : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.medium,
          side: BorderSide(color: selected ? AppColors.primary : AppColors.marineLine, width: selected ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.s),
              child: Row(children: [
                Icon(
                  selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 22,
                  color: selected ? AppColors.primary : AppColors.slate,
                ),
                const SizedBox(width: AppSpace.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(
                          fontSize: 16,
                          fontFamily: selected ? AppText.strong : null, fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                          color: AppColors.primary,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1),
                        Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(color: AppColors.slate)),
                      ],
                    ],
                  ),
                ),
                if (price != null) ...[
                  const SizedBox(width: AppSpace.m),
                  Text(
                    price!,
                    style: AppText.body.copyWith(
                      fontFeatures: AppText.tab,
                      fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
