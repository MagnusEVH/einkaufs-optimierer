// app/lib/features/stores_map/stores_screen.dart
//
// Karte mit allen Läden in Deutschland. Geladen wird nur der sichtbare
// Ausschnitt plus Rand (StoreDirectory, Kacheln), verzögert nach Schieben und
// Zoomen. Unterhalb der Stadtebene keine Läden, nur ein Hinweis. Darüber
// erscheinen die Läden gestaffelt nach Vorliebe und Größe (map_zoom.dart).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/models/store.dart';
import '../../core/models/user_preferences.dart';
import '../../core/services/location_service.dart';
import '../../core/services/optimizer_service.dart';
import '../../core/services/preferences_storage.dart';
import '../../core/config/app_config.dart';
import '../optimizer/optimizer_screen.dart';
import '../../core/services/store_directory.dart';
import 'map_tile_style.dart';
import 'map_zoom.dart';
import 'my_stores_screen.dart';
import 'store_filters.dart';
import 'where_to_buy_screen.dart';
import 'widgets/map_filter_bar.dart';
import 'widgets/selected_store_sheet.dart';
import 'widgets/store_list_view.dart';
import 'widgets/store_markers.dart';
import '../../core/theme/app_theme.dart';

/// Mitte Deutschlands für die Übersicht, wenn kein Standort bekannt ist.
const _germanyCenter = LatLng(51.16, 10.45);
const double _germanyZoom = 6;

/// Höchstens so viele Läden in der Liste (nächste zuerst).
const _listLimit = 200;

class StoresScreen extends StatefulWidget {
  const StoresScreen({super.key});

  @override
  State<StoresScreen> createState() => _StoresScreenState();
}

class _StoresScreenState extends State<StoresScreen> {
  UserLocation? _location;
  bool _isLoading = true;
  bool _isMapView = true;
  String _activeChainFilter = 'Alle';

  // Angetippter Laden (Karte unten)
  Store? _selectedStore;

  TileStyle _tileStyle = TileStyle.voyager;
  final MapController _mapController = MapController();

  /// Sichtbarer Ausschnitt und Zoom (kurz verzögert übernommen).
  LatLngBounds? _visible;
  double _zoom = kStartZoom;
  Timer? _cameraDebounce;
  Timer? _loadDebounce;
  bool _areaLoading = false;

  /// Vom Nutzer gewählte Ketten (leer = keine Vorliebe, nur die Größe zählt).
  Set<String> _preferredChains = const {};

  /// Was auf der Karte steht: sichtbare Läden und solche, die gerade ausblenden.
  List<Store> _visibleStores = const [];
  final Map<String, Store> _fading = {};
  Timer? _fadeTimer;

  bool get _hasRealLocation => _location != null && !LocationService.isFallback(_location!);

  @override
  void initState() {
    super.initState();
    StoreDirectory.revision.addListener(_onDirectoryChanged);
    _loadLocation();
    _loadPreferences();
  }

  @override
  void dispose() {
    StoreDirectory.revision.removeListener(_onDirectoryChanged);
    _cameraDebounce?.cancel();
    _loadDebounce?.cancel();
    _fadeTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadLocation() async {
    final loc = await LocationService.getCurrentLocation();
    if (!mounted) return;
    setState(() {
      _location = loc;
      _isLoading = false;
      _selectedStore = null;
      if (LocationService.isFallback(loc)) _zoom = _germanyZoom;
    });
    // Für die Liste: Umkreis um den Standort vorladen.
    if (!LocationService.isFallback(loc)) unawaited(StoreDirectory.ensureAround(loc.latitude, loc.longitude, 15));
  }

  Future<void> _loadPreferences() async {
    final json = await PreferencesStorage.loadUserPreferences();
    if (json == null || !mounted) return;
    setState(() {
      _preferredChains = UserPreferences.fromJson(json).chosenChains;
      _recompute();
    });
  }

  void _onDirectoryChanged() {
    if (mounted) setState(_recompute);
  }

  void _onCamera(MapCamera camera) {
    _cameraDebounce?.cancel();
    _cameraDebounce = Timer(const Duration(milliseconds: 60), () {
      if (!mounted) return;
      setState(() {
        _visible = camera.visibleBounds;
        _zoom = camera.zoom;
        _recompute();
      });
    });
    _loadDebounce?.cancel();
    _loadDebounce = Timer(kAreaLoadDebounce, () => _loadArea(camera));
  }

  /// Ausschnitt mit Rand als Kachel-Box.
  static GeoBox _box(LatLngBounds b, double margin) {
    final dLat = (b.north - b.south) * margin, dLon = (b.east - b.west) * margin;
    return (
      south: (b.south - dLat).clamp(-85.0, 85.0),
      west: (b.west - dLon).clamp(-180.0, 180.0),
      north: (b.north + dLat).clamp(-85.0, 85.0),
      east: (b.east + dLon).clamp(-180.0, 180.0),
    );
  }

  /// Kacheln für den Ausschnitt laden (nur ab Stadtebene).
  Future<void> _loadArea(MapCamera camera, {bool retry = false}) async {
    if (camera.zoom < kMinStoreZoom) return;
    final box = _box(camera.visibleBounds, kViewportMargin);
    if (StoreDirectory.isLoaded(box) && !retry) return;
    if (mounted) setState(() => _areaLoading = true);
    await StoreDirectory.loadArea(box, retryFailed: retry);
    if (mounted) setState(() => _areaLoading = false);
  }

  /// Sichtbare Läden neu bestimmen; verschwundene blenden kurz aus.
  void _recompute() {
    final bounds = _visible;
    final List<Store> next;
    if (bounds == null || _zoom < kMinStoreZoom) {
      next = const [];
    } else {
      final inView = StoreDirectory.storesIn(_box(bounds, kViewportMargin));
      next = visibleStoresAt(filterStores(inView, chainFilter: _activeChainFilter), _zoom, preferredChains: _preferredChains);
    }
    final nextIds = {for (final s in next) s.id};
    for (final s in _visibleStores) {
      if (!nextIds.contains(s.id)) _fading[s.id] = s;
    }
    _fading.removeWhere((id, _) => nextIds.contains(id));
    _visibleStores = next;
    if (_fading.isNotEmpty) {
      _fadeTimer?.cancel();
      _fadeTimer = Timer(kMarkerFade + const Duration(milliseconds: 60), () {
        if (mounted) setState(_fading.clear);
      });
    }
  }

  void _onChainFilterSelected(String filter) {
    setState(() {
      _activeChainFilter = filter;
      _selectedStore = null;
      _recompute();
    });
  }

  void _planFromStore(Store store) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OptimizerResultScreen(startStore: store)),
    );
  }

  void _zoomBy(double delta) {
    final camera = _mapController.camera;
    _mapController.move(camera.center, (camera.zoom + delta).clamp(kMapMinZoom, kMapMaxZoom));
  }

  void _zoomToStores() => _mapController.move(_mapController.camera.center, kMinStoreZoom);

  Future<void> _recenterOnUser() async {
    if (!_hasRealLocation) {
      // Erneut fragen (vielleicht inzwischen erlaubt)
      final loc = await LocationService.getCurrentLocation();
      if (!mounted) return;
      setState(() => _location = loc);
      if (LocationService.isFallback(loc)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Standort nicht verfügbar. Bitte im Browser oder in den Einstellungen erlauben.')),
        );
        return;
      }
    }
    _mapController.move(LatLng(_location!.latitude, _location!.longitude), kStartZoom);
  }

  /// „Wo gibt es …?“ öffnen; gewählten Laden auf der Karte zeigen.
  Future<void> _openWhereToBuy() async {
    final from = _location ?? LocationService.fallbackLocation;
    final store = await Navigator.push<Store>(
      context,
      MaterialPageRoute(builder: (_) => WhereToBuyScreen(from: from)),
    );
    if (store == null || !mounted) return;
    setState(() {
      _isMapView = true;
      _selectedStore = store;
      _activeChainFilter = 'Alle';
    });
    // Karte wird beim Umschalten erst gebaut → nach dem Frame bewegen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _mapController.move(LatLng(store.latitude, store.longitude), kAllStoresZoom);
    });
  }

  /// Liste: nächste geladene Läden zuerst (begrenzt).
  List<Store> _listStores(UserLocation loc) {
    final stores = filterStores(StoreDirectory.all, chainFilter: _activeChainFilter);
    final d = {
      for (final s in stores) s.id: OptimizerService.haversineMeters(loc.latitude, loc.longitude, s.latitude, s.longitude),
    };
    final sorted = [...stores]..sort((a, b) => d[a.id]!.compareTo(d[b.id]!));
    return sorted.take(_listLimit).toList();
  }

  @override
  Widget build(BuildContext context) {
    final userLoc = _location ?? LocationService.fallbackLocation;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            const Text('Karte', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 20, color: AppColors.ink)),
            // Anzahl sichtbarer Läden nur im Entwickler-Build
            if (kDebugMode) ...[
              const SizedBox(width: 8),
              Text('${_visibleStores.length} · z${_zoom.toStringAsFixed(1)}',
                  style: const TextStyle(fontSize: 12, color: AppColors.inkSubtle)),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Meine Märkte',
            icon: const Icon(Icons.tune_rounded, color: AppColors.inkMuted),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyStoresScreen())),
          ),
          // Kartenstil: Standard, OpenStreetMap, Satellit
          PopupMenuButton<TileStyle>(
            icon: const Icon(Icons.layers_outlined, color: AppColors.inkMuted),
            tooltip: 'Kartenstil',
            onSelected: (style) => setState(() => _tileStyle = style),
            itemBuilder: (ctx) => [
              for (final (style, icon) in const [
                (TileStyle.voyager, Icons.map_outlined),
                (TileStyle.openStreetMap, Icons.streetview_rounded),
                (TileStyle.satellite, Icons.satellite_alt_rounded),
              ])
                PopupMenuItem(
                  value: style,
                  child: Row(children: [
                    Icon(icon, size: 18, color: AppColors.inkMuted),
                    const SizedBox(width: 10),
                    Expanded(child: Text(tileStyleLabel(style))),
                    if (style == _tileStyle) const Icon(Icons.check_rounded, size: 18, color: AppColors.primary),
                  ]),
                ),
            ],
          ),
          // Karte ↔ Liste
          IconButton(
            tooltip: _isMapView ? 'Als Liste zeigen' : 'Als Karte zeigen',
            icon: Icon(_isMapView ? Icons.format_list_bulleted_rounded : Icons.map_outlined, color: AppColors.inkMuted),
            onPressed: () => setState(() => _isMapView = !_isMapView),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Stack(
              children: [
                Column(
                  children: [
                    MapFilterBar(
                      activeChainFilter: _activeChainFilter,
                      onChainFilterSelected: _onChainFilterSelected,
                      onSearch: _openWhereToBuy,
                    ),
                    Expanded(
                      child: _isMapView ? _buildMap(userLoc) : _buildList(userLoc),
                    ),
                  ],
                ),
                if (_selectedStore != null && _isMapView)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: SelectedStoreSheet(
                      store: _selectedStore!,
                      // Ohne echten Standort keine Wegzeiten (nicht vom Ersatzort aus rechnen)
                      userLocation: _hasRealLocation ? _location : null,
                      onClose: () => setState(() => _selectedStore = null),
                      onPlanFromStore: _planFromStore,
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildList(UserLocation userLoc) {
    final stores = _listStores(userLoc);
    if (stores.isEmpty) {
      return _EmptyNote(
        text: _hasRealLocation
            ? 'In der Nähe sind keine Läden erfasst (Quelle: OpenStreetMap).'
            : 'Ohne Standort zeigt die Liste die Läden des Kartenausschnitts. Bitte auf der Karte zu einem Ort zoomen.',
      );
    }
    return StoreListView(stores: stores, selectedStoreId: _selectedStore?.id, onPlanFromStore: _planFromStore);
  }

  Widget _buildMap(UserLocation userLoc) {
    final userPos = LatLng(userLoc.latitude, userLoc.longitude);
    final selected = _selectedStore;
    // Ausblendende unten, sichtbare nach Rang darüber, gewählter Laden ganz oben.
    final drawn = [
      for (final s in _fading.values) if (s.id != selected?.id) s,
      for (final s in _visibleStores) if (s.id != selected?.id) s,
      if (selected != null) selected,
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _hasRealLocation ? userPos : _germanyCenter,
            initialZoom: _hasRealLocation ? kStartZoom : _germanyZoom,
            minZoom: kMapMinZoom,
            maxZoom: kMapMaxZoom,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all),
            onMapReady: () => _onCamera(_mapController.camera),
            onPositionChanged: (camera, _) => _onCamera(camera),
          ),
          children: [
            TileLayer(
              urlTemplate: tileUrlFor(_tileStyle),
              fallbackUrl: _tileStyle == TileStyle.voyager ? AppConfig.openStreetMapUrl : null,
              userAgentPackageName: 'de.einkaufsoptimierer.app',
              maxZoom: 19,
            ),
            // Lizenzpflichtige Namensnennung (OSM, CARTO, Esri): kleines ⓘ unten links,
            // beim Öffnen kurz aufgeklappt (so erlaubt es die OSM-Richtlinie für Mobilgeräte).
            // Vollständig unter Profil → Rechtliches.
            RichAttributionWidget(
              alignment: AttributionAlignment.bottomLeft,
              showFlutterMapAttribution: false,
              popupInitialDisplayDuration: const Duration(seconds: 4),
              attributions: [
                for (final c in tileCreditsFor(_tileStyle))
                  TextSourceAttribution(c.text, prependCopyright: false, onTap: () => launchUrl(Uri.parse(c.url))),
              ],
            ),
            MarkerLayer(
              markers: [
                if (_hasRealLocation)
                  Marker(
                    point: userPos,
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    child: const UserLocationMarker(),
                  ),
                ...buildStoreMarkers(
                  stores: drawn,
                  fading: {for (final id in _fading.keys) if (id != selected?.id) id},
                  selectedStoreId: selected?.id,
                  onStoreTap: (store) => setState(() => _selectedStore = store),
                ),
              ],
            ),
          ],
        ),

        // Hinweis bzw. Status oben in der Mitte
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Center(child: _statusPill()),
        ),

        // Zoom und Standort (rechts)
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
                onPressed: () => _zoomBy(1),
                child: const Icon(Icons.add_rounded, size: 20),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'map_zoom_out_tile',
                backgroundColor: Colors.white,
                foregroundColor: AppColors.ink,
                elevation: 3,
                tooltip: 'Herauszoomen',
                onPressed: () => _zoomBy(-1),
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

  /// Ein Hinweis zur Zeit: zu weit draußen, lädt, Fehler oder keine Läden.
  Widget _statusPill() {
    if (_zoom < kMinStoreZoom) {
      return MapStatusPill(icon: Icons.zoom_in_rounded, text: kZoomInHint, onTap: _zoomToStores);
    }
    if (!StoreDirectory.ready && StoreDirectory.indexError != null) {
      return const MapStatusPill(icon: Icons.error_outline_rounded, text: 'Ladenverzeichnis fehlt. Läden können nicht angezeigt werden.', warn: true);
    }
    final bounds = _visible;
    if (bounds == null) return const SizedBox.shrink();
    final box = _box(bounds, kViewportMargin);
    if (StoreDirectory.hasFailures(box)) {
      return MapStatusPill(
        icon: Icons.cloud_off_rounded,
        text: 'Läden hier konnten nicht geladen werden. Erneut versuchen',
        warn: true,
        onTap: () => _loadArea(_mapController.camera, retry: true),
      );
    }
    if (_areaLoading && _visibleStores.isEmpty) {
      return const MapStatusPill(icon: Icons.hourglass_top_rounded, text: 'Läden werden geladen …');
    }
    if (!_areaLoading && StoreDirectory.isLoaded(box) && _visibleStores.isEmpty) {
      final anyHere = StoreDirectory.storesIn(box).isNotEmpty;
      if (_activeChainFilter != 'Alle' && anyHere) {
        return MapStatusPill(icon: Icons.filter_alt_off_rounded, text: 'Keine Läden „$_activeChainFilter“ hier');
      }
      if (_zoom < kAllStoresZoom && anyHere) {
        return MapStatusPill(icon: Icons.zoom_in_rounded, text: 'Weiter heranzoomen für kleinere Läden', onTap: () => _zoomBy(1));
      }
      return const MapStatusPill(icon: Icons.info_outline_rounded, text: 'Hier sind keine Läden erfasst (Quelle: OpenStreetMap)');
    }
    return const SizedBox.shrink();
  }
}

/// Runde Hinweis-Pille über der Karte.
class MapStatusPill extends StatelessWidget {
  const MapStatusPill({super.key, required this.icon, required this.text, this.onTap, this.warn = false});

  final IconData icon;
  final String text;
  final VoidCallback? onTap;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final fg = warn ? AppColors.danger : AppColors.ink;
    return Material(
      color: warn ? AppColors.dangerSoft : Colors.white,
      elevation: 3,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 8),
            Flexible(child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg))),
          ]),
        ),
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Text(text, textAlign: TextAlign.center, style: AppText.small),
        ),
      );
}
