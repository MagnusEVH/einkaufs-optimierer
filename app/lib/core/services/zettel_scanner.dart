// app/lib/core/services/zettel_scanner.dart
//
// Zettel-Foto → Text: Texterkennung im Browser (web/konto/scan.js,
// tesseract.js). Liest gedruckte Listen gut, Handschrift schlecht – dafür
// bleibt iPhone Live Text. Das Foto verlässt das Gerät nicht.

import 'balance_scanner_stub.dart' if (dart.library.js_interop) 'balance_scanner_web.dart' as impl;

class ZettelScanner {
  ZettelScanner._();

  static bool get isSupported => impl.isSupported;

  /// Erkannter Text, eine Zeile pro Listenzeile. Leer, wenn nichts lesbar ist.
  static Future<String> scan(String imageUrl) => impl.scanListImage(imageUrl);
}
