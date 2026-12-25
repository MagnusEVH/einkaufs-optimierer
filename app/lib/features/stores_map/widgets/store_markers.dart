// app/lib/features/stores_map/widgets/store_markers.dart
//
// Marker der Karte: je Kette eine Plakette in Markenfarbe mit lesbarem Namen
// (REWE, Lidl, ALDI SÜD, ALDI Nord …), ohne Antippen erkennbar. Unbekannte
// Ketten neutral grau mit eigenem Namen. Keine Gruppenkreise.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/models/store.dart';
import '../chain_style.dart';
import '../map_zoom.dart';
import '../../../core/theme/app_theme.dart';

/// Blauer Punkt für den Standort des Nutzers.
class UserLocationMarker extends StatelessWidget {
  const UserLocationMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF3B82F6).withValues(alpha: 0.25),
          ),
        ),
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF2563EB),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
          ),
        ),
      ],
    );
  }
}

/// Text auf der Plakette: Kettenname; bei Läden ohne Kette der eigene Name.
String storeMarkerText(Store store) => storeOwnNameLabel(store) ?? chainMarkerNameFor(store.chain);

/// Breite und Höhe eines Markers (Plakette + Spitze). Fest, weil flutter_map feste Maße braucht.
const double kStoreMarkerWidth = 104;
const double kStoreMarkerHeight = 40;

/// Ein Marker je Laden. [fading]: Läden, die gerade ausgeblendet werden
/// (bleiben kurz stehen, damit das Ausblenden sichtbar ist).
/// Reihenfolge von [stores] = Zeichenreihenfolge: der Letzte liegt oben.
List<Marker> buildStoreMarkers({
  required List<Store> stores,
  Set<String> fading = const {},
  required String? selectedStoreId,
  required ValueChanged<Store> onStoreTap,
}) {
  return [
    for (final store in stores)
      Marker(
        key: ValueKey('store-${store.id}'),
        point: LatLng(store.latitude, store.longitude),
        width: kStoreMarkerWidth,
        height: kStoreMarkerHeight,
        alignment: Alignment.topCenter, // Spitze zeigt auf den Laden
        child: StoreMarker(
          store: store,
          selected: selectedStoreId == store.id,
          visible: !fading.contains(store.id),
          onTap: () => onStoreTap(store),
        ),
      ),
  ];
}

/// Plakette mit Spitze. Blendet beim Erscheinen ein und bei [visible] = false aus.
class StoreMarker extends StatefulWidget {
  const StoreMarker({super.key, required this.store, required this.selected, required this.visible, required this.onTap});

  final Store store;
  final bool selected;
  final bool visible;
  final VoidCallback onTap;

  @override
  State<StoreMarker> createState() => _StoreMarkerState();
}

class _StoreMarkerState extends State<StoreMarker> {
  double _opacity = 0;

  @override
  void initState() {
    super.initState();
    // Erst unsichtbar bauen, dann einblenden.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _opacity = widget.visible ? 1 : 0);
    });
  }

  @override
  void didUpdateWidget(StoreMarker old) {
    super.didUpdateWidget(old);
    if (old.visible != widget.visible) _opacity = widget.visible ? 1 : 0;
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final color = chainColorFor(store.chain);
    final textColor = chainTextColorFor(store.chain);
    final accent = chainAccentFor(store.chain);
    final selected = widget.selected;
    final text = storeMarkerText(store);

    final plate = Container(
      constraints: const BoxConstraints(minWidth: 34, maxWidth: kStoreMarkerWidth - 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: selected ? AppColors.ink : Colors.white, width: selected ? 2 : 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: selected ? 0.4 : 0.25), blurRadius: selected ? 8 : 3, offset: const Offset(0, 1)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      // IntrinsicWidth: Plakette so breit wie der Name, die Farbleiste passt sich an.
      child: IntrinsicWidth(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 3, 6, 3),
          child: Text(
            text,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: 0.1),
          ),
        ),
        if (accent != null) Container(height: 2.5, color: accent),
      ])),
    );

    return IgnorePointer(
      ignoring: !widget.visible,
      child: AnimatedOpacity(
        opacity: _opacity,
        duration: kMarkerFade,
        curve: Curves.easeOut,
        child: AnimatedScale(
          scale: _opacity == 0 ? 0.8 : (selected ? 1.15 : 1),
          alignment: Alignment.bottomCenter,
          duration: kMarkerFade,
          curve: Curves.easeOut,
          child: Semantics(
            button: true,
            label: '${store.chain.displayName}, ${store.name}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // onTapDown löst sofort beim ersten Touch aus (kein Wisch-Konflikt)
              onTapDown: (_) => widget.onTap(),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  plate,
                  CustomPaint(size: const Size(10, 6), painter: _PointerPainter(selected ? AppColors.ink : color)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kleine Spitze unter der Plakette.
class _PointerPainter extends CustomPainter {
  _PointerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PointerPainter old) => old.color != color;
}
