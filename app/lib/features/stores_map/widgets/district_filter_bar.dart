// app/lib/features/stores_map/widgets/district_filter_bar.dart

import 'package:flutter/material.dart';
import '../../../core/models/store.dart';
import '../../../core/services/store_directory.dart';
import '../../../core/theme/app_theme.dart';
import '../store_filters.dart';

/// Leiste mit Landkreis-Auswahl (Zeile 1) und Kategorie-Filter (Zeile 2).
class DistrictFilterBar extends StatelessWidget {
  const DistrictFilterBar({
    super.key,
    required this.activeDistrict,
    required this.activeChainFilter,
    required this.allStores,
    required this.onDistrictSelected,
    required this.onChainFilterSelected,
  });

  final String activeDistrict;
  final String activeChainFilter;

  /// Alle Filialen (ungefiltert) – daraus werden die Zahlen berechnet.
  final List<Store> allStores;
  final ValueChanged<String> onDistrictSelected;
  final ValueChanged<String> onChainFilterSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Zeile 1: Gebiet (Kreise und kreisfreie Städte je Bundesland → Auswahlliste)
          Row(
            children: [
              const Text(
                'Landkreis:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.inkMuted),
              ),
              const SizedBox(width: 8),
              Flexible(child: _districtChip(context)),
            ],
          ),
          const SizedBox(height: 6),

          // Zeile 2: Kategorien
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [for (final c in storeCategories) _categoryChip(c)],
            ),
          ),
        ],
      ),
    );
  }

  int _countIn(String area) => allStores.where((s) => inArea(s, area)).length;

  static String _areaLabel(String area) {
    if (area == 'Alle') return 'Alle Gebiete';
    if (area.startsWith(regionPrefix)) return 'Ganz ${area.substring(regionPrefix.length)}';
    return area;
  }

  Widget _districtChip(BuildContext context) {
    final isAll = activeDistrict == 'Alle';
    return ActionChip(
      avatar: Icon(Icons.expand_more_rounded, size: 18, color: isAll ? AppColors.ink : Colors.white),
      label: Text(
        '${_areaLabel(activeDistrict)} (${_countIn(activeDistrict)})',
        overflow: TextOverflow.ellipsis,
      ),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: isAll ? AppColors.ink : Colors.white,
      ),
      backgroundColor: isAll ? AppColors.surfaceAlt : AppColors.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      side: BorderSide.none,
      onPressed: () => _pickDistrict(context),
    );
  }

  Future<void> _pickDistrict(BuildContext context) async {
    final byRegion = StoreDirectory.districtsGrouped(allStores);
    Widget tile(BuildContext ctx, String area, {bool indent = false}) => ListTile(
          dense: true,
          contentPadding: EdgeInsets.only(left: indent ? 28 : 16, right: 16),
          selected: area == activeDistrict,
          title: Text(_areaLabel(area)),
          trailing: Text('${_countIn(area)}', style: const TextStyle(color: AppColors.inkSubtle)),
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
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppColors.inkSubtle,
                    ),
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
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        selected: isSelected,
        label: Text(filterName),
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          color: isSelected ? Colors.white : AppColors.inkMuted,
        ),
        selectedColor: AppColors.primary,
        backgroundColor: Colors.white,
        checkmarkColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide(
          color: isSelected ? AppColors.primary : AppColors.lineStrong,
        ),
        onSelected: (_) => onChainFilterSelected(filterName),
      ),
    );
  }
}
