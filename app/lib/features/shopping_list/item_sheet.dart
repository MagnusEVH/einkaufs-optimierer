// app/lib/features/shopping_list/item_sheet.dart
//
// Artikel-Blatt (Kachel oder Zeile antippen): Menge, Anpassen (Marke, Sorte,
// Größe), Angebotsmelder, Zuordnung, Entfernen. „Fertig“ bleibt unten sichtbar.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/item_amount.dart';
import '../../core/models/list_item.dart';
import '../../core/services/item_groups.dart';
import '../../core/services/item_icons.dart';
import '../../core/services/offer_watch_service.dart';
import '../../core/services/product_facets.dart';
import '../../core/services/telemetry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/item_tile.dart';
import '../../core/widgets/product_picker_sheet.dart';
import '../offer_alert/offer_alert_section.dart';
import 'amount_editor.dart';
import 'list_baskets.dart';
import 'refine_picker.dart';
import 'shopping_list_controller.dart';
import 'shopping_list_screen.dart' show itemIcon, itemNeedsCheck;

/// Form aller Blätter der Einkaufsliste.
const listSheetShape = RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26)));

/// Hauptknopf der Blätter in Korbform.
final listSheetButton = FilledButton.styleFrom(
  foregroundColor: AppColors.ivory,
  disabledBackgroundColor: AppColors.off,
  disabledForegroundColor: AppColors.offInk,
  minimumSize: const Size(48, 54),
  visualDensity: VisualDensity.standard,
  textStyle: AppText.button,
  shape: RoundedRectangleBorder(borderRadius: AppRadius.basket(25, top: 10)),
);

/// Öffnet das Blatt. Mit [refine] steht „Anpassen“ gleich oben.
Future<void> showItemSheet(BuildContext context, String id, {bool refine = false}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      shape: listSheetShape,
      builder: (_) => _ItemSheet(id: id, refine: refine),
    );

class _ItemSheet extends ConsumerStatefulWidget {
  final String id;
  final bool refine;
  const _ItemSheet({required this.id, required this.refine});

  @override
  ConsumerState<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends ConsumerState<_ItemSheet> {
  final _refineKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.refine) _showRefine();
  }

  /// „Anpassen“ nach oben holen, auch nach jeder Stufe.
  void _showRefine() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _refineKey.currentContext;
        if (target != null) Scrollable.ensureVisible(target);
      });

  /// Grundartikel eines Listeneintrags ("Eier"), für die Sorten-Auswahl.
  ItemGroup? _groupOf(ShoppingListItem it) {
    final byName = Refinement.parse(it.rawText)?.group;
    if (byName != null) return byName;
    final m = it.matchedProduct;
    return m == null ? null : ItemGroups.groupOf(m);
  }

  Future<void> _pickProduct(ShoppingListItem item) async {
    final chosen = await showProductPicker(context, item.rawText);
    if (chosen != null) ref.read(shoppingListProvider.notifier).assignProduct(item.id, chosen);
  }

  void _openOfferWatch(ShoppingListItem item) {
    final navigator = Navigator.of(context);
    navigator.pop();
    Telemetry.track('offer_watch_from_item');
    navigator.push(MaterialPageRoute(
      builder: (_) => OfferWatchSearchScreen(initialQuery: item.matchedProduct?.brand ?? item.rawText),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(shoppingListProvider).items.where((i) => i.id == widget.id).firstOrNull;
    if (current == null) return const SizedBox(height: 120);
    final ctrl = ref.read(shoppingListProvider.notifier);
    final cat = ItemIcons.categoryFor(current.rawText, product: current.matchedProduct);
    final group = _groupOf(current);
    final variants = group != null && group.hasVariants;
    final secondary = OutlinedButton.styleFrom(
      foregroundColor: AppColors.primary,
      backgroundColor: AppColors.paper,
      minimumSize: const Size(48, 48),
      side: const BorderSide(color: AppColors.primary, width: 1.5),
      textStyle: AppText.button.copyWith(fontSize: 16),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.basket(22, top: 10)),
    );

    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.m),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  ItemIconBox(itemIcon(current), size: 64, color: basketColor(cat.id)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(current.rawText, style: AppText.round.copyWith(fontSize: 21, height: 1.2)),
                      const SizedBox(height: 2),
                      Text(
                        variants
                            ? '${cat.name} · ${group.products.length} Sorten'
                            : current.matchedProduct == null
                                ? 'Kein passendes Produkt · ${cat.name}'
                                : '${current.matchedProduct!.brand ?? 'Eigenmarke'} · ${cat.name}',
                        style: const TextStyle(fontSize: 13, height: 1.3, color: AppColors.slate),
                      ),
                    ]),
                  ),
                ]),
                if (itemNeedsCheck(current)) ...[
                  const SizedBox(height: AppSpace.m),
                  Container(
                    padding: const EdgeInsets.all(AppSpace.m),
                    decoration: BoxDecoration(color: AppColors.checkBasket, borderRadius: AppRadius.medium),
                    child: Text(
                      current.matchedProduct == null
                          ? 'Für diesen Text kennt die App kein Produkt. Ohne Zuordnung hat er keinen Preis.'
                          : 'Unsicher: Gemeint ist vielleicht „${current.matchedProduct!.name}“. Bitte prüfen.',
                      style: const TextStyle(fontSize: 15, color: AppColors.warningDeep, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpace.s),
                AmountEditor(
                  amount: current.amount,
                  suggested: suggestedUnit(current.matchedProduct),
                  onChanged: (a) => ctrl.setAmount(current.id, a),
                ),
                if (variants) ...[
                  SizedBox(key: _refineKey, height: AppSpace.l),
                  RefinePicker(
                    key: ValueKey('refine_${group.name}'),
                    initial: Refinement.ofItem(current.rawText, pinned: current.pinned ? current.matchedProduct : null) ??
                        Refinement(group),
                    onChanged: (r) {
                      ctrl.refine(current.id, r);
                      _showRefine();
                    },
                  ),
                ],
                const SizedBox(height: AppSpace.l),
                // Angebotsmelder: Bescheid geben, wenn das in der Nähe im Angebot ist
                if (const OfferWatchApi().available) ...[
                  OutlinedButton.icon(
                    key: const Key('item_offer_alert'),
                    style: secondary,
                    icon: const Icon(Icons.notifications_none),
                    label: const Text('Melden, wenn im Angebot'),
                    onPressed: () => _openOfferWatch(current),
                  ),
                  const SizedBox(height: AppSpace.s),
                ],
                if (!variants) ...[
                  OutlinedButton.icon(
                    style: secondary,
                    icon: const Icon(Icons.manage_search_rounded),
                    label: Text(current.matchedProduct == null ? 'Produkt zuordnen' : 'Anderes Produkt wählen'),
                    onPressed: () => _pickProduct(current),
                  ),
                  const SizedBox(height: AppSpace.s),
                ],
                if (current.isChecked) ...[
                  OutlinedButton.icon(
                    style: secondary,
                    icon: const Icon(Icons.undo_rounded),
                    label: const Text('Wieder offen'),
                    onPressed: () => ctrl.toggleChecked(current.id),
                  ),
                  const SizedBox(height: AppSpace.s),
                ],
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    minimumSize: const Size(48, 48),
                    textStyle: AppText.button.copyWith(fontSize: 16),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Von der Liste entfernen'),
                  onPressed: () {
                    ctrl.removeItem(current.id);
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.marineTint))),
          padding: const EdgeInsets.fromLTRB(AppSpace.l, 10, AppSpace.l, AppSpace.m),
          child: FilledButton(
            key: const Key('item_done'),
            style: listSheetButton,
            onPressed: () => Navigator.pop(context),
            child: const Text('Fertig'),
          ),
        ),
      ]),
    );
  }
}
