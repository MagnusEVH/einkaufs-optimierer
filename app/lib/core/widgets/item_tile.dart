// app/lib/core/widgets/item_tile.dart
//
// Artikel-Kachel der Einkaufsliste: Bild, Name (höchstens 2 Zeilen), darunter
// klein der Grundartikel und die Schildchen für Größe und Menge. Die
// Schildchen werden nie gekürzt.

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'item_icon.dart';

export 'item_icon.dart';

class ItemIconBox extends StatelessWidget {
  final String icon;
  final double size;
  final bool dimmed;
  final Color color;
  const ItemIconBox(this.icon, {super.key, this.size = 44, this.dimmed = false, this.color = AppColors.primaryFaint});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: dimmed ? 0.4 : 1,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: AppRadius.basket(size * 0.4, top: size * 0.2),
        ),
        child: MediaQuery.withNoTextScaling(child: ItemIcon(icon, size: size * 0.64, height: 1.1)),
      ),
    );
  }
}

/// Bild eines Artikels mit Fragezeichen, wenn die Zuordnung unsicher ist.
class ItemPicture extends StatelessWidget {
  final String icon;

  /// Kantenlänge in Punkten bei normaler Schriftgröße.
  final double size;
  final bool needsCheck;
  final bool done;
  const ItemPicture(this.icon, {super.key, required this.size, this.needsCheck = false, this.done = false});

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Stack(clipBehavior: Clip.none, children: [
          Opacity(opacity: done ? 0.45 : 1, child: ItemIcon(icon, size: size / 1.2, height: 1.1)),
          if (needsCheck)
            const Positioned(
              left: -8,
              top: -2,
              child: DecoratedBox(
                decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
                child: Icon(Icons.help_rounded, size: 20, color: AppColors.checkBadge),
              ),
            ),
        ]),
      );
}

/// Schildchen für Menge ("500 ml") und Packungsgröße ([outlined], "5,2 kg").
/// Wird bei Platzmangel kleiner, nie abgeschnitten.
class AmountTag extends StatelessWidget {
  final String text;
  final bool outlined;
  final double fontSize;
  const AmountTag(this.text, {super.key, this.outlined = false, this.fontSize = 13});

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: outlined ? null : AppColors.surface,
            borderRadius: AppRadius.basket(10, top: 6),
            border: Border.all(color: outlined ? AppColors.primary : AppColors.marineTint),
          ),
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: fontSize,
              height: 1.2,
              fontFeatures: AppText.tab,
              fontFamily: outlined ? null : AppText.strong, fontWeight: outlined ? FontWeight.w500 : FontWeight.w500,
              color: AppColors.primary,
            ),
          ),
        ),
      );
}

/// Schriftgröße, bei der das längste Wort in [width] passt (nicht kleiner als [min]).
double fitWords(BuildContext context, String text, TextStyle style, double width, {double min = 10}) {
  final scaler = MediaQuery.textScalerOf(context);
  var widest = 0.0;
  for (final word in text.split(RegExp(r'[\s-]+'))) {
    if (word.isEmpty) continue;
    final p = TextPainter(
      text: TextSpan(text: word, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    if (p.width > widest) widest = p.width;
    p.dispose();
  }
  final base = style.fontSize ?? 14;
  return widest <= width ? base : (base * (width - 1) / widest).clamp(min, base);
}

class ItemTile extends StatelessWidget {
  final String icon;
  final String name;

  /// Grundartikel ("Schokolade"), wenn der Name ihn nicht nennt.
  final String kind;

  /// Packungsgröße aus dem Namen ("5,2 kg").
  final String size;

  /// Menge wie "500 g" oder "2×", leer = keine Angabe.
  final String amount;
  final bool needsCheck;
  final bool done;

  /// Breite der Kachel, danach richtet sich die Schrift langer Wörter.
  final double width;
  final double minHeight;
  final Key? amountKey;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const ItemTile({
    super.key,
    required this.icon,
    required this.name,
    required this.width,
    this.kind = '',
    this.size = '',
    this.amount = '',
    this.needsCheck = false,
    this.done = false,
    this.minHeight = 104,
    this.amountKey,
    required this.onTap,
    this.onLongPress,
  });

  /// Text zum Vorlesen, gleich für Kachel und Zeile.
  static String spoken({
    required String name,
    String kind = '',
    String size = '',
    String amount = '',
    bool needsCheck = false,
    bool done = false,
  }) =>
      [
        [kind, name].where((t) => t.isNotEmpty).join(' '),
        if (size.isNotEmpty) size,
        if (amount.isNotEmpty) amount,
        if (needsCheck) 'bitte prüfen',
        if (done) 'erledigt',
      ].join(', ');

  @override
  Widget build(BuildContext context) {
    final inner = width - 6;
    var style = TextStyle(
      fontSize: 14,
      height: 1.2,
      fontFamily: done ? null : AppText.strong, fontWeight: done ? FontWeight.w500 : FontWeight.w500,
      color: AppColors.primary,
      decoration: done ? TextDecoration.lineThrough : null,
    );
    style = style.copyWith(fontSize: fitWords(context, name, style, inner));
    return Semantics(
      container: true, // sonst verschmilzt ein einzelner Artikel mit der Überschrift
      button: true,
      label: spoken(name: name, kind: kind, size: size, amount: amount, needsCheck: needsCheck, done: done),
      onTap: onTap,
      onLongPress: onLongPress,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadius.basket(26),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Container(
            width: width,
            constraints: BoxConstraints(minHeight: minHeight),
            padding: const EdgeInsets.fromLTRB(3, 7, 3, 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ItemPicture(icon, size: 52, needsCheck: needsCheck, done: done),
              const SizedBox(height: 4),
              Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: style),
              if (kind.isNotEmpty)
                Text(
                  kind,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, height: 1.25, color: AppColors.primary),
                ),
              if (size.isNotEmpty || amount.isNotEmpty) ...[
                const SizedBox(height: 4),
                Wrap(alignment: WrapAlignment.center, spacing: 3, runSpacing: 3, children: [
                  if (size.isNotEmpty) AmountTag(size, outlined: true),
                  if (amount.isNotEmpty) AmountTag(amount, key: amountKey),
                ]),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
