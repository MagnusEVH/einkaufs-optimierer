// app/lib/features/stores_map/widgets/selected_store_sheet.dart

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/models/store.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/my_stores_service.dart';
import '../../../core/services/optimizer_service.dart';
import '../chain_style.dart';
import 'store_reports_section.dart';
import '../../../core/theme/app_theme.dart';

/// Karte am unteren Rand mit Öffnungszeiten, Wegzeiten und „Von hier ausplanen".
class SelectedStoreSheet extends StatelessWidget {
  const SelectedStoreSheet({
    super.key,
    required this.store,
    this.userLocation,
    required this.onClose,
    required this.onPlanFromStore,
  });

  final Store store;

  /// Standort für Weg-Zeiten (Luftlinie). Ohne Standort keine Zeiten.
  final UserLocation? userLocation;
  final VoidCallback onClose;
  final ValueChanged<Store> onPlanFromStore;

  @override
  Widget build(BuildContext context) {
    final chainColor = chainColorFor(store.chain);
    final loc = userLocation;
    final distanceMeters = loc == null
        ? null
        : OptimizerService.haversineMeters(loc.latitude, loc.longitude, store.latitude, store.longitude);
    // Luftlinie × 1,3 ≈ Weg; 75 m/min zu Fuß, 500 m/min mit dem Auto
    final walkMinutes = distanceMeters == null ? null : (distanceMeters * 1.3 / 75).ceil();
    final driveMinutes = distanceMeters == null ? null : math.max(1, (distanceMeters * 1.3 / 500).ceil());

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 24,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Chain Icon, Name, Badge, and Close Button
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: chainColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: chainColor.withValues(alpha: 0.25)),
                ),
                child: Icon(
                  chainIconFor(store.chain),
                  color: chainColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          color: AppColors.ink),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      store.address,
                      style:
                          const TextStyle(fontSize: 12, color: AppColors.inkSubtle),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded,
                    size: 20, color: AppColors.inkSubtle),
                tooltip: 'Schließen',
                onPressed: onClose,
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Opening Hours Pill (prominent)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primaryFaint,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: AppColors.primarySoft.withValues(alpha: 0.6)),
            ),
            child: Row(
              children: [
                const Icon(Icons.access_time_filled_rounded,
                    size: 15, color: AppColors.primary),
                const SizedBox(width: 6),
                const Text(
                  'Öffnungszeiten',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '•  ${store.displayOpeningHours}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Details row: Walking / Driving times & Cluster
          Row(
            children: [
              if (walkMinutes != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.directions_walk_rounded,
                        size: 14, color: AppColors.inkMuted),
                    const SizedBox(width: 4),
                    Text(
                      '~$walkMinutes Min.',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.directions_car_rounded,
                        size: 14, color: AppColors.inkMuted),
                    const SizedBox(width: 4),
                    Text(
                      '~$driveMinutes Min.',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              ],
              const Spacer(),
              if (store.clusterNum != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Cluster ${store.clusterNum}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryDark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Meine Märkte: Filiale für die Planung an- oder abschalten
          ValueListenableBuilder<int>(
            valueListenable: MyStoresService.revision,
            builder: (context, _, __) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: MyStoresService.isActive(store.id),
              onChanged: (v) => MyStoresService.setActive(store.id, v),
              title: const Text('In meinen Märkten', style: TextStyle(fontWeight: FontWeight.w500)),
              subtitle: const Text('Aus = die Planung nutzt diesen Markt nicht'),
            ),
          ),
          const SizedBox(height: 6),

          // Ohne Preise kann der Optimierer hier nicht rechnen: ehrlich sagen.
          if (!store.chain.hasPrices)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Für ${store.chain.displayName} gibt es noch keine Preise. '
                'Der Markt erscheint auf der Karte, die Planung vergleicht ihn noch nicht.',
                style: const TextStyle(fontSize: 12, color: AppColors.inkSubtle),
              ),
            ),

          // Wo gibt es X: Meldungen „Gibt's hier“ und Melden
          StoreReportsSection(store: store),
          const SizedBox(height: 8),

          // Primary Action Button: "Von diesem Laden ausplanen"
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.alt_route_rounded, size: 20),
              label: const Text('Einkauf hier beginnen'),
              onPressed: store.chain.hasPrices ? () => onPlanFromStore(store) : null,
            ),
          ),
        ],
      ),
    );
  }
}
