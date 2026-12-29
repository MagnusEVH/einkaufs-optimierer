// app/lib/core/widgets/item_icon.dart
//
// Bild eines Artikels. Werte kommen aus `ItemIcons.iconFor`.

import 'package:flutter/material.dart';

/// Zeigt `bild:<motiv-id>` aus `assets/item_icons/` (gebaut von `app/tool/icons/`).
/// Früher gespeicherte Werte (`nudel:<name>` und Emojis) gehen weiter.
class ItemIcon extends StatelessWidget {
  final String icon;
  final double size;
  final double? height;
  const ItemIcon(this.icon, {super.key, required this.size, this.height});

  static const _fallback = 'gruppe-sonstiges';

  /// Alte Nudel-Icons, deren Motiv heute anders heißt.
  static const _renamed = {'lasagne': 'lasagneplatten', 'bandnudeln': 'tagliatelle'};

  /// Motiv zum Icon-Wert, null bei einem Emoji.
  static String? motifOf(String icon) {
    if (icon.startsWith('bild:')) return icon.substring(5);
    if (icon.startsWith('nudel:')) {
      final name = icon.substring(6);
      return _renamed[name] ?? name;
    }
    return icon.trim().isEmpty ? _fallback : null;
  }

  @override
  Widget build(BuildContext context) {
    final motif = motifOf(icon);
    if (motif == null) return Text(icon, style: TextStyle(fontSize: size, height: height));
    final box = MediaQuery.textScalerOf(context).scale(size) * 1.2;
    Widget image(String id, {ImageErrorWidgetBuilder? onError}) => Image.asset(
          'assets/item_icons/$id.png',
          width: box,
          height: box,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
          errorBuilder: onError,
        );
    return image(
      motif,
      onError: (_, __, ___) => image(_fallback, onError: (_, __, ___) => SizedBox.square(dimension: box)),
    );
  }
}
