// app/lib/features/shopping_list/usual_items.dart
//
// „Wie gewohnt“: die häufigsten Artikel zum Antippen. Leere Liste: Kacheln.
// Gefüllte Liste: schmale Reihe am Ende. Was offen auf der Liste steht, hat
// einen Haken und lässt sich nicht doppelt antippen.

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import '../../core/services/grundartikel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/item_tile.dart';

class UsualItems extends StatelessWidget {
  final List<Grundartikel> items;
  final bool Function(Grundartikel) isOnList;
  final ValueChanged<Grundartikel> onAdd;

  /// Schmale Reihe statt Kacheln.
  final bool compact;
  final double width;
  const UsualItems({
    super.key,
    required this.items,
    required this.isOnList,
    required this.onAdd,
    required this.compact,
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Semantics(header: true, child: const Text('Wie gewohnt', style: AppText.round)),
      ),
      compact ? _chips(context) : _grid(context),
    ]);
  }

  Widget _button(Grundartikel a, {required Widget child, required BorderRadius radius}) {
    final done = isOnList(a);
    final tap = done ? null : () => onAdd(a);
    return Semantics(
      container: true,
      button: true,
      enabled: !done,
      label: done ? '${a.name} ist auf der Liste' : '${a.name} hinzufügen',
      onTap: tap,
      excludeSemantics: true,
      child: Material(
        key: Key('usual_${a.name}'),
        color: done ? AppColors.sand : AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: radius, side: const BorderSide(color: AppColors.marineLine)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: tap, child: child),
      ),
    );
  }

  Widget _mark(Grundartikel a) => isOnList(a)
      ? const Icon(Icons.check_rounded, size: 16, color: AppColors.primary)
      : const Icon(Icons.add_rounded, size: 16, color: AppColors.bordeaux);

  static const _name = TextStyle(fontSize: 14, height: 1.25, fontFamily: AppText.strong, fontWeight: FontWeight.w500, color: AppColors.primary);

  Widget _grid(BuildContext context) {
    final cols = width / MediaQuery.textScalerOf(context).scale(1) >= 230 ? 4 : 2;
    final tile = (width - (cols - 1) * AppSpace.s) / cols;
    return Column(children: [
      for (var i = 0; i < items.length; i += cols) ...[
        if (i > 0) const SizedBox(height: AppSpace.s),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (k, a) in items.skip(i).take(cols).indexed) ...[
              if (k > 0) const SizedBox(width: AppSpace.s),
              SizedBox(
                width: tile,
                child: _button(
                  a,
                  radius: AppRadius.basket(26),
                  child: Stack(children: [
                    Container(
                      constraints: const BoxConstraints(minHeight: 82),
                      padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                      alignment: Alignment.center,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        ItemPicture(a.icon, size: 40),
                        const SizedBox(height: 4),
                        Text(
                          a.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: _name.copyWith(fontSize: fitWords(context, a.name, _name, tile - 10)),
                        ),
                      ]),
                    ),
                    Positioned(right: 5, top: 5, child: _mark(a)),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ],
    ]);
  }

  Widget _chips(BuildContext context) {
    // Was noch fehlt, steht vorn
    final sorted = [...items.where((a) => !isOnList(a)), ...items.where(isOnList)];
    final chips = [
      for (final a in sorted)
        _button(
          a,
          radius: AppRadius.basket(20, top: 8),
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.fromLTRB(10, 6, 13, 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _mark(a),
              const SizedBox(width: 6),
              ItemPicture(a.icon, size: 26),
              const SizedBox(width: 6),
              Text(a.name, style: _name),
            ]),
          ),
        ),
    ];
    if (width >= 700) return Wrap(spacing: AppSpace.s, runSpacing: AppSpace.s, children: chips);
    return ScrollConfiguration(
      // Auch mit der Maus schieben können
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false, dragDevices: PointerDeviceKind.values.toSet()),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(children: [
          for (final (i, c) in chips.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.s), c],
        ]),
      ),
    );
  }
}
