// app/lib/core/services/german_number.dart
//
// Zahlen, die jemand eintippt oder einfügt. Eine Stelle für alle Eingabefelder.

final _grouped = RegExp(r'^[1-9]\d{0,2}(\.\d{3})+(,\d*)?$'); // 1.200 · 1.200,50
final _plain = RegExp(r'^(\d+[.,]?\d*|[.,]\d+)$'); // 1200 · 12,50 · 12.5 · ,5
final _oddGroup = RegExp(r'^[1-9]\d*\.\d{3}$'); // 1200.500

/// „12,50“, „12.5“, „1.200“, „1.200,50“ → Zahl; Leeres und Uneindeutiges → null.
///
/// Ein Punkt mit genau drei Ziffern dahinter ist ein Tausenderpunkt („0.500“
/// nicht, das bleibt ein halber). [threeDecimals]: für Werte, die selbst drei
/// Nachkommastellen haben (kg, Liter, Spritpreis), dort ist „1.799“ = 1,799.
/// Steht ein Komma dabei, ist der Punkt immer ein Tausenderpunkt.
double? parseGermanNumber(String text, {bool threeDecimals = false}) {
  final t = text.trim();
  if (_grouped.hasMatch(t) && (!threeDecimals || t.contains(','))) {
    return double.parse(_dot(t.replaceAll('.', '')));
  }
  if (!_plain.hasMatch(t) || (!threeDecimals && _oddGroup.hasMatch(t))) return null;
  return double.parse(_dot(t));
}

/// Für double.parse: Komma → Punkt, ohne Punkt am Ende, nie mit Punkt vorn.
String _dot(String s) {
  final d = '0${s.replaceAll(',', '.')}';
  return d.endsWith('.') ? d.substring(0, d.length - 1) : d;
}
