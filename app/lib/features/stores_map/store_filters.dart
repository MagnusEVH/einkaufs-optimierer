// app/lib/features/stores_map/store_filters.dart

import '../../core/models/store.dart';

/// Kategorien der Filterleiste (Reihenfolge = Anzeige).
const storeCategories = [
  'Alle',
  'Mit Preisen',
  'Discounter',
  'Supermarkt',
  'Drogerie',
  'Bio',
  'Asia & International',
  'Mehrere an einem Ort',
];

/// Gebietswahl für ein ganzes Bundesland: `'$regionPrefix$name'`.
const regionPrefix = 'Bundesland: ';

String regionArea(String region) => '$regionPrefix$region';

/// Liegt der Laden im gewählten Gebiet? 'Alle', ein Landkreis oder [regionArea].
bool inArea(Store s, String area) {
  if (area == 'Alle') return true;
  if (area.startsWith(regionPrefix)) return s.region == area.substring(regionPrefix.length);
  return s.district == area;
}

/// Filtert Filialen nach Gebiet (Landkreis oder Bundesland) und Kategorie ('Alle' = kein Filter).
List<Store> filterStores(
  List<Store> stores, {
  required String district,
  required String chainFilter,
}) {
  return stores.where((s) {
    if (!inArea(s, district)) return false;
    switch (chainFilter) {
      case 'Mit Preisen':
        return s.chain.hasPrices;
      case 'Discounter':
        return s.chain.isDiscounter;
      case 'Supermarkt':
        return s.chain.isSupermarket;
      case 'Drogerie':
        return s.chain.isDrugstore;
      case 'Bio':
        return s.chain == SupermarketChain.bio;
      case 'Asia & International':
        return s.chain.isSpecialty;
      case 'Mehrere an einem Ort': // verschiedene Ketten in < 500 m (ein Halt)
        return s.clusterNum != null;
    }
    return true;
  }).toList();
}
