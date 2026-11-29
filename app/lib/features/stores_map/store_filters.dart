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
  'Cluster (<500m)',
];

/// Filtert Filialen nach Landkreis und Kategorie ('Alle' = kein Filter).
List<Store> filterStores(
  List<Store> stores, {
  required String district,
  required String chainFilter,
}) {
  return stores.where((s) {
    if (district != 'Alle' && s.district != district) return false;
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
      case 'Cluster (<500m)':
        return s.clusterNum != null;
    }
    return true;
  }).toList();
}
