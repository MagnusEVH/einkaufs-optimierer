// app/lib/features/shopping_list/shopping_list_screen.dart
//
// Liste bauen: Artikel als Kacheln mit Icon (Vorbild: Bring!) oder als Liste,
// gruppiert nach Warengruppe. Unsichere Artikel oben unter "Bitte prüfen".
// Abgehakt wird erst im Einkaufsmodus (TripScreen).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'paste_list_sheet.dart';
import '../../core/app_navigation.dart';
import '../../core/models/item_amount.dart';
import '../../core/models/list_item.dart';
import '../../core/models/store.dart';
import '../../core/services/item_icons.dart';
import '../../core/services/preferences_storage.dart';
import '../../core/services/wallet_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/item_tile.dart';
import '../../core/widgets/product_picker_sheet.dart';
import '../optimizer/optimizer_screen.dart';
import '../trip/trip_controller.dart';
import '../trip/trip_screen.dart';
import '../../core/services/item_groups.dart';
import 'amount_editor.dart';
import 'refine_picker.dart';
import 'variant_picker.dart';
import 'shopping_list_controller.dart';
import '../household/household_screen.dart';
import '../account/account_screen.dart';
import '../../core/services/list_sync.dart';
import '../../core/services/catalog_service.dart';
import '../../core/services/grundartikel.dart';
import '../../core/services/household_service.dart';
import '../../core/services/offer_watch_service.dart';
import '../../core/services/product_facets.dart';
import '../../core/services/telemetry.dart';
import '../offer_alert/offer_alert_section.dart';

/// Unsicher zugeordneter Freitext, den der Nutzer prüfen sollte.
bool itemNeedsCheck(ShoppingListItem item) {
  final matched = item.matchedProduct;
  final explicit = matched != null &&
      (item.pinned ||
          matched.name == item.rawText ||
          genericName(matched) == item.rawText ||
          ItemGroups.groupOf(matched)?.name == item.rawText ||
          (Refinement.parse(item.rawText)?.isRefined ?? false));
  if (item.isChecked || explicit) return false;
  // Nur echte Widersprüche: Text gehört klar zu einer anderen Warengruppe als
  // das zugeordnete Produkt (z. B. "saft" → Thunfisch). Alltagsartikel ohne
  // Preis (Gurke, Klopapier) und freier Text sind normal, nicht "prüfen"
  // (Wunsch 28.11., Vorbild Bring!). Ohne Preis zählt unten nur "… ohne Preis".
  return matched != null && ItemIcons.contradicts(item.rawText, matched);
}

String itemIcon(ShoppingListItem item) => ItemIcons.iconFor(item.rawText, product: item.matchedProduct);

class ShoppingListScreen extends ConsumerStatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  ConsumerState<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends ConsumerState<ShoppingListScreen> {
  static const _keyViewMode = 'list_view_tiles_v1';

  final TextEditingController _inputController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  List<ItemGroup> _suggestions = [];
  List<Grundartikel> _basics = [];
  bool _basicsFirst = false;
  bool _tiles = true;

  @override
  void initState() {
    super.initState();
    PreferencesStorage.loadJson(_keyViewMode).then((v) {
      if (v is bool && mounted) setState(() => _tiles = v);
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _toggleView() {
    setState(() => _tiles = !_tiles);
    PreferencesStorage.saveJson(_keyViewMode, _tiles);
  }

  void _onSearchChanged(String query) {
    // Menge gehört nicht zur Suche: "500 g erdb" sucht "erdb"
    final name = parseItemInput(query).name;
    // Vorschläge sind Grundartikel: "eier" → "Eier", nicht drei Eier-Produkte
    setState(() {
      final (:groups, :basics, :basicsFirst) = suggestItems(name);
      _suggestions = groups;
      _basics = basics;
      _basicsFirst = basicsFirst;
    });
  }

  List<Widget> _suggestionRows() {
    final groups = [
      for (final g in _suggestions)
        _SuggestionRow(group: g, onTap: () => _addGroup(g), onRefine: () => _addGroup(g, refine: true)),
    ];
    final basics = [for (final a in _basics) _BasicSuggestionRow(item: a, onTap: () => _addBasic(a))];
    return _basicsFirst ? [...basics, ...groups] : [...groups, ...basics];
  }

  /// Alltagsartikel angetippt: wie Eintippen, nur mit dem richtigen Namen.
  void _addBasic(Grundartikel a) {
    // Menge aus der Eingabe bleibt ("2 gurk" → 2 × Gurke)
    ref.read(shoppingListProvider.notifier).addItem(_inputController.text.trim(), name: a.name);
    _inputController.clear();
    setState(() {
      _suggestions = [];
      _basics = [];
    });
    _focusNode.requestFocus();
  }

  /// Liste vom Zettel oder aus einer Nachricht übernehmen (mehrere Zeilen).
  Future<void> _pasteList() async {
    final items = ref.read(shoppingListProvider).items;
    final lines = await showPasteListSheet(
      context,
      existingNames: [for (final it in items) if (!it.isChecked) it.rawText],
    );
    if (lines == null || lines.isEmpty || !mounted) return;
    final ctrl = ref.read(shoppingListProvider.notifier);
    // Umgekehrt anlegen: neue Artikel stehen oben, die Reihenfolge des Zettels bleibt.
    for (final line in lines.reversed) {
      ctrl.addItem(line);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${lines.length} Artikel übernommen')),
    );
  }

  void _submitItem() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    ref.read(shoppingListProvider.notifier).addItem(text);
    _inputController.clear();
    setState(() {
      _suggestions = [];
      _basics = [];
    });
    _focusNode.requestFocus(); // Schnell mehrere Artikel nacheinander eingeben
  }

  /// Grundartikel angetippt: auf die Liste, fertig ("Skyr"). Mit [refine]
  /// (Knopf "Anpassen") öffnet sich danach das Blatt mit Marke, Sorte, Größe;
  /// nach dem Schließen geht es im Eingabefeld weiter.
  void _addGroup(ItemGroup group, {bool refine = false}) {
    final text = _inputController.text.trim();
    final id = ref.read(shoppingListProvider.notifier).addItem(
          text,
          name: group.name,
          matchedProduct: group.hasVariants ? null : group.products.single,
        );
    _inputController.clear();
    setState(() {
      _suggestions = [];
      _basics = [];
    });
    if (id != null && refine && group.hasVariants) {
      Telemetry.track('refine_from_suggestion');
      _focusNode.unfocus();
      _openItemById(id).then((_) {
        if (mounted) _focusNode.requestFocus();
      });
    } else {
      _focusNode.requestFocus();
    }
  }

  Future<void> _showMatchPicker(ShoppingListItem item) async {
    final chosen = await showProductPicker(context, item.rawText);
    if (chosen != null) ref.read(shoppingListProvider.notifier).assignProduct(item.id, chosen);
  }

  void _openItem(ShoppingListItem item) => _openItemById(item.id);

  /// Grundartikel eines Listeneintrags ("Eier"), für die Sorten-Auswahl.
  ItemGroup? _groupOf(ShoppingListItem it) {
    final byName = Refinement.parse(it.rawText)?.group;
    if (byName != null) return byName;
    final m = it.matchedProduct;
    return m == null ? null : ItemGroups.groupOf(m);
  }

  Future<void> _openItemById(String id) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer(builder: (ctx, ref, _) {
        final current = ref.watch(shoppingListProvider).items.where((i) => i.id == id).firstOrNull;
        if (current == null) return const SizedBox(height: 120);
        final ctrl = ref.read(shoppingListProvider.notifier);
        final needsCheck = itemNeedsCheck(current);
        final cat = ItemIcons.categoryFor(current.rawText, product: current.matchedProduct);
        final group = _groupOf(current);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.l),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  ItemIconBox(itemIcon(current), size: 52),
                  const SizedBox(width: AppSpace.m),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        current.rawText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.title.copyWith(fontSize: 19),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        group != null && group.hasVariants
                            ? '${cat.name} · ${group.products.length} Sorten'
                            : current.matchedProduct == null
                                ? 'Kein Katalog-Treffer · ${cat.name}'
                                : '${current.matchedProduct!.brand ?? 'Eigenmarke'} · ${cat.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.small,
                      ),
                    ]),
                  ),
                ]),
                if (needsCheck) ...[
                  const SizedBox(height: AppSpace.m),
                  Container(
                    padding: const EdgeInsets.all(AppSpace.m),
                    decoration: BoxDecoration(color: AppColors.warningSoft, borderRadius: AppRadius.medium),
                    child: Text(
                      current.matchedProduct == null
                          ? 'Für diesen Text kennt die App kein Produkt. Ohne Zuordnung hat er keinen Preis.'
                          : 'Unsicher: Gemeint ist vielleicht „${current.matchedProduct!.name}“. Bitte prüfen.',
                      style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
                if (group != null && group.hasVariants) ...[
                  const SizedBox(height: AppSpace.xl),
                  RefinePicker(
                    key: ValueKey('refine_${group.name}'),
                    initial: Refinement.ofItem(current.rawText, pinned: current.pinned ? current.matchedProduct : null) ??
                        Refinement(group),
                    onChanged: (r) => ctrl.refine(current.id, r),
                  ),
                ],
                const SizedBox(height: AppSpace.l),
                AmountEditor(
                  amount: current.amount,
                  suggested: suggestedUnit(current.matchedProduct),
                  onChanged: (a) => ctrl.setAmount(current.id, a),
                ),
                const SizedBox(height: AppSpace.xl),
                FilledButton(
                  key: const Key('item_done'),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Fertig'),
                ),
                // Angebotsmelder: Bescheid geben, wenn das in der Nähe im Angebot ist
                if (const OfferWatchApi().available) ...[
                  const SizedBox(height: AppSpace.s),
                  OutlinedButton.icon(
                    key: const Key('item_offer_alert'),
                    icon: const Icon(Icons.notifications_none),
                    label: const Text('Melden, wenn im Angebot'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Telemetry.track('offer_watch_from_item');
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OfferWatchSearchScreen(
                            initialQuery: current.matchedProduct?.brand ?? current.rawText,
                          ),
                        ),
                      );
                    },
                  ),
                ],
                if (group == null || !group.hasVariants) ...[
                  const SizedBox(height: AppSpace.s),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.manage_search_rounded),
                    label: Text(current.matchedProduct == null ? 'Produkt zuordnen' : 'Anderes Produkt wählen'),
                    onPressed: () => _showMatchPicker(current),
                  ),
                ],
                if (current.isChecked) ...[
                  const SizedBox(height: AppSpace.s),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.undo_rounded),
                    label: const Text('Wieder offen'),
                    onPressed: () => ctrl.toggleChecked(current.id),
                  ),
                ],
                const SizedBox(height: AppSpace.s),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Von der Liste entfernen'),
                  onPressed: () {
                    ctrl.removeItem(current.id);
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  void _confirmClear() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Liste leeren?'),
        content: const Text('Alle Artikel werden von der Liste entfernt.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(
            onPressed: () {
              ref.read(shoppingListProvider.notifier).clearList();
              Navigator.pop(ctx);
            },
            child: const Text('Leeren'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingListProvider);
    final trip = ref.watch(tripProvider);
    final items = state.items;
    final check = items.where(itemNeedsCheck).toList();
    final rest = items.where((i) => !itemNeedsCheck(i)).toList();

    // Nach Warengruppe gruppieren, Standard-Reihenfolge
    final groups = <String, List<ShoppingListItem>>{};
    for (final it in rest) {
      groups.putIfAbsent(ItemIcons.categoryFor(it.rawText, product: it.matchedProduct).id, () => []).add(it);
    }
    final order = ItemIcons.defaultOrder.where(groups.containsKey).toList();
    final withoutPrice = items.where((i) => i.matchedProduct == null && !i.isChecked).length;
    final openCount = items.where((i) => !i.isChecked).length;

    return Scaffold(
      appBar: AppBar(
        title: const HouseholdTitle(title: 'Einkaufsliste'),
        actions: [
          IconButton(
            tooltip: 'Liste einfügen (Zettel, Notiz, Nachricht)',
            icon: const Icon(Icons.playlist_add_rounded),
            onPressed: _pasteList,
          ),
          IconButton(
            tooltip: _tiles ? 'Als Liste anzeigen' : 'Als Kacheln anzeigen',
            icon: Icon(_tiles ? Icons.view_list_outlined : Icons.grid_view_outlined),
            onPressed: _toggleView,
          ),
          IconButton(
            tooltip: 'Liste leeren',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: items.isEmpty ? null : _confirmClear,
          ),
        ],
      ),
      body: GestureDetector(
        onTap: () => _focusNode.unfocus(),
        child: CustomScrollView(
          slivers: [
            if (trip != null) SliverToBoxAdapter(child: _TripBanner(trip: trip)),
            SliverToBoxAdapter(child: _buildInput()),
            const SliverToBoxAdapter(child: _SyncBar()),
            const SliverToBoxAdapter(child: _OfferStatusBar()),
            if (items.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: _buildEmpty())
            else ...[
              if (check.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SectionHeader('Bitte prüfen (${check.length})',
                      trailing: const Text('antippen', style: TextStyle(fontSize: 12, color: AppColors.warning))),
                ),
                _buildItems(check),
              ],
              for (final catId in order) ...[
                SliverToBoxAdapter(child: SectionHeader(ItemIcons.byId(catId).name)),
                _buildItems(groups[catId]!),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: AppSpace.xl)),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.m, AppSpace.l, AppSpace.m),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (items.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s),
                  child: Text(
                    '$openCount Artikel'
                    '${withoutPrice > 0 ? ' · $withoutPrice ohne Preis' : ''}'
                    '${check.isNotEmpty ? ' · ${check.length} prüfen' : ''}',
                    style: AppText.small,
                    textAlign: TextAlign.center,
                  ),
                ),
              FilledButton.icon(
                icon: const Icon(Icons.route_rounded),
                label: Text(trip != null ? 'Neu planen' : 'Einkauf planen'),
                onPressed: openCount == 0
                    ? null
                    : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OptimizerResultScreen())),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInput() {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _inputController,
            focusNode: _focusNode,
            onChanged: _onSearchChanged,
            onSubmitted: (_) => _submitItem(),
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: 'Was brauchst du?',
              prefixIcon: const Icon(Icons.add_rounded, color: AppColors.primary),
              suffixIcon: _inputController.text.isEmpty
                  ? null
                  : IconButton(tooltip: 'Hinzufügen', icon: const Icon(Icons.check_circle, color: AppColors.primary), onPressed: () => _submitItem()),
            ),
          ),
          if (_suggestions.isNotEmpty || _basics.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: AppSpace.s),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppRadius.medium,
                border: Border.all(color: AppColors.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    for (final (i, row) in _suggestionRows().indexed) ...[
                      if (i > 0) const Divider(indent: AppSpace.m + 36 + AppSpace.m),
                      row,
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.all(AppSpace.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🛒', style: TextStyle(fontSize: 56)),
          const SizedBox(height: AppSpace.m),
          const Text('Deine Liste ist leer', style: AppText.title),
          const SizedBox(height: AppSpace.xs),
          const Text('Tippe oben, was du brauchst. Die App sucht danach die günstigste Route.',
              style: AppText.small, textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.m),
          OutlinedButton.icon(
            icon: const Icon(Icons.playlist_add_rounded),
            label: const Text('Zettel oder Liste einfügen'),
            onPressed: _pasteList,
          ),
        ],
      ),
    );
  }

  Widget _buildItems(List<ShoppingListItem> list) {
    if (_tiles) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
        // Reihen statt starrem Raster: Eine nicht volle Reihe wird auf die ganze
        // Breite gestreckt (breite Kacheln), so wirkt jede Warengruppe vollständig.
        sliver: SliverLayoutBuilder(builder: (context, constraints) {
          final cols = (constraints.crossAxisExtent / 112).floor().clamp(3, 6);
          final tileSize = (constraints.crossAxisExtent - (cols - 1) * AppSpace.s) / cols;
          final rows = <List<ShoppingListItem>>[
            for (var i = 0; i < list.length; i += cols) list.sublist(i, i + cols > list.length ? list.length : i + cols),
          ];
          return SliverList.separated(
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpace.s),
            itemBuilder: (context, r) {
              final row = rows[r];
              final full = row.length == cols;
              return SizedBox(
                height: full ? tileSize / 0.95 : 68,
                child: Row(children: [
                  for (var k = 0; k < row.length; k++) ...[
                    if (k > 0) const SizedBox(width: AppSpace.s),
                    Expanded(
                      child: ItemTile(
                        key: ValueKey(row[k].id),
                        icon: itemIcon(row[k]),
                        name: listName(row[k].rawText),
                        amount: row[k].amount.label,
                        needsCheck: itemNeedsCheck(row[k]),
                        done: row[k].isChecked,
                        onTap: () => _openItem(row[k]),
                      ),
                    ),
                  ],
                ]),
              );
            },
          );
        }),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
      sliver: SliverList.separated(
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpace.xs),
        itemBuilder: (context, i) {
          final it = list[i];
          final needsCheck = itemNeedsCheck(it);
          final ctrl = ref.read(shoppingListProvider.notifier);
          return Dismissible(
            key: ValueKey(it.id),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: AppSpace.l),
              decoration: BoxDecoration(color: AppColors.danger, borderRadius: AppRadius.medium),
              child: const Icon(Icons.delete, color: Colors.white),
            ),
            onDismissed: (_) => ctrl.removeItem(it.id),
            child: Material(
              color: needsCheck ? AppColors.warningSoft : AppColors.surface,
              borderRadius: AppRadius.medium,
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: AppRadius.medium, side: const BorderSide(color: AppColors.line)),
                leading: ItemIconBox(itemIcon(it), size: 40, dimmed: it.isChecked),
                title: Text(
                  listName(it.rawText),
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    decoration: it.isChecked ? TextDecoration.lineThrough : null,
                    color: it.isChecked ? AppColors.inkSubtle : AppColors.ink,
                  ),
                ),
                subtitle: needsCheck
                    ? Text(it.matchedProduct == null ? 'Kein Katalog-Treffer, tippen' : 'Unsicher, tippen zum Prüfen',
                        style: const TextStyle(color: AppColors.warning, fontSize: 12, fontWeight: FontWeight.w500))
                    : null,
                // Nur das Ding an sich; Menge klein daneben, wenn angegeben
                trailing: it.amount.isDefault
                    ? null
                    : Text(it.amount.label,
                        key: ValueKey('amount_${it.id}'),
                        style: AppText.small.copyWith(color: AppColors.inkMuted, fontWeight: FontWeight.w500)),
                onTap: () => _openItem(it),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Hinweis auf einen laufenden Einkauf.
class _TripBanner extends StatelessWidget {
  final ShoppingTrip trip;
  const _TripBanner({required this.trip});

  @override
  Widget build(BuildContext context) {
    final stop = trip.stops.isEmpty ? null : trip.stops[trip.currentStop.clamp(0, trip.stops.length - 1)];
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, 0),
      child: Material(
        color: AppColors.primaryDark,
        borderRadius: AppRadius.medium,
        child: InkWell(
          borderRadius: AppRadius.medium,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TripScreen())),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.m),
            child: Row(children: [
              const Icon(Icons.shopping_cart_checkout_rounded, color: Colors.white),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Einkauf läuft', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  Text(
                    '${trip.doneCount} von ${trip.totalCount} im Wagen${stop != null ? ' · ${stop.name}' : ''}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ]),
              ),
              const Text('Fortsetzen', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              const Icon(Icons.chevron_right, color: Colors.white),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Wie aktuell sind die Angebote je Kette? Tippen öffnet die Wochenrunde.
class _OfferStatusBar extends StatelessWidget {
  const _OfferStatusBar();

  static const _chains = [
    SupermarketChain.rewe,
    SupermarketChain.lidl,
    SupermarketChain.aldi_sued,
    SupermarketChain.netto,
    SupermarketChain.dm,
    SupermarketChain.rossmann,
  ];

  static String _short(SupermarketChain c) => switch (c) {
        SupermarketChain.aldi_sued => 'ALDI',
        SupermarketChain.aldi_nord => 'ALDI Nord',
        SupermarketChain.dm => 'dm',
        _ => c.displayName,
      };

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: WalletService.offersRevision,
      builder: (context, _, __) {
        final now = DateTime.now();
        final latest = <SupermarketChain, DateTime>{};
        for (final o in WalletService.weeklyOffers) {
          if (!o.id.startsWith('imp-') || !o.isValidAt(now) || o.validTo == null) continue;
          final cur = latest[o.chain];
          if (cur == null || o.validTo!.isAfter(cur)) latest[o.chain] = o.validTo!;
        }
        final missing = _chains.where((c) => !latest.containsKey(c)).length;
        return Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.m, AppSpace.l, 0),
          child: InkWell(
            borderRadius: AppRadius.medium,
            onTap: () => AppTab.current.value = AppTab.offers,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.s),
              decoration: BoxDecoration(
                color: missing == 0 ? AppColors.primaryFaint : AppColors.surface,
                borderRadius: AppRadius.medium,
                border: Border.all(color: AppColors.line),
              ),
              child: Row(children: [
                const Icon(Icons.local_offer_outlined, size: 18, color: AppColors.inkMuted),
                const SizedBox(width: AppSpace.s),
                Expanded(
                  child: Text(
                    latest.isEmpty
                        ? 'Noch keine Angebote übernommen'
                        : [
                            for (final c in _chains)
                              if (latest.containsKey(c)) '${_short(c)} bis ${latest[c]!.day}.${latest[c]!.month}.',
                            if (missing > 0) '$missing ${missing == 1 ? 'Kette' : 'Ketten'} offen',
                          ].join(' · '),
                    style: AppText.small,
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                Text(missing == 0 ? 'aktuell' : 'Wochenrunde', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.primary)),
                const Icon(Icons.chevron_right, size: 18, color: AppColors.primary),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Zustand der gemeinsamen Liste: übernehmen, offline, abgemeldet, neu laden.
/// Unsichtbar, solange alles stimmt.
class _SyncBar extends ConsumerWidget {
  const _SyncBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(shoppingListProvider);
    if (!st.shared) return const SizedBox.shrink();
    final ctrl = ref.read(shoppingListProvider.notifier);
    final household = ref.watch(householdProvider).current?.name ?? 'den Haushalt';

    Widget bar(String text, {Color color = AppColors.surfaceAlt, Color ink = AppColors.inkMuted, List<Widget> actions = const []}) =>
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.m, AppSpace.l, 0),
          child: Container(
            key: const Key('sync_bar'),
            padding: const EdgeInsets.fromLTRB(AppSpace.m, AppSpace.s, AppSpace.xs, AppSpace.s),
            decoration: BoxDecoration(color: color, borderRadius: AppRadius.medium),
            child: Row(children: [
              Expanded(child: Text(text, style: AppText.small.copyWith(color: ink))),
              ...actions,
            ]),
          ),
        );

    if (st.needsReload) {
      return bar('Es gibt eine neue Version. Bitte die App neu laden.',
          color: AppColors.warningSoft, ink: AppColors.warning);
    }
    if (st.problem == SyncProblem.signedOut) {
      return bar('Anmeldung abgelaufen. Deine Änderungen bleiben auf dem Gerät.',
          color: AppColors.warningSoft,
          ink: AppColors.warning,
          actions: [
            TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen())),
              child: const Text('Anmelden'),
            ),
          ]);
    }
    if (st.problem == SyncProblem.offline) {
      final n = st.pendingCount;
      return bar(
          n == 0
              ? 'Offline. Du siehst den letzten Stand.'
              : 'Offline. ${n == 1 ? '1 Änderung wartet' : '$n Änderungen warten'} und geht raus, sobald wieder Netz da ist.',
          actions: [TextButton(onPressed: ctrl.syncNow, child: const Text('Erneut'))]);
    }
    if (st.importable > 0) {
      return bar(
          '${st.importable == 1 ? '1 Artikel' : '${st.importable} Artikel'} von diesem Gerät in "$household" übernehmen?',
          color: AppColors.primaryFaint,
          ink: AppColors.primaryDark,
          actions: [
            TextButton(key: const Key('import_no'), onPressed: ctrl.declineImport, child: const Text('Nein')),
            TextButton(key: const Key('import_yes'), onPressed: ctrl.importLocal, child: const Text('Übernehmen')),
          ]);
    }
    if (st.errorMessage != null) return bar(st.errorMessage!, color: AppColors.dangerSoft, ink: AppColors.danger);
    return const SizedBox.shrink();
  }
}

/// Vorschläge zur Eingabe, höchstens sechs: Grundartikel mit Preisen und
/// Alltagsartikel ohne Preis. Trifft ein Alltagsartikel die Eingabe direkt
/// ("Klöße"), die Preis-Treffer aber nur ungefähr, steht er oben.
({List<ItemGroup> groups, List<Grundartikel> basics, bool basicsFirst}) suggestItems(String name, {int limit = 6}) {
  if (name.trim().isEmpty) return (groups: const [], basics: const [], basicsFirst: false);
  final q = name.trim().toLowerCase();
  final groups = ItemGroups.search(name, limit: 5);
  final known = {for (final g in groups) g.name.toLowerCase()};
  final basics = [
    for (final a in Grundartikel.search(name, limit: limit + groups.length))
      if (!known.contains(a.name.toLowerCase())) a,
  ];
  final direct = [for (final a in basics) if (a.matchesStart(name)) a];
  final groupDirect = groups.any((g) => g.name.toLowerCase().startsWith(q) || g.keywords.any((k) => k.startsWith(q)));
  // "buttre" ist Butter mit Dreher, nicht der Anfang von Buttermilch. Nennt der
  // erste Alltagsartikel das Wort genauso gut ("schinkne" → Schinken), bleibt er oben.
  final groupTypo = groups.any((g) => [g.name, ...g.keywords].any((k) => CatalogService.isTypoOf(name, k)));
  final top = basics.firstOrNull;
  final basicFits = top != null && (top.matchesStart(name, typos: false) || CatalogService.isTypoOf(name, top.name));
  // Direkte Treffer behalten mindestens die Hälfte der Plätze
  final reserved = direct.length.clamp(0, limit ~/ 2);
  final shownGroups = groups.take(limit - reserved).toList();
  return (
    groups: shownGroups,
    basics: basics.take(limit - shownGroups.length).toList(),
    basicsFirst: direct.isNotEmpty && !groupDirect && (basicFits || !groupTypo),
  );
}

/// Vorschlag unter dem Eingabefeld: Icon, Grundartikel, darunter
/// "3 Sorten · ab 1,99 €", rechts der Hinzufügen-Knopf. Antippen legt den
/// Grundartikel auf die Liste; "Anpassen" darunter führt zu Marke und Sorte.
class _SuggestionRow extends StatelessWidget {
  final ItemGroup group;
  final VoidCallback onTap;
  final VoidCallback onRefine;
  const _SuggestionRow({required this.group, required this.onTap, required this.onRefine});

  @override
  Widget build(BuildContext context) {
    final g = group;
    final brand = g.products.first.brand ?? '';
    final detail = [
      if (g.hasVariants) '${g.products.length} Sorten',
      if (!g.hasVariants && brand.trim().isNotEmpty && brand != 'Eigenmarke') brand,
      if (g.fromPrice != null) 'ab ${formatCents(g.fromPrice!)}',
    ].join(' · ');
    return InkWell(
      key: Key('suggestion_${g.name}'),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.s),
          child: Row(children: [
            ItemIconBox(ItemIcons.iconFor(g.name, product: g.products.first), size: 36),
            const SizedBox(width: AppSpace.m),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.tiny.copyWith(fontFeatures: AppText.tab),
                  ),
                ],
                if (g.hasVariants)
                  TextButton.icon(
                    key: Key('refine_${g.name}'),
                    onPressed: onRefine,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Anpassen'),
                  ),
              ]),
            ),
            const SizedBox(width: AppSpace.s),
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.primaryFaint, shape: BoxShape.circle),
              child: const Icon(Icons.add_rounded, size: 20, color: AppColors.primary),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Vorschlag aus dem Alltagsartikel-Katalog (Gurke, Klopapier): ohne Preis,
/// sonst wie ein Grundartikel aus dem Preis-Katalog.
class _BasicSuggestionRow extends StatelessWidget {
  final Grundartikel item;
  final VoidCallback onTap;
  const _BasicSuggestionRow({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        key: Key('suggestion_${item.name}'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.s),
            child: Row(children: [
              ItemIconBox(item.icon, size: 36),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
                  const SizedBox(height: 1),
                  Text(ItemIcons.byId(item.category).name, maxLines: 1, style: AppText.tiny),
                ]),
              ),
              const SizedBox(width: AppSpace.s),
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.primaryFaint, shape: BoxShape.circle),
                child: const Icon(Icons.add_rounded, size: 20, color: AppColors.primary),
              ),
            ]),
          ),
        ),
      );
}
