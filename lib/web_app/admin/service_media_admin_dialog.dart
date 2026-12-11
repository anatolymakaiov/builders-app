import 'dart:convert';

import 'package:flutter/material.dart';

import '../../l10n/mobile_strings.dart';
import '../../services/service_taxonomy_repository.dart';

class ServiceMediaAdminDialog extends StatefulWidget {
  const ServiceMediaAdminDialog(
      {super.key, required this.providerId, required this.call});
  final String providerId;
  final TaxonomyCall call;

  @override
  State<ServiceMediaAdminDialog> createState() => _MediaAdminState();
}

class _MediaAdminState extends State<ServiceMediaAdminDialog> {
  final _reason = TextEditingController();
  final _checked = <String>{};
  List<Map<String, dynamic>> _items = [];
  bool _busy = false, _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _call(String action,
          [Map<String, dynamic> input = const {}]) =>
      widget.call('manageServiceProviderPhotos',
          {'action': action, 'providerId': widget.providerId, ...input});

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final result = await _call('list');
      if (!mounted) return;
      setState(() {
        _items = (result['items'] as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
        _checked
          ..clear()
          ..addAll(_items
              .where((item) => item['approved'] == true)
              .map((item) => item['id'] as String));
      });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _preview(String id) async {
    final s = mobileStrings(context);
    final image = _call('preview', {'id': id});
    await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(s.serviceAdminPhotos),
              content: SizedBox(
                  width: 500,
                  height: 380,
                  child: FutureBuilder(
                    future: image,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(child: Text(s.servicesPhotoFailed));
                      }
                      final data = snapshot.data;
                      if (data == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return Image.memory(
                          base64Decode(data['jpegBase64'] as String),
                          fit: BoxFit.contain,
                          semanticLabel: s.serviceAdminPhotos);
                    },
                  )),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(s.close))
              ],
            ));
  }

  Future<void> _save() async {
    final reason = _reason.text.trim();
    if (reason.isEmpty) return;
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      await _call('publish', {'ids': _checked.toList(), 'reason': reason});
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return AlertDialog(
        scrollable: true,
        title: Text(s.serviceAdminPhotos),
        content: SizedBox(
            width: 430,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (_busy) const LinearProgressIndicator(),
              if (_error) Text(s.servicesPhotoFailed),
              if (!_busy && _items.isEmpty) Text(s.serviceAdminEmpty),
              for (final (index, row) in _items.indexed)
                Row(children: [
                  Expanded(
                      child: CheckboxListTile(
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(switch (row['kind']) {
                            'logo' => s.servicesLogo,
                            'cover' => s.servicesCover,
                            _ => '${s.servicesGallery} ${index + 1}'
                          }),
                          value: _checked.contains(row['id']),
                          onChanged: _busy
                              ? null
                              : (checked) => setState(() {
                                    final id = row['id'] as String;
                                    if (checked == true) {
                                      _checked.add(id);
                                    } else {
                                      _checked.remove(id);
                                    }
                                  }))),
                  IconButton(
                      tooltip: s.serviceAdminPhotos,
                      onPressed:
                          _busy ? null : () => _preview(row['id'] as String),
                      icon: const Icon(Icons.visibility_outlined)),
                ]),
              TextField(
                  controller: _reason,
                  maxLength: 300,
                  onChanged: (_) => setState(() {}),
                  decoration:
                      InputDecoration(labelText: s.serviceReviewReason)),
            ])),
        actions: [
          TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: Text(s.close)),
          FilledButton(
              onPressed: _busy || _reason.text.trim().isEmpty ? null : _save,
              child: Text(s.serviceAdminPublishMedia))
        ]);
  }
}
