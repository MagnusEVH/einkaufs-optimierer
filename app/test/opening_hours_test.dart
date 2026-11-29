import 'package:einkaufs_optimierer/core/services/opening_hours.dart';
import 'package:flutter_test/flutter_test.dart';

// 2026-11-30 ist ein Montag
DateTime mo(int h, [int m = 0]) => DateTime(2026, 11, 30, h, m);
DateTime sa(int h, [int m = 0]) => DateTime(2026, 12, 5, h, m);
DateTime su(int h, [int m = 0]) => DateTime(2026, 12, 6, h, m);

void main() {
  test('einfacher Bereich Mo-Sa', () {
    const s = 'Mo-Sa 07:00-22:00';
    expect(OpeningHours.isOpenAt(s, mo(6, 59)), isFalse);
    expect(OpeningHours.isOpenAt(s, mo(7)), isTrue);
    expect(OpeningHours.isOpenAt(s, mo(21, 59)), isTrue);
    expect(OpeningHours.isOpenAt(s, mo(22)), isFalse);
    expect(OpeningHours.isOpenAt(s, su(12)), isFalse, reason: 'Sonntag nicht genannt = zu');
  });

  test('mehrere Regeln, off und PH', () {
    const s = 'Mo-Fr 08:00-20:00; Sa 08:00-18:00; Su off; PH off';
    expect(OpeningHours.isOpenAt(s, sa(17)), isTrue);
    expect(OpeningHours.isOpenAt(s, sa(19)), isFalse);
    expect(OpeningHours.isOpenAt(s, su(10)), isFalse);
  });

  test('Mittagspause und Tageslisten', () {
    const s = 'Mo,We,Fr 09:00-12:00,14:00-18:00';
    expect(OpeningHours.isOpenAt(s, mo(11)), isTrue);
    expect(OpeningHours.isOpenAt(s, mo(13)), isFalse);
    expect(OpeningHours.isOpenAt(s, mo(15)), isTrue);
    expect(OpeningHours.isOpenAt(s, DateTime(2026, 12, 1, 10)), isFalse, reason: 'Dienstag');
  });

  test('24/7, nur Zeiten, über Mitternacht', () {
    expect(OpeningHours.isOpenAt('24/7', su(3)), isTrue);
    expect(OpeningHours.isOpenAt('06:00-23:00', su(22)), isTrue);
    const late = 'Fr-Sa 18:00-02:00';
    expect(OpeningHours.isOpenAt(late, sa(1)), isTrue, reason: 'Freitagnacht');
    expect(OpeningHours.isOpenAt(late, su(1)), isTrue, reason: 'Samstagnacht');
    expect(OpeningHours.isOpenAt(late, su(3)), isFalse);
  });

  test('Unbekanntes bleibt unbekannt', () {
    expect(OpeningHours.isOpenAt(null, mo(10)), isNull);
    expect(OpeningHours.isOpenAt('', mo(10)), isNull);
    expect(OpeningHours.isOpenAt('Mo-Sa 07:00-20:00 "nach Absprache"', mo(10)), isNull);
    expect(OpeningHours.isOpenAt('Jan-Mar Mo-Fr 08:00-12:00', mo(10)), isNull);
    expect(OpeningHours.isOpenAt('sunrise-sunset', mo(10)), isNull);
    expect(OpeningHours.isOpenAt('PH off', mo(10)), isNull);
  });

  test('Varianten aus OSM: Su,PH off, Leerzeichen um Bindestriche', () {
    expect(OpeningHours.isOpenAt('Mo-Sa 07:00-21:00; Su,PH off', su(12)), isFalse);
    expect(OpeningHours.isOpenAt('Mo-Sa 07:00-21:00; Su, PH off', mo(12)), isTrue);
    expect(OpeningHours.isOpenAt('Mo - Sa 07:00 - 22:00', mo(21)), isTrue);
    expect(OpeningHours.isOpenAt('Mo-Fr 08:00-12:00, 14:00-18:00', mo(13)), isFalse);
  });

  test('echte Werte aus der Ladenliste', () {
    expect(OpeningHours.isOpenAt('Mo-Sa 08:00-20:00; PH off', mo(19, 30)), isTrue);
    expect(OpeningHours.isOpenAt('Mo-Sa 07:00-21:00', sa(21, 5)), isFalse);
  });
}
