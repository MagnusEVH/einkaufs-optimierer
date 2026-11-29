// app/lib/features/stores_map/widgets/district_filter_bar.dart

import 'package:flutter/material.dart';
import '../../../core/models/store.dart';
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
          // Zeile 1: Landkreis (35 Kreise und kreisfreie Städte → Auswahlliste)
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

  int _countIn(String district) =>
      district == 'Alle' ? allStores.length : allStores.where((s) => s.district == district).length;

  Widget _districtChip(BuildContext context) {
    final isAll = activeDistrict == 'Alle';
    return ActionChip(
      avatar: Icon(Icons.expand_more_rounded, size: 18, color: isAll ? AppColors.ink : Colors.white),
      label: Text(
        isAll ? 'Ganz RLP (${allStores.length})' : '$activeDistrict (${_countIn(activeDistrict)})',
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
    final districts = ({for (final s in allStores) if (s.district != null) s.district!}.toList()..sort());
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final d in ['Alle', ...districts])
                ListTile(
                  dense: true,
                  selected: d == activeDistrict,
                  title: Text(d == 'Alle' ? 'Ganz Rheinland-Pfalz' : d),
                  trailing: Text('${_countIn(d)}', style: const TextStyle(color: AppColors.inkSubtle)),
                  onTap: () => Navigator.pop(ctx, d),
                ),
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
