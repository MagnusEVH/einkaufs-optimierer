// app/lib/features/stores_map/stores_screen.dart

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/models/store.dart';
import '../../core/services/location_service.dart';
import '../../core/services/optimizer_service.dart';
import '../../core/config/app_config.dart';
import '../optimizer/optimizer_screen.dart';
import '../../core/services/store_directory.dart';
import 'map_tile_style.dart';
import 'my_stores_screen.dart';
import 'store_clustering.dart';
import 'store_filters.dart';
import 'where_to_buy_screen.dart';
import 'widgets/district_filter_bar.dart';
import 'widgets/selected_store_sheet.dart';
import 'widgets/store_list_view.dart';
import 'widgets/store_markers.dart';
import '../../core/theme/app_theme.dart';

class StoresScreen extends StatefulWidget {
  const StoresScreen({super.key});

  @override
  State<StoresScreen> createState() => _StoresScreenState();
}

class _StoresScreenState extends State<StoresScreen> {
  UserLocation? _location;
  bool _isLoading = true;
  bool _isMapView = true;
  String _activeDistrict = 'Alle';
  String _activeChainFilter = 'Alle';

  // Selected Store for on-demand bottom sheet
  Store? _selectedStore;

  // Selected Tile Style: Voyager by default (Google Maps clean aesthetic)
  TileStyle _tileStyle = TileStyle.voyager;

  // Map Controller for smooth programmatic zooming and centering
  final MapController _mapController = MapController();

  /// Sichtbarer Ausschnitt: nur dort Marker zeichnen (über 2.000 Läden).
  LatLngBounds? _visible;
  double _zoom = 13.0;
  Timer? _cameraDebounce;

  /// Gruppen je ganze Zoomstufe und Filter (Schieben ändert nichts, nur Zoomen).
  String? _clusterKey;
  List<StoreCluster> _clusters = const [];

  @override
  void dispose() {
    _cameraDebounce?.cancel();
    super.dispose();
  }

  void _onCamera(MapCamera camera) {
    _cameraDebounce?.cancel();
    _cameraDebounce = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      setState(() {
        _visible = camera.visibleBounds;
        _zoom = camera.zoom;
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _loadLocation();
  }

  Future<void> _loadLocation() async {
    final loc = await LocationService.getCurrentLocation();
    if (mounted) {
      setState(() {
        _location = loc;
        _isLoading = false;
        _selectedStore = null; // Clean start without initial overlay
      });
    }
  }

  List<Store> get _filteredStores => filterStores(
        StoreDirectory.all,
        district: _activeDistrict,
        chainFilter: _activeChainFilter,
      );

  /// Liste: nächste Läden zuerst.
  List<Store> _byDistance(List<Store> stores, UserLocation loc) {
    final d = {
      for (final s in stores) s.id: OptimizerService.haversineMeters(loc.latitude, loc.longitude, s.latitude, s.longitude),
    };
    return [...stores]..sort((a, b) => d[a.id]!.compareTo(d[b.id]!));
  }

  void _onChainFilterSelected(String filter) {
    setState(() {
      _activeChainFilter = filter;
      _selectedStore = null;
    });
  }

  void _planFromStore(Store store) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OptimizerResultScreen(startStore: store),
      ),
    );
  }

  void _zoomIn() {
    final currentZoom = _mapController.camera.zoom;
    _mapController.move(_mapController.camera.center, currentZoom + 1.0);
  }

  void _zoomOut() {
    final currentZoom = _mapController.camera.zoom;
    _mapController.move(_mapController.camera.center, currentZoom - 1.0);
  }

  void _recenterOnUser() {
    final userLoc = _location ?? LocationService.bingenLocation;
    _mapController.move(LatLng(userLoc.latitude, userLoc.longitude), 14.0);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Zentriert auf deinen Standort 📍'),
        duration: Duration(milliseconds: 1200),
      ),
    );
  }

  void _onDistrictSelected(String district) {
    setState(() {
      _activeDistrict = district;
      _selectedStore = null;
    });

    final points = [
      for (final s in StoreDirectory.all)
        if (inArea(s, district)) LatLng(s.latitude, s.longitude),
    ];
    if (points.length < 2 || !_isMapView || _visible == null) return; // Karte noch nicht bereit
    _mapController.fitCamera(CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(points),
      padding: const EdgeInsets.all(32),
    ));
  }

  /// „Wo gibt es …?“ öffnen; gewählten Laden auf der Karte zeigen.
  Future<void> _openWhereToBuy() async {
    final from = _location ?? LocationService.bingenLocation;
    final store = await Navigator.push<Store>(
      context,
      MaterialPageRoute(builder: (_) => WhereToBuyScreen(from: from)),
    );
    if (store == null || !mounted) return;
    setState(() {
      _isMapView = true;
      _selectedStore = store;
      // Laden muss im Filter sichtbar sein
      if (!inArea(store, _activeDistrict)) _activeDistrict = 'Alle';
      _activeChainFilter = 'Alle';
    });
    // Karte wird beim Umschalten erst gebaut → nach dem Frame bewegen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _mapController.move(LatLng(store.latitude, store.longitude), clusterUntilZoom.toDouble());
    });
  }

  /// Gruppe antippen: so weit hineinzoomen, dass sie auseinanderfällt (wie Google Maps).
  void _onClusterTap(StoreCluster cluster) {
    final b = cluster.bounds;
    final camera = _mapController.camera;
    final samePlace = b.north - b.south < 1e-5 && b.east - b.west < 1e-5;
    if (samePlace || camera.zoom >= clusterUntilZoom - 1) {
      _mapController.move(cluster.center, clusterUntilZoom.toDouble());
      return;
    }
    final fit = CameraFit.bounds(bounds: b, padding: const EdgeInsets.all(72), maxZoom: clusterUntilZoom.toDouble());
    final target = fit.fit(camera);
    // Mindestens eine Stufe hinein, sonst bliebe die Gruppe bei weit verteilten Läden gleich.
    _mapController.move(target.center, math.max(target.zoom, camera.zoom.floorToDouble() + 1));
  }

  static LatLngBounds _padded(LatLngBounds b, double f) {
    final dLat = (b.north - b.south) * f, dLon = (b.east - b.west) * f;
    return LatLngBounds(
      LatLng((b.south - dLat).clamp(-85.0, 85.0), (b.west - dLon).clamp(-180.0, 180.0)),
      LatLng((b.north + dLat).clamp(-85.0, 85.0), (b.east + dLon).clamp(-180.0, 180.0)),
    );
  }

  List<StoreCluster> _clustersFor(List<Store> stores) {
    final z = _zoom.floor();
    final key = '$_activeDistrict|$_activeChainFilter|$z|${stores.length}|${StoreDirectory.all.length}';
    if (key != _clusterKey) {
      _clusterKey = key;
      _clusters = clusterStores(stores, z);
    }
    return _clusters;
  }

  @override
  Widget build(BuildContext context) {
    final userLoc = _location ?? LocationService.bingenLocation;
    final filtered = _filteredStores;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Karte',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 20,
                      color: AppColors.ink),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    tileStyleLabel(_tileStyle),
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryDark),
                  ),
                ),
              ],
            ),
            Text(
              '${filtered.length} Läden · Daten: OpenStreetMap',
              style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.inkSubtle,
                  fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Wo gibt es …?',
            icon: const Icon(Icons.travel_explore_rounded, color: AppColors.inkMuted),
            onPressed: _openWhereToBuy,
          ),
          IconButton(
            tooltip: 'Meine Märkte',
            icon: const Icon(Icons.tune_rounded, color: AppColors.inkMuted),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyStoresScreen())),
          ),
          // Kartenstil-Wähler (Voyager, OpenStreetMap, Satellit)
          PopupMenuButton<TileStyle>(
            icon: const Icon(Icons.layers_outlined, color: AppColors.inkMuted),
            tooltip: 'Kartenansicht wechseln',
            onSelected: (style) => setState(() => _tileStyle = style),
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: TileStyle.voyager,
                child: Row(
                  children: [
                    Icon(Icons.map_outlined, size: 18, color: AppColors.inkMuted),
                    SizedBox(width: 10),
                    Text('CartoDB Voyager (Empfohlen)'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: TileStyle.openStreetMap,
                child: Row(
                  children: [
                    Icon(Icons.streetview_rounded,
                        size: 18, color: AppColors.inkMuted),
                    SizedBox(width: 10),
                    Text('OpenStreetMap Classic'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: TileStyle.satellite,
                child: Row(
                  children: [
                    Icon(Icons.satellite_alt_rounded,
                        size: 18, color: AppColors.inkMuted),
                    SizedBox(width: 10),
                    Text('Satellit / Luftbild'),
                  ],
                ),
              ),
            ],
          ),

          // Toggle View (Map vs List)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(
                  value: true,
                  icon: Icon(Icons.map_rounded, size: 18),
                  tooltip: 'Kartenansicht',
                ),
                ButtonSegment<bool>(
                  value: false,
                  icon: Icon(Icons.format_list_bulleted, size: 18),
                  tooltip: 'Listenansicht',
                ),
              ],
              selected: {_isMapView},
              onSelectionChanged: (set) {
                setState(() => _isMapView = set.first);
              },
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: AppColors.primary,
                selectedForegroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary))
          : Stack(
              children: [
                Column(
                  children: [
                    // Top District & Chain Filter Chips Bar
                    DistrictFilterBar(
                      activeDistrict: _activeDistrict,
                      activeChainFilter: _activeChainFilter,
                      allStores: StoreDirectory.all,
                      onDistrictSelected: _onDistrictSelected,
                      onChainFilterSelected: _onChainFilterSelected,
                    ),

                    // Main Content: Echte hochauflösende Kachel-Karte
                    Expanded(
                      child: _isMapView
                          ? _buildRealTileMapView(userLoc, filtered)
                          : StoreListView(
                              stores: _byDistance(filtered, userLoc),
                              selectedStoreId: _selectedStore?.id,
                              onPlanFromStore: _planFromStore,
                            ),
                    ),
                  ],
                ),

                // Floating Store Action Card when a store is tapped by user
                if (_selectedStore != null && _isMapView)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: SelectedStoreSheet(
                      store: _selectedStore!,
                      userLocation: _location,
                      onClose: () => setState(() => _selectedStore = null),
                      onPlanFromStore: _planFromStore,
                    ),
                  ),
              ],
            ),
    );
  }

  /// Real Tile Map View powered by flutter_map and CartoDB/OpenStreetMap
  Widget _buildRealTileMapView(UserLocation userLoc, List<Store> stores) {
    final userPos = LatLng(userLoc.latitude, userLoc.longitude);
    final bounds = _visible;
    // Nur Gruppen und Läden im Ausschnitt (plus Rand, damit beim Schieben nichts aufblitzt).
    final view = bounds == null ? null : _padded(bounds, 0.25);
    final clusters = [
      for (final c in _clustersFor(stores))
        if (view == null || view.contains(c.center)) c,
    ];
    final singles = [for (final c in clusters) if (c.isSingle) c.stores.first];
    final groups = [for (final c in clusters) if (!c.isSingle) c];
    // Ausgewählter Laden bleibt sichtbar, auch wenn er gerade in einer Gruppe steckt.
    if (_selectedStore != null && !singles.any((s) => s.id == _selectedStore!.id)) {
      singles.add(_selectedStore!);
    }

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: userPos,
            initialZoom: 13.0,
            minZoom: 5.0, // Rheinland-Pfalz und Vorpommern gleichzeitig
            maxZoom: 18.5,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all,
            ),
            onMapReady: () => _onCamera(_mapController.camera),
            onPositionChanged: (camera, _) => _onCamera(camera),
          ),
          children: [
            // Echte Kartenkacheln (CartoDB Voyager / OpenStreetMap / Satellite)
            TileLayer(
              urlTemplate: tileUrlFor(_tileStyle),
              fallbackUrl: _tileStyle == TileStyle.voyager
                  ? AppConfig.openStreetMapUrl
                  : null,
              userAgentPackageName: 'de.einkaufsoptimierer.app',
              maxZoom: 19,
            ),

            // Lizenzpflichtige Namensnennung (OSM, CARTO, Esri)
            SimpleAttributionWidget(
              source: Text(tileAttributionFor(_tileStyle)),
              alignment: Alignment.bottomLeft,
            ),

            // Standort, Gruppen (Kreis mit Anzahl) und einzelne Läden
            MarkerLayer(
              markers: [
                Marker(
                  point: userPos,
                  width: 50,
                  height: 50,
                  alignment: Alignment.center,
                  child: const UserLocationMarker(),
                ),
                for (final c in groups) buildClusterMarker(cluster: c, onTap: _onClusterTap),
                ...buildStoreMarkers(
                  stores: singles,
                  selectedStoreId: _selectedStore?.id,
                  onStoreTap: (store) => setState(() => _selectedStore = store),
                ),
              ],
            ),
          ],
        ),

        // Floating Zoom and Navigation Controls (Right Edge)
        Positioned(
          right: 14,
          bottom: _selectedStore != null ? 220 : 16,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FloatingActionButton.small(
                heroTag: 'map_zoom_in_tile',
                backgroundColor: Colors.white,
                foregroundColor: AppColors.ink,
                elevation: 3,
                tooltip: 'Heranzoomen',
                onPressed: _zoomIn,
                child: const Icon(Icons.add_rounded, size: 20),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'map_zoom_out_tile',
                backgroundColor: Colors.white,
                foregroundColor: AppColors.ink,
                elevation: 3,
                tooltip: 'Herauszoomen',
                onPressed: _zoomOut,
                child: const Icon(Icons.remove_rounded, size: 20),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'map_recenter_tile',
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 4,
                tooltip: 'Mein Standort zentrieren',
                onPressed: _recenterOnUser,
                child: const Icon(Icons.my_location_rounded, size: 18),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
