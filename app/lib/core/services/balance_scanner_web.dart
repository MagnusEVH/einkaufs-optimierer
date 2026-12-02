// Brücke zu web/konto/scan.js (window.eoScanBalance, window.eoScanList).

import 'dart:js_interop';

@JS('eoScanBalance')
external JSPromise<JSString?> _eoScanBalance(JSString imageUrl, JSString kind);

@JS('eoScanList')
external JSPromise<JSString> _eoScanList(JSString imageUrl);

const bool isSupported = true;

Future<String?> scanImage(String imageUrl, String kind) async {
  final result = await _eoScanBalance(imageUrl.toJS, kind.toJS).toDart;
  return result?.toDart;
}

Future<String> scanListImage(String imageUrl) async {
  final result = await _eoScanList(imageUrl.toJS).toDart;
  return result.toDart;
}
