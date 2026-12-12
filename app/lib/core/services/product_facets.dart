// app/lib/core/services/product_facets.dart
//
// Produktauswahl mit "Anpassen" (Wunsch Magnus 12.12.): Ein Grundartikel
// ("Schokolade") lässt sich Stufe für Stufe genauer machen: Marke → Sorte →
// Größe. Jede Stufe zeigt nur Werte, die zur bisherigen Wahl passen; Stufen
// mit nur einem Wert entfallen. "Egal" ist auf jeder Stufe möglich.
//
// Gespeichert wird ohne neues Feld: Die Wahl steht im Namen auf der Liste
// ("Schokolade · Milka Alpenmilch") und, sobald sie eindeutig ist, im
// Produkt. Beides gleicht die gemeinsame Liste schon heute ab.

import '../models/product.dart';
import 'brand_directory.dart';
import 'item_groups.dart';
import 'offer_products.dart';

enum Facet { brand, kind, size }

extension FacetTitle on Facet {
  String get title => switch (this) {
        Facet.brand => 'Marke',
        Facet.kind => 'Sorte',
        Facet.size => 'Größe',
      };
}

/// Trenner zwischen Grundartikel und Wahl im Namen auf der Liste.
const facetSeparator = ' · ';

/// "Egal" auf einer Stufe.
const anyValue = '*';

const _houseBrand = 'Eigenmarke';

class Refinement {
  final ItemGroup group;

  /// Gewählte Werte je Stufe in Wahl-Reihenfolge ([anyValue] = Egal).
  final Map<Facet, String> picks;

  const Refinement(this.group, [this.picks = const {}]);

  /// Wert eines Produkts auf einer Stufe ("Milka", "Alpenmilch", "100 g").
  static String valueOf(ItemGroup g, Product p, Facet f) {
    switch (f) {
      case Facet.brand:
        return _brandOf(p);
      case Facet.kind:
        var s = g.shortLabel(p);
        final brand = _brandOf(p);
        if (brand != _houseBrand) {
          s = s.replaceAll(RegExp('(^|\\s)${RegExp.escape(brand)}(?=\\s|\$)', caseSensitive: false), ' ').trim();
        }
        s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (s.isEmpty || s.toLowerCase() == brand.toLowerCase()) return 'Standard';
        return s[0].toUpperCase() + s.substring(1);
      case Facet.size:
        return _sizeOf(p);
    }
  }

  static String _brandOf(Product p) {
    final b = p.brand?.trim() ?? '';
    if (b.isEmpty || b == _houseBrand || p.isPrivateLabel) return _houseBrand;
    return b;
  }

  static String _sizeOf(Product p) {
    final a = p.quantityAmount;
    if (a <= 0) return '';
    final n = a == a.roundToDouble() ? a.toInt().toString() : a.toString().replaceAll('.', ',');
    final unit = switch (p.quantityUnit) {
      'piece' => 'Stück',
      final u => u,
    };
    return '$n $unit';
  }

  /// Katalog plus gültige übernommene Angebote der Gruppe (mehr Marken).
  List<Product> get pool => [...group.products, ...OfferProducts.forGroup(group)];

  /// Produkte, die zur bisherigen Wahl passen.
  List<Product> get products => pool
      .where((p) => picks.entries.every((e) => e.value == anyValue || valueOf(group, p, e.key) == e.value))
      .toList();

  /// Werte einer Stufe unter den passenden Produkten, günstigste zuerst.
  List<String> values(Facet f) {
    final best = <String, int>{};
    for (final p in products) {
      final v = valueOf(group, p, f);
      if (v.isEmpty) continue;
      final price = _cheapest(p) ?? 1 << 30;
      if (!best.containsKey(v) || price < best[v]!) best[v] = price;
    }
    final out = best.keys.toList()..sort((a, b) => best[a]!.compareTo(best[b]!));
    // Marken aus Open Food Facts (ohne Preis) hinten an, solange die Marke
    // noch offen ist
    if (f == Facet.brand && !picks.containsKey(Facet.brand)) {
      final known = {for (final v in out) v.toLowerCase()};
      for (final b in BrandDirectory.forGroup(group.name)) {
        if (known.add(b.toLowerCase())) out.add(b);
      }
    }
    return out;
  }

  /// Wert nur aus der Markenliste: kein Produkt mit Preis dazu.
  bool isListedOnly(Facet f, String value) =>
      f == Facet.brand && !products.any((p) => valueOf(group, p, f) == value);

  /// Günstigster Preis für einen Wert auf einer Stufe (Cent).
  int? fromPrice(Facet f, String value) {
    int? best;
    for (final p in products) {
      if (valueOf(group, p, f) != value) continue;
      final c = _cheapest(p);
      if (c != null && (best == null || c < best)) best = c;
    }
    return best;
  }

  /// Günstigster Preis über alle passenden Produkte (Cent).
  int? get fromPriceAll {
    int? best;
    for (final p in products) {
      final c = _cheapest(p);
      if (c != null && (best == null || c < best)) best = c;
    }
    return best;
  }

  static int? _cheapest(Product p) =>
      p.prices.values.isEmpty ? null : p.prices.values.reduce((a, b) => a < b ? a : b);

  /// Ketten, bei denen es einen Wert nur als übernommenes Angebot gibt
  /// (nicht im Preiskatalog). Leer, wenn der Katalog den Wert kennt.
  List<String> offerOnlyChains(Facet f, String value) {
    final matching = products.where((p) => valueOf(group, p, f) == value).toList();
    if (matching.isEmpty || matching.any((p) => !OfferProducts.isOffer(p))) return const [];
    return {for (final p in matching) ...p.prices.keys}.toList();
  }

  /// Nächste offene Stufe mit mehr als einem Wert, null = fertig.
  Facet? get next {
    for (final f in Facet.values) {
      if (picks.containsKey(f)) continue;
      if (values(f).length > 1) return f;
    }
    return null;
  }

  Refinement pick(Facet f, String value) => Refinement(group, {...picks, f: value});

  /// Nur die ersten [n] Entscheidungen behalten (zurück im Brotkrumenpfad).
  Refinement upTo(int n) => Refinement(group, Map.fromEntries(picks.entries.take(n)));

  /// Eindeutiges Produkt, wenn nur noch eines passt.
  Product? get unique {
    final ps = products;
    return ps.length == 1 ? ps.single : null;
  }

  /// Echte Wahl getroffen (nicht nur "Egal")?
  bool get isRefined => picks.values.any((v) => v != anyValue);

  /// Name auf der Liste: "Schokolade", "Schokolade · Milka Alpenmilch".
  String get label {
    // Eindeutig gewählt: auch die übersprungenen Stufen nennen, die sich in
    // der Gruppe unterscheiden ("Milka" → "Milka Alpenmilch")
    final u = unique;
    final all = Refinement(group);
    final parts = [
      for (final f in Facet.values)
        if (picks[f] != null && picks[f] != anyValue)
          picks[f]!
        else if (u != null && all.values(f).length > 1)
          valueOf(group, u, f),
    ];
    return parts.isEmpty ? group.name : '${group.name}$facetSeparator${parts.join(' ')}';
  }

  /// Wahl aus dem Namen auf der Liste lesen. null, wenn der Name kein
  /// Grundartikel ist.
  static Refinement? parse(String rawText) {
    final i = rawText.indexOf(facetSeparator);
    final head = i < 0 ? rawText : rawText.substring(0, i);
    final g = ItemGroups.byName(head);
    if (g == null) return null;
    var r = Refinement(g);
    if (i < 0) return r;
    var rest = ' ${rawText.substring(i + facetSeparator.length).toLowerCase()} ';
    for (final f in Facet.values) {
      final vals = r.values(f)..sort((a, b) => b.length.compareTo(a.length));
      for (final v in vals) {
        final needle = ' ${v.toLowerCase()} ';
        if (rest.contains(needle)) {
          r = r.pick(f, v);
          rest = rest.replaceFirst(needle, ' ');
          break;
        }
      }
    }
    return r;
  }

  /// Wahl, die zu einem fest gewählten Produkt führt (ältere Einträge, die
  /// noch über die flache Sortenliste gewählt wurden).
  static Refinement fromProduct(ItemGroup g, Product p) {
    var r = Refinement(g);
    for (var f = r.next; f != null; f = r.next) {
      r = r.pick(f, valueOf(g, p, f));
    }
    return r;
  }

  /// Aktuelle Wahl eines Listeneintrags.
  static Refinement? ofItem(String rawText, {Product? pinned}) {
    final r = parse(rawText);
    if (r == null) return null;
    if (pinned != null && !r.isRefined && r.group.products.any((p) => p.id == pinned.id)) {
      return fromProduct(r.group, pinned);
    }
    return r;
  }
}

/// Kurzer Name für Kachel und Zeile: die Wahl ohne Grundartikel
/// ("Schokolade · Milka Alpenmilch" → "Milka Alpenmilch"). Das Icon zeigt die
/// Warengruppe schon.
String listName(String rawText) {
  final i = rawText.indexOf(facetSeparator);
  return i < 0 ? rawText : rawText.substring(i + facetSeparator.length);
}
