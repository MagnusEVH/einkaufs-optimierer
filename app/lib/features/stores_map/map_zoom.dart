// app/lib/features/stores_map/map_zoom.dart
//
// Wann welche Läden auf der Karte erscheinen. Alle Zoomwerte stehen hier.
//
// Jeder Laden bekommt eine Stufe: zuerst die Vorliebe des Nutzers (gewählte
// Ketten), dann die Ladengröße. Fehlt die Größe, gilt der Laden als mittel.
// Hineinzoomen blendet Stufe für Stufe ein, herauszoomen in umgekehrter
// Reihenfolge wieder aus. Kein Zusammenfassen zu Kreisen.

import '../../core/models/store.dart';

/// Unterhalb davon (Stadtebene) keine Läden, nur der Hinweis zum Heranzoomen.
const double kMinStoreZoom = 11;

/// Ab hier bevorzugte und große Läden.
const double kPreferredAndLargeZoom = kMinStoreZoom;

/// Ab hier zusätzlich mittlere Läden (und solche ohne Größenangabe).
const double kMediumZoom = 12;

/// Ab hier alle Läden.
const double kAllStoresZoom = 13;

/// Zoom beim Öffnen der Karte und beim Zentrieren auf den Standort.
const double kStartZoom = 13;

/// Kleinster und größter Zoom der Karte (5 = ganz Deutschland im Blick).
const double kMapMinZoom = 5;
const double kMapMaxZoom = 18.5;

/// Dauer für sanftes Ein- und Ausblenden der Marker.
const Duration kMarkerFade = Duration(milliseconds: 260);

/// Wartezeit nach Schieben/Zoomen, bevor Kacheln geladen werden.
const Duration kAreaLoadDebounce = Duration(milliseconds: 250);

/// Rand um den sichtbaren Ausschnitt (Anteil), damit beim Schieben nichts aufblitzt.
const double kViewportMargin = 0.2;

/// Text unterhalb von [kMinStoreZoom].
const String kZoomInHint = 'Zum Anzeigen der Läden heranzoomen';

/// Rang eines Ladens: 3 = bevorzugt, 2 = groß, 1 = mittel/unbekannt, 0 = klein.
/// Höherer Rang = früher sichtbar und bei Überlappung oben.
int storeRank(Store store, {Set<String> preferredChains = const {}}) {
  if (preferredChains.contains(store.chain.name)) return 3;
  switch (store.size ?? StoreSize.medium) {
    case StoreSize.large:
      return 2;
    case StoreSize.medium:
      return 1;
    case StoreSize.small:
      return 0;
  }
}

/// Ab welchem Zoom ein Laden mit diesem Rang sichtbar ist.
double revealZoomForRank(int rank) {
  if (rank >= 2) return kPreferredAndLargeZoom;
  if (rank == 1) return kMediumZoom;
  return kAllStoresZoom;
}

/// Ist der Laden bei diesem Zoom sichtbar?
bool isStoreVisibleAt(Store store, double zoom, {Set<String> preferredChains = const {}}) =>
    zoom >= revealZoomForRank(storeRank(store, preferredChains: preferredChains));

/// Sichtbare Läden, aufsteigend nach Rang sortiert: der Letzte wird zuletzt
/// gezeichnet und liegt damit oben. Gleichstand: südlicher oben (wirkt räumlich richtig).
List<Store> visibleStoresAt(List<Store> stores, double zoom, {Set<String> preferredChains = const {}}) {
  if (zoom < kMinStoreZoom) return const [];
  final ranked = [
    for (final s in stores)
      if (isStoreVisibleAt(s, zoom, preferredChains: preferredChains)) (s, storeRank(s, preferredChains: preferredChains)),
  ];
  ranked.sort((a, b) {
    final r = a.$2.compareTo(b.$2);
    return r != 0 ? r : b.$1.latitude.compareTo(a.$1.latitude);
  });
  return [for (final r in ranked) r.$1];
}
