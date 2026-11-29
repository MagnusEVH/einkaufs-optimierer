// app/lib/features/stores_map/widgets/district_filter_bar.dart
//
// Kopf der Karte (Aufbau wie bei Google Maps): Suchfeld „Wo gibt es …?“ und
// eine wischbare Chip-Zeile mit Gebiet und Kategorien.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/models/store.dart';
import '../../../core/services/store_directory.dart';
import '../../../core/theme/app_theme.dart';
import '../store_filters.dart';

class DistrictFilterBar extends StatelessWidget {
  const DistrictFilterBar({
    super.key,
    required this.activeDistrict,
    required this.activeChainFilter,
    required this.allStores,
    required this.onDistrictSelected,
    required this.onChainFilterSelected,
    required this.onSearch,
  });

  final String activeDistrict;
  final String activeChainFilter;

  /// Alle Filialen (ungefiltert) – daraus werden die Gebiete berechnet.
  final List<Store> allStores;
  final ValueChanged<String> onDistrictSelected;
  final ValueChanged<String> onChainFilterSelected;

  /// „Wo gibt es …?“ öffnen.
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 4, 0, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _SearchPill(onTap: onSearch),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 12),
              children: [
                _areaChip(context),
                const SizedBox(width: 6),
                for (final c in storeCategories)
                  if (c != 'Alle') _categoryChip(c),
              ],
            ),
          ),
        ],
      ),
    );
  }

  int _countIn(String area) => allStores.where((s) => inArea(s, area)).length;

  static String areaLabel(String area) {
    if (area == 'Alle') return 'Alle Gebiete';
    if (area.startsWith(regionPrefix)) return 'Ganz ${area.substring(regionPrefix.length)}';
    return area;
  }

  Widget _areaChip(BuildContext context) {
    final isAll = activeDistrict == 'Alle';
    final label = areaLabel(activeDistrict);
    return _Pill(
      selected: !isAll,
      onTap: () => _pickDistrict(context),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.place_outlined, size: 16, color: isAll ? AppColors.inkMuted : Colors.white),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 170),
          child: Text(label, overflow: TextOverflow.ellipsis, style: _Pill.textStyle(!isAll)),
        ),
        Icon(Icons.arrow_drop_down_rounded, size: 18, color: isAll ? AppColors.inkMuted : Colors.white),
      ]),
    );
  }

  Future<void> _pickDistrict(BuildContext context) async {
    final byRegion = StoreDirectory.districtsGrouped(allStores);
    Widget tile(BuildContext ctx, String area, {bool indent = false}) => ListTile(
          dense: true,
          contentPadding: EdgeInsets.only(left: indent ? 28 : 16, right: 16),
          selected: area == activeDistrict,
          title: Text(areaLabel(area)),
          // Anzahl Läden nur im Entwickler-Build
          trailing: kDebugMode ? Text('${_countIn(area)}', style: const TextStyle(color: AppColors.inkSubtle)) : null,
          onTap: () => Navigator.pop(ctx, area),
        );
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
          child: ListView(
            shrinkWrap: true,
            children: [
              tile(ctx, 'Alle'),
              for (final entry in byRegion.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                  child: Text(
                    entry.key.toUpperCase(),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: AppColors.inkSubtle),
                  ),
                ),
                // "Ganz <Bundesland>" nur, wenn es mehr als einen Kreis gibt.
                if (entry.value.length > 1) tile(ctx, regionArea(entry.key), indent: true),
                for (final d in entry.value) tile(ctx, d, indent: true),
              ],
            ],
          ),
        ),
      ),
    );
    if (picked != null) onDistrictSelected(picked);
  }

  Widget _categoryChip(String filterName) {
    final isSelected = activeChainFilter == filterName;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: _Pill(
        selected: isSelected,
        // Nochmal antippen hebt den Filter auf
        onTap: () => onChainFilterSelected(isSelected ? 'Alle' : filterName),
        child: Text(filterName, style: _Pill.textStyle(isSelected)),
      ),
    );
  }
}

/// Großes Suchfeld oben (öffnet „Wo gibt es …?“).
class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Wo gibt es …? Produkt suchen',
      child: Material(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: const SizedBox(
            height: 44,
            child: Row(children: [
              SizedBox(width: 14),
              Icon(Icons.search_rounded, size: 22, color: AppColors.inkMuted),
              SizedBox(width: 10),
              Expanded(
                child: Text('Wo gibt es …?', style: TextStyle(fontSize: 15, color: AppColors.inkSubtle)),
              ),
              Icon(Icons.travel_explore_rounded, size: 20, color: AppColors.primary),
              SizedBox(width: 14),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Runder Chip wie in Karten-Apps: weiß mit Rand, ausgewählt grün.
class _Pill extends StatelessWidget {
  const _Pill({required this.selected, required this.onTap, required this.child});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  static TextStyle textStyle(bool selected) => TextStyle(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected ? Colors.white : AppColors.ink,
      );

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.primary : AppColors.lineStrong)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(widthFactor: 1, child: child),
        ),
      ),
    );
  }
}
