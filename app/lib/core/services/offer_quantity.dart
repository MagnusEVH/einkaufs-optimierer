// app/lib/core/services/offer_quantity.dart
//
// Für welche Menge gilt ein Angebotspreis? Händler schreiben "je 100 g",
// "je 9 x 23,5-g-Pckg., (1 kg = 9,41 €)" oder "12 x 1 l". Passt die Menge nicht
// zur Katalogpackung, ist der Preis kein Packungspreis.

import '../models/item_amount.dart' show mlEqualsGram;
import '../models/product.dart';
import 'price_match.dart' show parseQuantity;

/// Menge in g oder ml, bei "150 - 200 g" von [min] bis [max].
typedef OfferAmount = ({double min, double max, String base});

const _n = r'([1-9]\d{0,2}(?:\.\d{3})+(?=\s*-?\s*(?:g|ml)(?![a-zäöüß]))|\d+(?:[.,]\d+)?)';
const _unit = r'(kg|kilo|gramm|gr|g|ml|cl|liter|ltr|l)(?![a-zäöüß])';
const _price = r'((?:\d+|-+|–)[.,]\d{2})';

/// "500 g", "9 x 23,5-g", "1,5-l", "150 - 200 g"
const _amount = '(?:(?<![\\d.,])(\\d+)\\s*[x×]\\s*)?(?<![\\d.,])$_n(?:\\s*(?:-|–|bis)\\s*$_n)?\\s*-?\\s*$_unit';

final _amounts = RegExp(_amount, caseSensitive: false);

/// "je 100 g" ohne Packung dahinter: genau dafür gilt der Preis.
final _per = RegExp('\\bje\\s+$_amount\\s*(?=\$|[,;(])', caseSensitive: false);

/// Grundpreis: "1 kg = 9,41 €", "100 g 0,99 €" oder "84,29 € je 1 kg", "0,99 €/100 g".
final _basePrices = [
  RegExp('(?<![\\d.,])$_n\\s*$_unit\\s*(?:=\\s*$_price(?:\\s*€)?|:?\\s*$_price\\s*€)', caseSensitive: false),
  RegExp('$_price\\s*€\\s*(?:/|je|pro)\\s*$_n\\s*$_unit', caseSensitive: false),
];

int _cents(String price) {
  final [euro, cent] = price.split(RegExp('[.,]'));
  return (int.tryParse(euro) ?? 0).abs() * 100 + int.parse(cent);
}

double _number(String s) => RegExp(r'^[1-9]\d{0,2}(\.\d{3})+$').hasMatch(s)
    ? double.parse(s.replaceAll('.', '')) // "1.500 ml"
    : double.parse(s.replaceAll(',', '.'));

OfferAmount _read(RegExpMatch m) {
  final count = double.parse(m.group(1) ?? '1');
  final from = _number(m.group(2)!), to = m.group(3) == null ? from : _number(m.group(3)!);
  final (factor, base) = switch (m.group(4)!.toLowerCase()) {
    'kg' || 'kilo' => (1000, 'g'),
    'l' || 'liter' || 'ltr' => (1000, 'ml'),
    'cl' => (10, 'ml'),
    'ml' => (1, 'ml'),
    _ => (1, 'g'),
  };
  final a = count * from * factor, b = count * to * factor;
  return (min: a < b ? a : b, max: a < b ? b : a, base: base);
}

/// Mengen, für die der Preis [priceCents] gilt. Grundpreise zählen nicht, außer
/// sie sind selbst der Angebotspreis ("100 g = 0,99 €" bei 0,99 €).
/// [exact]: "je 100 g", der Preis gilt sicher für genau diese Menge.
({List<OfferAmount> amounts, bool exact}) offerAmounts(String? text, int priceCents) {
  var s = text ?? '';
  final [first, second] = _basePrices;
  s = s.replaceAllMapped(first, (m) => _cents(m.group(3) ?? m.group(4)!) == priceCents ? '${m.group(1)} ${m.group(2)} ' : ' ');
  s = s.replaceAllMapped(second, (m) => _cents(m.group(1)!) == priceCents ? 'je ${m.group(2)} ${m.group(3)}, ' : ' ');
  final per = _per.allMatches(s).map(_read).toList();
  if (per.isNotEmpty) return (amounts: per, exact: true);
  return (amounts: _amounts.allMatches(s).map(_read).toList(), exact: false);
}

/// Gilt der Preis für die Packung [p]? Ohne Mengenangabe: ja. Bei mehreren
/// Größen ("400-g- oder 500-g-Pckg.") genügt eine passende, Abweichung bis
/// [tolerance] der Packung.
bool offerFitsPack(Product p, String? text, int priceCents, {double tolerance = 0.05}) {
  final (:amounts, :exact) = offerAmounts(text, priceCents);
  if (amounts.isEmpty) return true;
  final pack = parseQuantity('${p.quantityAmount} ${p.quantityUnit}');
  // Stückware: "35 l" am Müllbeutel sagt nichts über die Packung, "je 1 kg" schon
  if (pack == null) return !exact;
  final slack = pack.amount * tolerance;
  return amounts.any((a) =>
      (a.base == pack.base || mlEqualsGram(p)) && pack.amount >= a.min - slack && pack.amount <= a.max + slack);
}
