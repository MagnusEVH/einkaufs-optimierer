import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'save_result.dart';

Future<SaveResult> saveFile(Uint8List bytes, String name, String mime) async {
  final parts = <web.BlobPart>[bytes.toJS].toJS;
  if (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android) {
    try {
      final data = web.ShareData(files: [web.File(parts, name, web.FilePropertyBag(type: mime))].toJS);
      if (web.window.navigator.canShare(data)) {
        await web.window.navigator.share(data).toDart;
        return SaveResult.done;
      }
    } catch (e) {
      final text = e.toString();
      if (text.contains('AbortError')) return SaveResult.cancelled;
      if (text.contains('NotAllowedError')) return SaveResult.needsTap;
      debugPrint('[saveFile] Teilen nicht möglich, lade herunter: $e');
    }
  }
  final url = web.URL.createObjectURL(web.Blob(parts, web.BlobPropertyBag(type: mime)));
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  web.document.body!.append(a);
  a.click();
  a.remove();
  // Erst später freigeben: Safari liest die Adresse nach dem Klick
  Future<void>.delayed(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return SaveResult.done;
}
