// app/lib/features/shopping_list/list_baskets.dart
//
// Die gefüllte Liste: je Warengruppe ein farbiger Korb. Kacheln: Körbe teilen
// sich eine Reihe, so breit wie ihr Inhalt. Zeilen: ein Korb je Reihe, nach
// links wischen löscht.

import 'package:flutter/material.dart';
import '../../core/models/list_item.dart';
import '../../core/services/item_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/item_tile.dart';
import 'item_label.dart';

/// Farbe einer Warengruppe.
Color basketColor(String categoryId) {
  final i = ItemIcons.categories.indexWhere((c) => c.id == categoryId);
  return i < 0 ? AppColors.baskets.last : AppColors.baskets[i];
}

/// Ein Korb: Warengruppe oder „Bitte prüfen“.
class BasketGroup {
  final String title;
  final Color color;
  final bool check;
  final List<ShoppingListItem> items;
  const BasketGroup({required this.title, required this.color, required this.items, this.check = false});

  BasketGroup withItems(List<ShoppingListItem> items) =>
      BasketGroup(title: title, color: color, check: check, items: items);
}

/// Was Kachel und Zeile über einen Eintrag wissen müssen.
class BasketActions {
  final String Function(ShoppingListItem) iconOf;
  final ValueChanged<ShoppingListItem> onOpen;
  final ValueChanged<ShoppingListItem> onRemove;

  /// Gerade hinzugefügt: Das Bild fällt einmal in den Korb, danach [onLanded].
  final bool Function(ShoppingListItem) isFresh;
  final VoidCallback onLanded;
  const BasketActions({required this.iconOf, required this.onOpen, required this.onRemove, required this.isFresh, required this.onLanded});
}

const _gap = AppSpace.s;

/// Spalten für [width]: am Handy drei (bei großer Schrift zwei), am PC mehr.
int basketColumns(double width, double textScale) => width < 520
    ? (width / (92 * textScale)).floor().clamp(2, 3)
    : (width / (124 * textScale)).floor().clamp(3, 8);

int _spanOf(BasketGroup g, int cols) => g.check ? g.items.length.clamp(2, cols) : g.items.length.clamp(1, cols);

/// Verteilt die Körbe der Reihe nach auf Reihen mit [cols] Spalten.
List<List<BasketGroup>> packBaskets(List<BasketGroup> groups, int cols) {
  final rows = <List<BasketGroup>>[];
  var used = cols;
  for (final g in groups) {
    final span = _spanOf(g, cols);
    if (used + span > cols) {
      rows.add([]);
      used = 0;
    }
    rows.last.add(g);
    used += span;
  }
  return rows;
}

/// Eine Reihe Körbe in der Kachelansicht, alle gleich hoch.
class BasketTileRow extends StatelessWidget {
  final List<BasketGroup> groups;
  final int cols;
  final double width;
  final BasketActions actions;
  const BasketTileRow({
    super.key,
    required this.groups,
    required this.cols,
    required this.width,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final spans = groups.fold(0, (sum, g) => sum + _spanOf(g, cols));
    var unit = (width - _gap * (groups.length - 1)) / spans;
    // Am PC wird ein einzelner kleiner Korb nicht über die ganze Breite gezogen
    if (cols > 3) unit = unit.clamp(0, 1.5 * width / cols).toDouble();
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, g) in groups.indexed) ...[
          if (i > 0) const SizedBox(width: _gap),
          SizedBox(width: unit * _spanOf(g, cols), child: _tiles(context, g, unit * _spanOf(g, cols))),
        ],
      ]),
    );
  }

  Widget _tiles(BuildContext context, BasketGroup g, double width) {
    // Ausgewogene Reihen: vier Artikel stehen 2 + 2, nicht 3 + 1
    final lines = (g.items.length / cols).ceil();
    final perLine = (g.items.length / lines).ceil();
    const pad = 4.0;
    final tile = (width - 2 * pad - (g.check ? 4 : 0)) / perLine;
    return _BasketFrame(
      group: g,
      centered: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(pad, 3, pad, 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < g.items.length; i += perLine)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final it in g.items.skip(i).take(perLine)) _tile(context, it, g, tile)],
            ),
        ]),
      ),
    );
  }

  Widget _tile(BuildContext context, ShoppingListItem it, BasketGroup g, double width) {
    final l = ItemLabel.of(it);
    return KeyedSubtree(
      key: ValueKey(it.id),
      child: _DropIn(
        active: actions.isFresh(it),
        onLanded: actions.onLanded,
        child: ItemTile(
          icon: actions.iconOf(it),
          name: l.name,
          kind: l.kind,
          size: l.size,
          amount: l.amount,
          amountKey: ValueKey('amount_${it.id}'),
          width: width,
          minHeight: g.check ? 86 : 104,
          needsCheck: g.check,
          done: it.isChecked,
          onTap: () => actions.onOpen(it),
        ),
      ),
    );
  }
}

/// Ein Korb in der Zeilenansicht.
class BasketLines extends StatelessWidget {
  final BasketGroup group;
  final BasketActions actions;
  const BasketLines({super.key, required this.group, required this.actions});

  @override
  Widget build(BuildContext context) => _BasketFrame(
        group: group,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(children: [
            for (final (i, it) in group.items.indexed) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.marineLine, indent: 4, endIndent: 4),
              _line(context, it),
            ],
          ]),
        ),
      );

  Widget _line(BuildContext context, ShoppingListItem it) {
    final l = ItemLabel.of(it);
    final hint = group.check
        ? (it.matchedProduct == null ? 'Kein passendes Produkt, tippen' : 'Unsicher, tippen zum Prüfen')
        : l.kind;
    void open() => actions.onOpen(it);
    return Dismissible(
      key: ValueKey(it.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpace.l),
        color: AppColors.danger,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => actions.onRemove(it),
      child: Semantics(
        container: true,
        button: true,
        label: ItemTile.spoken(
          name: l.name,
          kind: l.kind,
          size: l.size,
          amount: l.amount,
          needsCheck: group.check,
          done: it.isChecked,
        ),
        onTap: open,
        excludeSemantics: true,
        child: Material(
          color: group.color,
          child: InkWell(
            onTap: open,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: 6),
                child: Row(children: [
                  _DropIn(
                    active: actions.isFresh(it),
        onLanded: actions.onLanded,
                    child: ItemPicture(actions.iconOf(it), size: 38, needsCheck: group.check, done: it.isChecked),
                  ),
                  const SizedBox(width: AppSpace.m),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(
                        l.name,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.25,
                          fontFamily: it.isChecked ? null : AppText.strong, fontWeight: it.isChecked ? FontWeight.w500 : FontWeight.w500,
                          color: AppColors.primary,
                          decoration: it.isChecked ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (hint.isNotEmpty)
                        Text(
                          hint,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.3,
                            color: group.check ? AppColors.warningDeep : AppColors.primary,
                          ),
                        ),
                    ]),
                  ),
                  if (l.size.isNotEmpty || l.amount.isNotEmpty) ...[
                    const SizedBox(width: AppSpace.s),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: Wrap(alignment: WrapAlignment.end, spacing: 3, runSpacing: 3, children: [
                        if (l.size.isNotEmpty) AmountTag(l.size, outlined: true, fontSize: 14),
                        if (l.amount.isNotEmpty)
                          AmountTag(l.amount, key: ValueKey('amount_${it.id}'), fontSize: 14),
                      ]),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Farbige Fläche mit Kopfzeile, unten rund wie ein Korb.
class _BasketFrame extends StatelessWidget {
  final BasketGroup group;
  final bool centered;
  final Widget child;
  const _BasketFrame({required this.group, required this.child, this.centered = false});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: centered && !group.check ? 12 : 13,
      height: 1.1,
      fontFamily: AppText.strong, fontWeight: FontWeight.w500,
      color: group.check ? AppColors.warningDeep : AppColors.primary,
    );
    final title = Text(group.title, textAlign: centered && !group.check ? TextAlign.center : TextAlign.start, style: style);
    final shape = AppRadius.basket(centered ? 30 : 24);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: group.color, borderRadius: shape),
      // Der Rahmen liegt obenauf, damit ihn die Zeilen nicht verdecken
      foregroundDecoration: group.check
          ? BoxDecoration(borderRadius: shape, border: Border.all(color: AppColors.brass, width: 2))
          : null,
      padding: group.check ? const EdgeInsets.all(2) : EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          constraints: const BoxConstraints(minHeight: 30),
          padding: EdgeInsets.symmetric(horizontal: centered && !group.check ? 6 : 14, vertical: 2),
          alignment: centered && !group.check ? Alignment.center : Alignment.centerLeft,
          color: group.check ? AppColors.checkHead : AppColors.marineTint,
          child: Semantics(
            header: true,
            child: group.check
                ? Row(children: [Expanded(child: title), const SizedBox(width: AppSpace.s), Text('antippen', style: style)])
                : title,
          ),
        ),
        child,
      ]),
    );
  }
}

/// Neuer Artikel: fällt einmal kurz von oben in seinen Korb.
class _DropIn extends StatelessWidget {
  final bool active;
  final VoidCallback onLanded;
  final Widget child;
  const _DropIn({required this.active, required this.onLanded, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: active && !MediaQuery.disableAnimationsOf(context) ? 0 : 1, end: 1),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        onEnd: active ? onLanded : null,
        builder: (context, t, child) =>
            Transform.translate(offset: Offset(0, -20 * (1 - t)), child: Opacity(opacity: t, child: child)),
        child: child,
      );
}

/// Ruhiger Platzhalter, solange die Liste lädt (statt kurz „leer“ zu zeigen).
class ListLoading extends StatelessWidget {
  const ListLoading({super.key});

  @override
  Widget build(BuildContext context) {
    Widget block(double height, double bottom) => Container(
          height: height,
          decoration: BoxDecoration(color: AppColors.sand, borderRadius: AppRadius.basket(bottom)),
        );
    return Semantics(
      label: 'Liste wird geladen',
      child: Column(key: const Key('list_loading'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        block(48, 12),
        const SizedBox(height: _gap),
        block(142, 30),
        const SizedBox(height: _gap),
        Row(children: [
          Expanded(child: block(142, 30)),
          const SizedBox(width: _gap),
          Expanded(flex: 2, child: block(142, 30)),
        ]),
      ]),
    );
  }
}
