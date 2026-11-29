// app/lib/features/stores_map/map_tile_style.dart

import '../../core/config/app_config.dart';

enum TileStyle {
  voyager,
  openStreetMap,
  satellite,
}

/// Kachel-URL für den gewählten Kartenstil.
String tileUrlFor(TileStyle style) {
  switch (style) {
    case TileStyle.voyager:
      return AppConfig.cartoVoyagerUrl;
    case TileStyle.openStreetMap:
      return AppConfig.openStreetMapUrl;
    case TileStyle.satellite:
      return AppConfig.satelliteUrl;
  }
}

/// Name im Kartenstil-Menü.
String tileStyleLabel(TileStyle style) => switch (style) {
      TileStyle.voyager => 'Standard',
      TileStyle.openStreetMap => 'OpenStreetMap klassisch',
      TileStyle.satellite => 'Satellit',
    };

/// Eine Pflicht-Namensnennung mit Link zur Lizenz.
typedef MapCredit = ({String text, String url});

const osmCredit = (text: '© OpenStreetMap-Mitwirkende (ODbL)', url: 'https://www.openstreetmap.org/copyright');
const cartoCredit = (text: '© CARTO', url: 'https://carto.com/attributions');
const esriCredit = (text: 'Luftbilder © Esri, Maxar, Earthstar Geographics', url: 'https://www.esri.com/en-us/legal/terms/full-master-agreement');

/// Pflicht-Namensnennung für den gewählten Kachel-Anbieter. Die Ladendaten
/// stammen immer aus OpenStreetMap, darum steht OSM auch beim Luftbild.
List<MapCredit> tileCreditsFor(TileStyle style) => switch (style) {
      TileStyle.voyager => const [osmCredit, cartoCredit],
      TileStyle.openStreetMap => const [osmCredit],
      TileStyle.satellite => const [esriCredit, osmCredit],
    };

/// Kurzfassung in einer Zeile (für Tests und Bildschirmleser).
String tileAttributionFor(TileStyle style) => tileCreditsFor(style).map((c) => c.text).join(', ');
