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

/// Gehört der Laden zur Kategorie? ('Alle' = kein Filter.)
bool matchesCategory(Store s, String chainFilter) {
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
}

/// Filtert Filialen nach Kategorie ('Alle' = kein Filter). Kein Gebietsfilter:
/// Die Karte zeigt ganz Deutschland, geladen wird je Ausschnitt.
List<Store> filterStores(List<Store> stores, {required String chainFilter}) =>
    chainFilter == 'Alle' ? stores : stores.where((s) => matchesCategory(s, chainFilter)).toList();
