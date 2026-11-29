// app/lib/core/services/opening_hours.dart
//
// Liest die häufigen Formen des OSM-Feldes opening_hours, z. B.
//   "Mo-Sa 07:00-22:00"
//   "Mo-Fr 08:00-20:00; Sa 08:00-18:00; Su off"
//   "Mo,We,Fr 09:00-12:00,14:00-18:00"
//   "Mo-Sa 07:00-21:00; PH off"
//   "24/7"
// Alles andere (Feiertagsregeln, Monate, Wochen, "sunrise" …) gilt als
// unbekannt: dann entscheidet die App nicht, ob offen ist.

class OpeningHours {
  OpeningHours._();

  static const _days = ['mo', 'tu', 'we', 'th', 'fr', 'sa', 'su'];
  static final _time = RegExp(r'^(\d{1,2}):(\d{2})-(\d{1,2}):(\d{2})$');

  /// true = offen, false = geschlossen, null = unbekannt/nicht lesbar.
  static bool? isOpenAt(String? spec, DateTime at) {
    if (spec == null) return null;
    final s = spec.trim();
    if (s.isEmpty) return null;
    if (s == '24/7') return true;

    final day = at.weekday - 1; // 0 = Montag
    final minute = at.hour * 60 + at.minute;
    // Tag davor, für Zeiten über Mitternacht ("Fr 18:00-02:00")
    final prevDay = (day + 6) % 7;

    bool? result;
    var matchedToday = false;
    var anyRule = false;
    for (final raw in s.split(';')) {
      // "07:00 - 22:00" → "07:00-22:00", "Mo, We" → "Mo,We", "Su,PH off" → "Su off"
      final rule = raw
          .trim()
          .replaceAll(RegExp(r'\s*-\s*'), '-')
          .replaceAll(RegExp(r'\s*,\s*'), ',')
          .replaceAll(RegExp(r',PH\b', caseSensitive: false), '')
          .replaceAll(RegExp(r'\bPH,', caseSensitive: false), '');
      if (rule.isEmpty) continue;
      final lower = rule.toLowerCase();
      // Feiertage lassen wir aus: ohne Kalender unbekannt
      if (lower.startsWith('ph')) continue;

      final parts = rule.split(RegExp(r'\s+'));
      Set<int>? days;
      String times;
      if (parts.length == 1) {
        // Nur Zeiten ("07:00-20:00") = jeden Tag
        days = {0, 1, 2, 3, 4, 5, 6};
        times = parts.first;
      } else {
        days = _parseDays(parts.first.toLowerCase());
        times = parts.sublist(1).join('');
      }
      if (days == null) return null; // unbekanntes Format
      anyRule = true;

      final off = times.toLowerCase() == 'off' || times.toLowerCase() == 'closed';
      final ranges = off ? const <(int, int)>[] : _parseTimes(times);
      if (ranges == null) return null;

      // Späteste passende Regel gewinnt (OSM: spätere Regeln überschreiben)
      if (days.contains(day)) {
        matchedToday = true;
        result = ranges.any((r) => r.$1 <= minute && (r.$2 > r.$1 ? minute < r.$2 : true));
      }
      // Öffnung über Mitternacht vom Vortag
      if (days.contains(prevDay) && !(result ?? false)) {
        if (ranges.any((r) => r.$2 <= r.$1 && minute < r.$2)) result = true;
      }
    }
    if (!anyRule) return null;
    if (!matchedToday) return result ?? false; // Tag nicht genannt = geschlossen
    return result;
  }

  static Set<int>? _parseDays(String token) {
    final set = <int>{};
    for (final part in token.split(',')) {
      if (part.contains('-')) {
        final ab = part.split('-');
        if (ab.length != 2) return null;
        final a = _days.indexOf(ab[0]), b = _days.indexOf(ab[1]);
        if (a < 0 || b < 0) return null;
        for (var i = a;; i = (i + 1) % 7) {
          set.add(i);
          if (i == b) break;
        }
      } else {
        final i = _days.indexOf(part);
        if (i < 0) return null;
        set.add(i);
      }
    }
    return set.isEmpty ? null : set;
  }

  static List<(int, int)>? _parseTimes(String token) {
    final out = <(int, int)>[];
    for (final part in token.split(',')) {
      final m = _time.firstMatch(part.trim());
      if (m == null) return null;
      final from = int.parse(m[1]!) * 60 + int.parse(m[2]!);
      var to = int.parse(m[3]!) * 60 + int.parse(m[4]!);
      if (to == 24 * 60) to = 24 * 60; // "-24:00"
      out.add((from, to));
    }
    return out;
  }
}
