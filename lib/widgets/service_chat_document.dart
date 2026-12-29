import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:pdfrx/pdfrx.dart';

import '../l10n/mobile_strings.dart';
import 'service_chat_document_native.dart'
    if (dart.library.js_interop) 'service_chat_document_web.dart';

String documentMime(String name, Uint8List bytes) {
  final ext = name.toLowerCase().split('.').last;
  if (ext == 'pdf' &&
      bytes.length >= 5 &&
      String.fromCharCodes(bytes.take(5)) == '%PDF-')
    return 'application/pdf';
  return const {
        'doc': 'application/msword',
        'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'xls': 'application/vnd.ms-excel',
        'xlsx':
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'txt': 'text/plain',
        'csv': 'text/csv',
        'mp4': 'video/mp4',
        'mp3': 'audio/mpeg',
        'm4a': 'audio/mp4',
        'mov': 'video/quicktime',
        'heic': 'image/heic',
        'heif': 'image/heif',
      }[ext] ??
      'application/octet-stream';
}

Future<void> saveChatFile(Uint8List bytes, String name, String mime) =>
    presentDocument(bytes, name, mime, false);

Future<void> showChatDocument(
  BuildContext context,
  Uint8List bytes,
  String fileName,
) async {
  final s = mobileStrings(context);
  final name = fileName
      .split(RegExp(r'[/\\]'))
      .last
      .replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_');
  if (name.isEmpty || name.startsWith('.') || bytes.isEmpty)
    throw const FormatException();
  final mime = documentMime(name, bytes);
  Future<void> run(bool preview) async {
    try {
      await presentDocument(bytes, name, mime, preview);
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.serviceChatError)));
    }
  }

  Future<void> share() async {
    try {
      await const MethodChannel('stroyka/document').invokeMethod<void>(
        'share',
        {'bytes': bytes, 'name': name, 'mime': mime},
      );
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.serviceChatError)));
    }
  }

  final shareLabel =
      const {
        'ru': 'Поделиться',
        'uk': 'Поділитися',
        'pl': 'Udostępnij',
      }[Localizations.localeOf(context).languageCode] ??
      'Share';
  if (mime == 'application/pdf') {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(
            title: Text(name, overflow: TextOverflow.ellipsis),
            actions: [
              if (!kIsWeb)
                IconButton(
                  onPressed: share,
                  tooltip: shareLabel,
                  icon: const Icon(Icons.share_outlined),
                ),
              IconButton(
                onPressed: () => run(false),
                tooltip: s.save,
                icon: const Icon(Icons.download_outlined),
              ),
            ],
          ),
          body: PdfViewer.data(
            bytes,
            sourceName: name,
            params: PdfViewerParams(
              linkHandlerParams: PdfLinkHandlerParams(onLinkTap: (_) {}),
            ),
          ),
        ),
      ),
    );
    return;
  }
  final action = await showModalBottomSheet<bool>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text(name)),
          if (!kIsWeb)
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: Text(shareLabel),
              onTap: () {
                Navigator.pop(ctx);
                share();
              },
            ),
          if (!kIsWeb || mime != 'application/octet-stream')
            ListTile(
              leading: const Icon(Icons.open_in_new),
              title: Text(s.open),
              onTap: () => Navigator.pop(ctx, true),
            ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: Text(s.save),
            onTap: () => Navigator.pop(ctx, false),
          ),
        ],
      ),
    ),
  );
  if (action != null && context.mounted) await run(action);
}
