// Speichert eine erzeugte Datei (PDF, CSV, JSON) auf dem Gerät. Handy: Teilen-
// Menü („In Dateien sichern“, Mail …), Computer: normaler Download.

export 'file_saver_stub.dart' if (dart.library.js_interop) 'file_saver_web.dart';
export 'save_result.dart';
