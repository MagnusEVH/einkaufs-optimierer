// app/lib/features/stores_map/widgets/map_filter_bar.dart
//
// Kopf der Karte (Aufbau wie bei Google Maps): Suchfeld „Wo gibt es …?“ und
// eine wischbare Chip-Zeile mit Kategorien. Kein Gebietsfilter: die Karte
// zeigt ganz Deutschland.

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../store_filters.dart';

class MapFilterBar extends StatelessWidget {
  const MapFilterBar({
    super.key,
    required this.activeChainFilter,
    required this.onChainFilterSelected,
    required this.onSearch,
  });

  final String activeChainFilter;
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
                for (final c in storeCategories)
                  if (c != 'Alle') _categoryChip(c),
              ],
            ),
          ),
        ],
      ),
    );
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

/// Runder Chip wie in Karten-Apps: weiß mit Rand, ausgewählt marineblau.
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
