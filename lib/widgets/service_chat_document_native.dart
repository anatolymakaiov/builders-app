import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

Future<void> presentDocument(
  Uint8List data,
  String name,
  String mime,
  bool preview,
) async {
  if (!preview) {
    await FilePicker.platform.saveFile(fileName: name, bytes: data);
    return;
  }
  await const MethodChannel(
    'stroyka/document',
  ).invokeMethod<void>('preview', {'bytes': data, 'name': name, 'mime': mime});
}
