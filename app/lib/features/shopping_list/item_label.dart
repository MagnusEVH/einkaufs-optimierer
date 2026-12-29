// app/lib/features/shopping_list/item_label.dart
//
// Zerlegt einen Listeneintrag für Kachel und Zeile: kurzer Name, Grundartikel,
// Packungsgröße, Menge. Nur Anzeige, gespeichert wird weiter der ganze Text.

import '../../core/models/item_amount.dart';
import '../../core/models/list_item.dart';
import '../../core/services/product_facets.dart';

class ItemLabel {
  /// "Milka Alpenmilch", "Milch"
  final String name;

  /// Grundartikel ("Schokolade"), leer, wenn der Name ihn schon nennt.
  final String kind;

  /// Packungsgröße aus dem Namen ("5,2 kg"), sonst leer.
  final String size;

  /// Menge ("500 ml", "2×"), leer = keine Angabe.
  final String amount;
  const ItemLabel({required this.name, this.kind = '', this.size = '', this.amount = ''});

  static final _sizeAtEnd = RegExp(r'^(.*?)\s*\b(\d+(?:,\d+)? (?:g|kg|ml|l|Stück))$');
  static final _timesAtEnd = RegExp(r'^(.+?)\s(\d+)\s*[x×]$');

  factory ItemLabel.of(ShoppingListItem item) => ItemLabel.parse(item.rawText, item.amount);

  factory ItemLabel.parse(String rawText, ItemAmount itemAmount) {
    final i = rawText.indexOf(facetSeparator);
    var kind = i < 0 ? '' : rawText.substring(0, i);
    var name = listName(rawText);
    var size = '';
    var amount = itemAmount.label;
    if (kind.isNotEmpty) {
      final m = _sizeAtEnd.firstMatch(name);
      if (m != null) {
        size = m.group(2)!;
        name = m.group(1)!.isEmpty ? kind : m.group(1)!;
      }
      // "Barilla Spaghetti" sagt schon, was es ist
      if (name.toLowerCase().contains(kind.toLowerCase())) kind = '';
    } else if (!itemAmount.effectiveUnit.isCount) {
      // "Mineralwasser 6 × 1,5 l" ist als "Mineralwasser 6 ×" mit 1,5 l gespeichert
      final m = _timesAtEnd.firstMatch(name);
      if (m != null) {
        name = m.group(1)!;
        amount = '${m.group(2)} × $amount';
      }
    }
    return ItemLabel(name: name, kind: kind, size: size, amount: amount);
  }
}
