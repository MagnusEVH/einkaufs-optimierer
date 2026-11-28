// Werkzeug, kein Test: stellt das Familienwappen aus dem Foto frei.
//
//   flutter test tool/branding/crest_cutout_test.dart --dart-define=SRC=<foto.jpeg>
//
// Ablauf: Papier vom Rand her fluten (hell, wenig Farbe), die schwarze Kontur
// des Wappens hält die Flut auf. Eingeschlossene Papier-Inseln (zwischen
// Helmdecke und Federn) werden ebenfalls entfernt, wenn sie wie das Papier
// aussehen. Danach weiche Kante, zuschneiden, in Größen speichern.
// Ergebnis: assets/branding/wappen_<größe>.png (transparent).

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

const src = String.fromEnvironment('SRC');
const outDir = 'assets/branding';

void main() {
  testWidgets('Wappen freistellen', (tester) async {
    if (src.isEmpty) {
      markTestSkipped('SRC fehlt');
      return;
    }
    await tester.runAsync(() async {
      final bytes = await File(src).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final img = (await codec.getNextFrame()).image;
      final w = img.width, h = img.height;
      final rgba = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();

      int r(int i) => rgba[i * 4];
      int g(int i) => rgba[i * 4 + 1];
      int b(int i) => rgba[i * 4 + 2];
      int lum(int i) => (r(i) * 299 + g(i) * 587 + b(i) * 114) ~/ 1000;
      int sat(int i) => [r(i), g(i), b(i)].reduce(math.max) - [r(i), g(i), b(i)].reduce(math.min);

      // Papier: hell und kaum Farbe (auch der weiße Rahmen am Fotorand)
      bool paper(int i) => lum(i) > 150 && sat(i) < 48;

      final bg = Uint8List(w * h); // 1 = Hintergrund
      final queue = <int>[];
      void seed(int i) {
        if (bg[i] == 0 && paper(i)) {
          bg[i] = 1;
          queue.add(i);
        }
      }

      for (var x = 0; x < w; x++) {
        seed(x);
        seed((h - 1) * w + x);
      }
      for (var y = 0; y < h; y++) {
        seed(y * w);
        seed(y * w + w - 1);
      }
      while (queue.isNotEmpty) {
        final i = queue.removeLast();
        final x = i % w, y = i ~/ w;
        if (x > 0) seed(i - 1);
        if (x < w - 1) seed(i + 1);
        if (y > 0) seed(i - w);
        if (y < h - 1) seed(i + w);
      }

      // Eingeschlossene Inseln: Papierfarbe (beige: Rot > Blau) und nicht riesig
      final seen = Uint8List(w * h);
      var islands = 0;
      for (var start = 0; start < w * h; start++) {
        if (bg[start] == 1 || seen[start] == 1 || !paper(start)) continue;
        final comp = <int>[start];
        seen[start] = 1;
        var k = 0;
        var sumRB = 0;
        var sumY = 0;
        while (k < comp.length) {
          final i = comp[k++];
          sumRB += r(i) - b(i);
          sumY += i ~/ w;
          final x = i % w, y = i ~/ w;
          for (final n in [if (x > 0) i - 1, if (x < w - 1) i + 1, if (y > 0) i - w, if (y < h - 1) i + w]) {
            if (seen[n] == 0 && bg[n] == 0 && paper(n)) {
              seen[n] = 1;
              comp.add(n);
            }
          }
        }
        final beige = sumRB / comp.length > 14;
        // Das Namensband unten ist papierfarben: Inseln dort bleiben
        final aboveRibbon = sumY / comp.length < h * 0.74;
        if (beige && aboveRibbon && comp.length > 150 && comp.length < w * h ~/ 40) {
          for (final i in comp) {
            bg[i] = 1;
          }
          islands++;
        }
      }

      // Weiche Kante: Alpha = Anteil Vordergrund im 3x3-Feld
      final out = Uint8List(w * h * 4);
      var minX = w, minY = h, maxX = 0, maxY = 0;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = y * w + x;
          var fg = 0, n = 0;
          for (var dy = -1; dy <= 1; dy++) {
            for (var dx = -1; dx <= 1; dx++) {
              final xx = x + dx, yy = y + dy;
              if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
              n++;
              if (bg[yy * w + xx] == 0) fg++;
            }
          }
          final a = bg[i] == 1 ? (fg * 255 ~/ n ~/ 2) : (fg * 255 ~/ n);
          out[i * 4] = r(i);
          out[i * 4 + 1] = g(i);
          out[i * 4 + 2] = b(i);
          out[i * 4 + 3] = a;
          if (a > 200) {
            minX = math.min(minX, x);
            maxX = math.max(maxX, x);
            minY = math.min(minY, y);
            maxY = math.max(maxY, y);
          }
        }
      }

      final full = await _fromPixels(out, w, h);
      final crop = ui.Rect.fromLTRB(minX - 4.0, minY - 4.0, maxX + 5.0, maxY + 5.0);
      // Flutter wählt je nach Bildschirm 1x, 2x oder 3x (Basis 256 px hoch)
      for (final d in ['$outDir/2.0x', '$outDir/3.0x', 'tool/branding/out']) {
        Directory(d).createSync(recursive: true);
      }
      await _save(full, crop, 256, '$outDir/wappen.png');
      await _save(full, crop, 512, '$outDir/2.0x/wappen.png');
      await _save(full, crop, 768, '$outDir/3.0x/wappen.png');
      await _save(full, crop, 512, 'web/icons/wappen-512.png'); // Ladebildschirm im HTML
      await _save(full, crop, 2048, 'tool/branding/out/wappen_master.png'); // Vorlage, nicht in der App
      // ignore: avoid_print
      print('Wappen: ${crop.width.toInt()}x${crop.height.toInt()} px, $islands Inseln entfernt');
    });
  });
}

Future<ui.Image> _fromPixels(Uint8List px, int w, int h) {
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(px, w, h, ui.PixelFormat.rgba8888, c.complete);
  return c.future;
}

/// Zuschnitt auf die längere Seite = [size], Seitenverhältnis bleibt.
Future<void> _save(ui.Image img, ui.Rect crop, int size, String path) async {
  final scale = size / math.max(crop.width, crop.height);
  final ow = (crop.width * scale).round(), oh = (crop.height * scale).round();
  final rec = ui.PictureRecorder();
  ui.Canvas(rec).drawImageRect(img, crop, ui.Rect.fromLTWH(0, 0, ow.toDouble(), oh.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high);
  final pic = await rec.endRecording().toImage(ow, oh);
  final png = await pic.toByteData(format: ui.ImageByteFormat.png);
  await File(path).writeAsBytes(png!.buffer.asUint8List());
}
