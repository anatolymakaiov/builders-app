import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as image;
import 'package:pdfrx/pdfrx.dart';

import '../l10n/generated/app_localizations.dart';
import '../l10n/mobile_strings.dart';

Map<String, String> documentKinds(AppLocalizations s) => {
  'qualification': s.qualifications,
  'membership': s.servicesMembership,
  'registration': s.servicesRegistrationAuthority,
  'licence': s.servicesLicenceNumber,
  'certificate': s.certificates,
  'training': s.servicesTraining,
  'other': s.servicesOther,
};

class ServiceProviderDocuments extends StatefulWidget {
  const ServiceProviderDocuments({
    super.key,
    required this.providerId,
    this.moderator = false,
  });
  final String providerId;
  final bool moderator;

  @override
  State<ServiceProviderDocuments> createState() => _DocumentsState();
}

class _DocumentsState extends State<ServiceProviderDocuments> {
  late final String? _actor = FirebaseAuth.instance.currentUser?.uid;
  List<Map<String, dynamic>> _items = [];
  bool _busy = true, _failed = false;

  Future<Map<String, dynamic>> _call(
    String action, [
    Map<String, dynamic> data = const {},
  ]) async {
    if (_actor == null || FirebaseAuth.instance.currentUser?.uid != _actor) {
      throw StateError('Account changed');
    }
    final result = await FirebaseFunctions.instance
        .httpsCallable('manageServiceProviderDocuments')
        .call<dynamic>({
          'action': action,
          'providerId': widget.providerId,
          ...data,
        });
    if (FirebaseAuth.instance.currentUser?.uid != _actor) {
      throw StateError('Account changed');
    }
    return Map<String, dynamic>.from(result.data as Map);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([Future<void> Function()? operation]) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await operation?.call();
      final data = await _call('list');
      if (mounted) {
        setState(
          () => _items = (data['items'] as List)
              .map((x) => Map<String, dynamic>.from(x as Map))
              .toList(),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _preview(Map<String, dynamic> item) async {
    final s = mobileStrings(context);
    final data = _call('read', {'id': item['id']});
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: SizedBox(
          width: 720,
          height: 600,
          child: Column(
            children: [
              ListTile(
                title: Text('${item['name']}'),
                trailing: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                  tooltip: s.close,
                ),
              ),
              Expanded(
                child: FutureBuilder(
                  future: data,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(child: Text(s.servicesDocumentError));
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final result = snapshot.data!;
                    final bytes = base64Decode(result['bytes'] as String);
                    return result['mime'] == 'application/pdf'
                        ? PdfViewer.data(
                            bytes,
                            sourceName: '${item['name']}',
                            params: PdfViewerParams(
                              linkHandlerParams: PdfLinkHandlerParams(
                                onLinkTap: (_) {},
                                enableAutoLinkDetection: false,
                              ),
                            ),
                          )
                        : InteractiveViewer(child: Image.memory(bytes));
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _edit([Map<String, dynamic>? item]) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _DocumentEditor(
        item: item,
        save: (data) async {
          await _call('save', data);
        },
      ),
    );
    if (result == true && mounted) await _load();
  }

  Future<void> _remove(Map<String, dynamic> item) async {
    final s = mobileStrings(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.delete),
        content: Text('${item['name']}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (yes == true) {
      await _load(() async {
        await _call('remove', {'id': item['id'], 'revision': item['revision']});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        if (!widget.moderator) ...[
          Text(s.servicesPrivateDocuments),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _edit,
              icon: const Icon(Icons.attach_file),
              label: Text(s.servicesAddDocument),
            ),
          ),
        ],
        if (_busy) const LinearProgressIndicator(),
        if (_failed)
          Row(
            children: [
              Expanded(child: Text(s.servicesDocumentError)),
              TextButton(onPressed: _busy ? null : _load, child: Text(s.retry)),
            ],
          ),
        for (final item in _items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              item['mime'] == 'application/pdf'
                  ? Icons.picture_as_pdf_outlined
                  : Icons.description_outlined,
            ),
            onTap: _busy ? null : () => _preview(item),
            title: Text('${item['name']}'),
            subtitle: Text(
              [
                documentKinds(s)[item['kind']] ?? '',
                if ((item['issuer'] ?? '') != '') item['issuer'],
                switch (item['status']) {
                  'published' => s.servicesDocumentPublished,
                  'pending' => s.servicesDocumentPending,
                  'rejected' => s.servicesDocumentRejected,
                  _ => s.servicesDocumentPrivate,
                },
              ].join(' · '),
            ),
            trailing: PopupMenuButton<String>(
              enabled: !_busy,
              onSelected: (action) async {
                switch (action) {
                  case 'preview':
                    await _preview(item);
                    break;
                  case 'edit':
                    await _edit(item);
                    break;
                  case 'remove':
                    await _remove(item);
                    break;
                  default:
                    await _load(() async {
                      await _call('moderate', {
                        'id': item['id'],
                        'revision': item['revision'],
                        'status': action,
                      });
                    });
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'preview',
                  child: Text(s.servicesDocumentPreview),
                ),
                if (!widget.moderator) ...[
                  PopupMenuItem(value: 'edit', child: Text(s.edit)),
                  PopupMenuItem(value: 'remove', child: Text(s.delete)),
                ],
                if (widget.moderator && item['publish'] == true) ...[
                  PopupMenuItem(
                    value: 'published',
                    child: Text(s.servicesDocumentApprove),
                  ),
                  PopupMenuItem(
                    value: 'rejected',
                    child: Text(s.servicesDocumentReject),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _DocumentEditor extends StatefulWidget {
  const _DocumentEditor({required this.item, required this.save});
  final Map<String, dynamic>? item;
  final Future<void> Function(Map<String, dynamic>) save;
  @override
  State<_DocumentEditor> createState() => _EditorState();
}

class _EditorState extends State<_DocumentEditor> {
  late final _fields = {
    for (final key in ['name', 'issuer', 'number', 'issued', 'expires'])
      key: TextEditingController(text: widget.item?[key]?.toString() ?? ''),
  };
  late String _kind = widget.item?['kind'] as String? ?? 'certificate';
  late bool _publish = widget.item?['publish'] == true;
  Uint8List? _bytes;
  String? _mime, _filename;
  bool _busy = false, _failed = false;
  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'pdf',
          'jpg',
          'jpeg',
          'png',
          'webp',
          'heic',
          'heif',
        ],
        withData: true,
      );
      if (!mounted || result == null) return;
      final file = result.files.single;
      final raw = file.bytes;
      if (raw == null || raw.length > 12 * 1024 * 1024) {
        throw StateError('file');
      }
      final pdf = file.extension?.toLowerCase() == 'pdf';
      Uint8List bytes = raw;
      if (!pdf) {
        var decoded = image.decodeImage(raw);
        if (decoded == null) {
          final codec = await ui.instantiateImageCodec(
            raw,
            targetWidth: 2000,
            allowUpscaling: false,
          );
          try {
            final frame = await codec.getNextFrame();
            try {
              final png = await frame.image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              if (png != null) {
                decoded = image.decodePng(png.buffer.asUint8List());
              }
            } finally {
              frame.image.dispose();
            }
          } finally {
            codec.dispose();
          }
        }
        if (decoded == null) throw StateError('image');
        final resized = decoded.width > 2400 || decoded.height > 2400
            ? image.copyResize(
                decoded,
                width: decoded.width >= decoded.height ? 2400 : null,
                height: decoded.height > decoded.width ? 2400 : null,
              )
            : decoded;
        bytes = Uint8List.fromList(image.encodeJpg(resized, quality: 85));
      }
      if (bytes.length > 3 * 1024 * 1024) throw StateError('file');
      setState(() {
        _bytes = bytes;
        _mime = pdf ? 'application/pdf' : 'image/jpeg';
        _filename = file.name;
        _failed = false;
        if (_fields['name']!.text.isEmpty) {
          _fields['name']!.text = file.name.split('.').first;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _date(String key) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_fields[key]!.text) ?? DateTime.now(),
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) {
      setState(
        () => _fields[key]!.text = selected.toIso8601String().substring(0, 10),
      );
    }
  }

  Future<void> _save() async {
    if (_fields['name']!.text.trim().isEmpty ||
        (widget.item == null && _bytes == null)) {
      setState(() => _failed = true);
      return;
    }
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.save({
        if (widget.item != null) 'id': widget.item!['id'],
        if (widget.item != null) 'revision': widget.item!['revision'],
        'kind': _kind,
        'publish': _publish,
        for (final e in _fields.entries) e.key: e.value.text.trim(),
        if (_bytes != null) 'bytes': base64Encode(_bytes!),
        if (_bytes != null) 'mime': _mime,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return AlertDialog(
      title: Text(s.servicesAddDocument),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _kind,
                isExpanded: true,
                items: [
                  for (final e in documentKinds(s).entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: _busy ? null : (v) => setState(() => _kind = v!),
              ),
              for (final e in {
                'name': s.servicesDocumentName,
                'issuer': s.servicesDocumentIssuer,
                'number': s.servicesDocumentNumber,
              }.entries)
                TextField(
                  controller: _fields[e.key],
                  maxLength: e.key == 'number' ? 100 : 120,
                  enabled: !_busy,
                  decoration: InputDecoration(labelText: e.value),
                ),
              for (final e in {
                'issued': s.servicesDocumentIssued,
                'expires': s.servicesDocumentExpires,
              }.entries)
                TextField(
                  controller: _fields[e.key],
                  readOnly: true,
                  onTap: _busy ? null : () => _date(e.key),
                  decoration: InputDecoration(
                    labelText: e.value,
                    suffixIcon: IconButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _fields[e.key]!.clear()),
                      icon: const Icon(Icons.clear),
                    ),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.attach_file),
                label: Text(_filename ?? s.servicesDocumentFile),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _publish,
                onChanged: _busy ? null : (v) => setState(() => _publish = v),
                title: Text(s.servicesDocumentPublishSummary),
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_failed) Text(s.servicesDocumentError),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(onPressed: _busy ? null : _save, child: Text(s.save)),
      ],
    );
  }
}
