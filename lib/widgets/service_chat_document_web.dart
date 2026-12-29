import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<void> presentDocument(
  Uint8List data,
  String name,
  String mime,
  bool preview,
) async {
  final url = web.URL.createObjectURL(
    web.Blob(<JSAny>[data.toJS].toJS, web.BlobPropertyBag(type: mime)),
  );
  final a = web.HTMLAnchorElement()
    ..href = url
    ..rel = 'noopener noreferrer';
  if (preview) {
    a.target = '_blank';
  } else {
    a.download = name;
  }
  web.document.body?.appendChild(a);
  a.click();
  a.remove();
  Future.delayed(
    const Duration(minutes: 1),
    () => web.URL.revokeObjectURL(url),
  );
}
