// app/lib/core/services/list_paste.dart
//
// "Liste einfügen": Text von einem Zettel (iPhone Live Text), aus Notizen
// oder einer Nachricht in einzelne Artikel zerlegen. Kostenlos und offline,
// keine Texterkennung in der App: das Foto liest das iPhone selbst.

import '../models/item_amount.dart';

/// Eine erkannte Zeile.
class PastedItem {
  /// Bereinigter Text, so wie er auf die Liste geht ("500 g Erdbeeren").
  final String text;
  final String name;
  final ItemAmount amount;

  /// Steht schon (offen) auf der Liste.
  final bool duplicate;

  const PastedItem({required this.text, required this.name, required this.amount, this.duplicate = false});
}

class ListPaste {
  ListPaste._();

  static final _lineBreak = RegExp(r'[\r\n;]+');
  // Komma trennt Artikel, aber nicht in Zahlen ("Mehl 1,5 kg")
  static final _comma = RegExp(r'(?<!\d),|,(?!\d)');
  // Aufzählungszeichen, Kästchen und Nummern am Anfang
  static final _bullet = RegExp(r'^(?:[-–—•*·▪●○◦□■☐☑☒✓✔✗>+]+|\[[ xX✓]?\]|\(\s?\)|\d{1,2}[.)](?!\d))\s*');
  // Reste der Texterkennung am Rand (|, Anführungszeichen, Punkte)
  static final _edge = RegExp(r'''^[\s|:.,'"´`_~]+|[\s|:.,'"´`_~]+$''');
  static final _letters = RegExp(r'[A-Za-zÄÖÜäöüß]');

  /// Wörter, die auf einem Zettel stehen, aber kein Artikel sind.
  static const _headings = {
    'einkaufsliste', 'einkauf', 'einkaufen', 'liste', 'einkaufszettel', 'zettel', 'todo', 'to do', 'noch kaufen', 'kaufen',
  };

  /// Zerlegt [raw] in Artikel. [existing] = Namen, die schon offen auf der
  /// Liste stehen (klein geschrieben verglichen).
  static List<PastedItem> parse(String raw, {Iterable<String> existing = const []}) {
    final onList = existing.map(_key).toSet();
    final seen = <String>{};
    final result = <PastedItem>[];

    var lines = raw.split(_lineBreak);
    // Eine einzelne Zeile mit Kommas ("Milch, Eier, Brot") ist eine Aufzählung.
    // Nur wenn alle Teile kurz sind, sonst ist es ein Satz mit Komma.
    final filled = lines.where((l) => l.trim().isNotEmpty).toList();
    if (filled.length == 1) {
      final parts = filled.first.split(_comma);
      if (parts.length > 1 && parts.every((p) => _words(p) <= 4)) lines = parts;
    }

    for (final line in lines) {
      var t = line.trim();
      // Mehrfache Aufzählungszeichen ("- [ ] Milch") nacheinander entfernen
      for (var i = 0; i < 3; i++) {
        final next = t.replaceFirst(_bullet, '').trim();
        if (next == t) break;
        t = next;
      }
      t = t.replaceAll(_edge, '').replaceAll(RegExp(r'\s+'), ' ').trim();
      if (t.isEmpty || !_letters.hasMatch(t)) continue;
      if (t.length > 60 || _words(t) > 6) continue; // ganze Sätze sind keine Artikel
      if (line.trim().endsWith(':')) continue; // Überschrift ("REWE:")
      if (_headings.contains(t.toLowerCase())) continue;

      final parsed = parseItemInput(t);
      if (parsed.name.isEmpty) continue;
      final key = _key(parsed.name);
      if (!seen.add(key)) continue; // doppelt auf dem Zettel
      result.add(PastedItem(text: t, name: parsed.name, amount: parsed.amount, duplicate: onList.contains(key)));
    }
    return result;
  }

  static int _words(String s) => s.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

  static String _key(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}
