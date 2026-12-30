// app/lib/features/shopping_list/shopping_list_screen.dart
//
// Liste bauen: Artikel mit Bild als Kacheln oder Zeilen, je Warengruppe ein
// farbiger Korb (list_baskets.dart). Leer: Begrüßung mit Korbster (list_header.dart). Unsichere Artikel oben unter "Bitte prüfen".
// Abgehakt wird erst im Einkaufsmodus (TripScreen).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'paste_list_sheet.dart';
import '../../core/models/item_amount.dart';
import '../../core/models/list_item.dart';
import '../../core/services/item_icons.dart';
import '../../core/services/preferences_storage.dart';
import '../../core/services/household_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/item_tile.dart';
import '../optimizer/optimizer_screen.dart';
import '../trip/trip_controller.dart';
import '../../core/services/item_groups.dart';
import 'item_sheet.dart';
import 'list_baskets.dart';
import 'list_header.dart';
import 'list_strips.dart';
import 'usual_items.dart';
import 'variant_picker.dart';
import 'shopping_list_controller.dart';
import '../../core/services/catalog_service.dart';
import '../../core/services/grundartikel.dart';
import '../../core/services/product_facets.dart';
import '../../core/services/telemetry.dart';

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
  final ScrollController _scroll = ScrollController();

  /// „Wie gewohnt“, null bis die Liste geladen ist.
  List<Grundartikel>? _usual;
  bool _wasEmpty = false;

  /// Zuletzt hinzugefügt und wie oft schon, für die kurze Bewegung.
  String? _freshId;
  int _drops = 0;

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
    _scroll.dispose();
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
    // Vorschläge stehen direkt unter dem Feld, auch wenn man unten in der Liste war
    if (name.isNotEmpty && _scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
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
    _added(ref.read(shoppingListProvider.notifier).addItem(_inputController.text.trim(), name: a.name));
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
    _added(ref.read(shoppingListProvider.notifier).addItem(text));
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
    _added(id);
    _inputController.clear();
    setState(() {
      _suggestions = [];
      _basics = [];
    });
    if (id != null && refine && group.hasVariants) {
      Telemetry.track('refine_from_suggestion');
      _focusNode.unfocus();
      _openItemById(id, refine: true).then((_) {
        if (mounted) _focusNode.requestFocus();
      });
    } else {
      _focusNode.requestFocus();
    }
  }

  void _openItem(ShoppingListItem item) => _openItemById(item.id);

  Future<void> _openItemById(String id, {bool refine = false}) => showItemSheet(context, id, refine: refine);

  void _confirmClear() {
    // Angemeldet gehört die Liste dem gewählten Haushalt: Leeren trifft alle darin
    final shared = ref.read(shoppingListProvider).shared ? ref.read(householdProvider).current?.name : null;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paper,
        title: Text('Liste leeren?', style: AppText.round.copyWith(fontSize: 21)),
        content: Text(shared == null
            ? 'Alle Artikel werden von der Liste entfernt.'
            : 'Alle Artikel werden von der Liste entfernt, auch bei allen, mit denen du „$shared“ teilst.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.basket(22)),
            ),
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

  /// Auch unter anderem Namen oder mit Größe: „Klopapier“ ist Toilettenpapier,
  /// „Butter 250 g“ ist Butter.
  bool _isOnList(Grundartikel a, List<ShoppingListItem> items) => items
      .any((it) => !it.isChecked && Grundartikel.exact(withoutSize(it.rawText.split(facetSeparator).first))?.name == a.name);

  /// „Wie gewohnt“ angetippt: gleich auf die Liste.
  void _addUsual(Grundartikel a) => _added(ref.read(shoppingListProvider.notifier).addItem('', name: a.name));

  /// Bild fällt in den Korb, der kleine Korb im Kopf wippt.
  void _added(String? id) {
    if (id == null || !mounted) return;
    setState(() {
      _freshId = id;
      _drops++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingListProvider);
    final trip = ref.watch(tripProvider);
    final items = state.items;
    // Laden sieht sonst kurz aus wie „leer“
    final loading = state.isLoading && items.isEmpty;
    final empty = items.isEmpty && !loading;
    final compact = !empty || _inputController.text.trim().isNotEmpty;
    // Reihenfolge bleibt stehen, solange man antippt, und wird mit jeder leeren Liste neu bestimmt
    if (loading) {
      _usual = null;
    } else if (_usual == null || (empty && !_wasEmpty)) {
      _usual = CatalogService.usualItems();
    }
    _wasEmpty = empty;
    final usual = _usual ?? const <Grundartikel>[];

    final check = items.where(itemNeedsCheck).toList();
    final openCount = items.where((i) => !i.isChecked).length;
    final withoutPrice = items.where((i) => i.matchedProduct == null && !i.isChecked).length;
    final summary = '$openCount Artikel'
        '${withoutPrice > 0 ? ' · $withoutPrice ohne Preis' : ''}'
        '${check.isNotEmpty ? ' · ${check.length} prüfen' : ''}';

    return LayoutBuilder(builder: (context, box) {
      // Leer: schmale Mitte. Gefüllt: am PC mehr Spalten, aber nicht endlos breit
      final maxWidth = empty ? 560.0 : 960.0;
      final side = math.max(AppSpace.l, (box.maxWidth - maxWidth) / 2);
      final width = box.maxWidth - 2 * side;
      final iconButton = IconButton.styleFrom(
        foregroundColor: AppColors.ivory,
        disabledForegroundColor: AppColors.ivory.withValues(alpha: 0.4),
        fixedSize: Size(box.maxWidth < 360 ? 40 : 44, 44),
        minimumSize: Size(box.maxWidth < 360 ? 40 : 44, 44),
        padding: EdgeInsets.zero,
      );
      // Tastatur offen und kaum Platz: Die Fußleiste macht der Eingabe Platz
      final typing = View.of(context).viewInsets.bottom > 0;
      final showFooter = !(typing && box.maxHeight < 340);

      Widget inset(Widget child) =>
          SliverPadding(padding: EdgeInsets.symmetric(horizontal: side), sliver: SliverToBoxAdapter(child: child));

      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: AppColors.paper,
          body: GestureDetector(
            onTap: () => _focusNode.unfocus(),
            child: Column(children: [
              ListHeader(
                compact: compact,
                drops: _drops,
                side: side,
                actions: [
                  IconButton(
                    tooltip: 'Liste einfügen (Zettel, Notiz, Nachricht)',
                    style: iconButton,
                    icon: const Icon(Icons.assignment_outlined),
                    onPressed: _pasteList,
                  ),
                  IconButton(
                    tooltip: _tiles ? 'Als Liste anzeigen' : 'Als Kacheln anzeigen',
                    style: iconButton,
                    icon: Icon(_tiles ? Icons.view_agenda_outlined : Icons.grid_view_outlined),
                    onPressed: _toggleView,
                  ),
                  IconButton(
                    tooltip: 'Liste leeren',
                    style: iconButton,
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: items.isEmpty ? null : _confirmClear,
                  ),
                ],
              ),
              Expanded(
                child: CustomScrollView(
                  controller: _scroll,
                  slivers: [
                    SliverToBoxAdapter(child: ListHero(visible: !compact)),
                    PinnedHeaderSliver(
                      child: ListInput(
                        controller: _inputController,
                        focusNode: _focusNode,
                        side: side,
                        onChanged: _onSearchChanged,
                        onSubmit: _submitItem,
                      ),
                    ),
                    if (_suggestions.isNotEmpty || _basics.isNotEmpty) inset(_buildSuggestions()),
                    if (!compact)
                      inset(const Padding(
                        padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: 'Deine Liste ist leer.', style: TextStyle(fontFamily: AppText.strong, fontWeight: FontWeight.w500)),
                            TextSpan(text: ' Schreib auf, was du brauchst. Die App sucht danach die günstigste Route.'),
                          ]),
                          style: TextStyle(fontSize: 15, height: 1.35, color: AppColors.slate),
                        ),
                      )),
                    if (trip != null) inset(TripStrip(trip: trip)),
                    inset(const SyncStrip()),
                    if (loading)
                      inset(const ListLoading())
                    else ...[
                      inset(const OfferStrip()),
                      if (items.isNotEmpty)
                        SliverPadding(
                          padding: EdgeInsets.symmetric(horizontal: side),
                          sliver: _buildBaskets(_groupItems(items, check), width),
                        ),
                      inset(UsualItems(
                        items: usual,
                        isOnList: (a) => _isOnList(a, items),
                        onAdd: _addUsual,
                        compact: items.isNotEmpty,
                        width: width,
                      )),
                    ],
                    const SliverToBoxAdapter(child: SizedBox(height: AppSpace.l)),
                  ],
                ),
              ),
            ]),
          ),
          bottomNavigationBar: showFooter
              ? _buildFooter(
                  empty: empty,
                  planLabel: trip != null ? 'Neu planen' : 'Einkauf planen',
                  summary: items.isEmpty ? null : summary,
                  canPlan: openCount > 0,
                )
              : null,
        ),
      );
    });
  }

  /// Körbe in fester Reihenfolge der Warengruppen, unsichere Artikel zuerst.
  List<BasketGroup> _groupItems(List<ShoppingListItem> items, List<ShoppingListItem> check) {
    final byCategory = <String, List<ShoppingListItem>>{};
    for (final it in items) {
      if (itemNeedsCheck(it)) continue;
      byCategory.putIfAbsent(ItemIcons.categoryFor(it.rawText, product: it.matchedProduct).id, () => []).add(it);
    }
    return [
      if (check.isNotEmpty)
        BasketGroup(title: 'Bitte prüfen (${check.length})', color: AppColors.checkBasket, items: check, check: true),
      for (final id in ItemIcons.defaultOrder)
        if (byCategory[id] case final list?)
          BasketGroup(title: ItemIcons.byId(id).name, color: basketColor(id), items: list),
    ];
  }

  Widget _buildBaskets(List<BasketGroup> groups, double width) {
    final actions = BasketActions(
      iconOf: itemIcon,
      onOpen: _openItem,
      onRemove: (it) => ref.read(shoppingListProvider.notifier).removeItem(it.id),
      isFresh: (it) => it.id == _freshId,
      // Ohne setState: Beim Zurückscrollen soll das Bild nicht noch einmal fallen
      onLanded: () => _freshId = null,
    );
    const gap = SizedBox(height: AppSpace.s);
    if (_tiles) {
      final cols = basketColumns(width, MediaQuery.textScalerOf(context).scale(1));
      final rows = packBaskets(groups, cols);
      return SliverList.separated(
        itemCount: rows.length,
        separatorBuilder: (_, __) => gap,
        itemBuilder: (_, i) => BasketTileRow(groups: rows[i], cols: cols, width: width, actions: actions),
      );
    }
    Widget lines(BasketGroup g) => BasketLines(key: ValueKey('lines_${g.title}'), group: g, actions: actions);
    if (width < 700) {
      return SliverList.separated(
        itemCount: groups.length,
        separatorBuilder: (_, __) => gap,
        itemBuilder: (_, i) => lines(groups[i]),
      );
    }
    // Am PC zwei Spalten: erst links, dann rechts weiterlesen
    final total = groups.fold(0, (sum, g) => sum + g.items.length + 1);
    final left = <BasketGroup>[], right = <BasketGroup>[];
    var seen = 0;
    for (final g in groups) {
      (seen * 2 < total ? left : right).add(g);
      seen += g.items.length + 1;
    }
    Widget column(List<BasketGroup> part) => Expanded(
          child: Column(children: [
            for (final (i, g) in part.indexed) ...[if (i > 0) gap, lines(g)],
          ]),
        );
    return SliverToBoxAdapter(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        column(left),
        const SizedBox(width: AppSpace.s),
        column(right),
      ]),
    );
  }

  Widget _buildSuggestions() => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.m),
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.large,
            side: const BorderSide(color: AppColors.marineLine),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (final (i, row) in _suggestionRows().indexed) ...[
              if (i > 0) const Divider(indent: AppSpace.m + 44 + AppSpace.m),
              row,
            ],
          ]),
        ),
      );

  /// Leer: „Zettel einfügen“ ist die Hauptaktion, Planen daneben grau. Sonst Planen mit Zählzeile.
  Widget _buildFooter({
    required bool empty,
    required String planLabel,
    required String? summary,
    required bool canPlan,
  }) {
    final style = FilledButton.styleFrom(
      foregroundColor: AppColors.ivory,
      disabledBackgroundColor: AppColors.off,
      disabledForegroundColor: AppColors.offInk,
      minimumSize: const Size(48, 54),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: 6),
      visualDensity: VisualDensity.standard,
      textStyle: AppText.button,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.basket(25, top: 10)),
    );
    final onPlan = canPlan
        ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OptimizerResultScreen()))
        : null;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.paper,
        border: Border(top: BorderSide(color: AppColors.marineTint)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560 + 2 * AppSpace.l),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.l, vertical: AppSpace.s),
              child: empty
                  ? IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: style,
                            icon: const Icon(Icons.assignment_outlined, size: 20),
                            label: const Text('Zettel oder Liste einfügen', textAlign: TextAlign.center),
                            onPressed: _pasteList,
                          ),
                        ),
                        const SizedBox(width: AppSpace.s),
                        SizedBox(
                          width: MediaQuery.textScalerOf(context).scale(15) * 6,
                          child: FilledButton(
                            style: style.copyWith(
                              padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
                              textStyle: WidgetStatePropertyAll(AppText.button.copyWith(fontSize: 15)),
                            ),
                            onPressed: onPlan,
                            child: Text(planLabel, textAlign: TextAlign.center),
                          ),
                        ),
                      ]),
                    )
                  : SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: style,
                        onPressed: onPlan,
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Flexible(
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(planLabel, textAlign: TextAlign.center),
                              if (summary != null)
                                Text(
                                  summary,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w400),
                                ),
                            ]),
                          ),
                          const SizedBox(width: AppSpace.m),
                          const Icon(Icons.arrow_forward_rounded, size: 20),
                        ]),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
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

const _suggestionName = TextStyle(fontSize: 16, height: 1.25, fontFamily: AppText.strong, fontWeight: FontWeight.w500, color: AppColors.primary);
const _suggestionDetail = TextStyle(fontSize: 13, height: 1.3, color: AppColors.slate);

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
            ItemIconBox(
              ItemIcons.iconFor(g.name, product: g.products.first),
              color: basketColor(ItemIcons.categoryFor(g.name, product: g.products.first).id),
            ),
            const SizedBox(width: AppSpace.m),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _suggestionName),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _suggestionDetail.copyWith(fontFeatures: AppText.tab),
                  ),
                ],
                if (g.hasVariants)
                  TextButton.icon(
                    key: Key('refine_${g.name}'),
                    onPressed: onRefine,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                      minimumSize: const Size(44, 44),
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
              decoration: const BoxDecoration(color: AppColors.sand, shape: BoxShape.circle),
              child: const Icon(Icons.add_rounded, size: 20, color: AppColors.bordeaux),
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
              ItemIconBox(item.icon, color: basketColor(item.category)),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _suggestionName),
                  const SizedBox(height: 1),
                  Text(ItemIcons.byId(item.category).name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _suggestionDetail),
                ]),
              ),
              const SizedBox(width: AppSpace.s),
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.sand, shape: BoxShape.circle),
                child: const Icon(Icons.add_rounded, size: 20, color: AppColors.bordeaux),
              ),
            ]),
          ),
        ),
      );
}
