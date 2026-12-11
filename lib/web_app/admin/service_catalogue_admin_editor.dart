import 'package:flutter/material.dart';

import '../../l10n/mobile_strings.dart';

class ServiceCatalogueAdminEditor extends StatefulWidget {
  const ServiceCatalogueAdminEditor(
      {super.key, required this.entry, required this.create});

  final Map<String, dynamic> entry;
  final bool create;

  @override
  State<ServiceCatalogueAdminEditor> createState() => _CatalogueEditorState();
}

class _CatalogueEditorState extends State<ServiceCatalogueAdminEditor> {
  final _form = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{};
  late String _type = widget.entry['type'] as String? ?? 'service';
  late String _icon = widget.entry['icon'] as String? ?? '';
  late String _policy = widget.entry['policy'] as String? ?? '';
  late bool _active = widget.entry['active'] != false;
  bool get _heading => ['category', 'subcategory'].contains(_type);

  TextEditingController _controller(String key) => _fields.putIfAbsent(key, () {
        final entry = widget.entry;
        final value = switch (key) {
          'aliases' => (entry[key] as List?)?.join('\n'),
          'displayOrder' => entry[key] ?? 100,
          'ru' || 'uk' || 'pl' => (entry['labels'] as Map?)?[key],
          _ => entry[key],
        };
        return TextEditingController(text: value?.toString() ?? '');
      });

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _value(String key) => _controller(key).text.trim();

  void _save() {
    if (!_form.currentState!.validate()) return;
    final id = _value('id');
    final name = _value('name');
    final replacement = _heading ? '' : _value('replacementId');
    Navigator.of(context).pop(<String, dynamic>{
      'id': id,
      'type': _type,
      'name': name,
      'active': _active && replacement.isEmpty,
      'displayOrder': int.parse(_value('displayOrder')),
      'rootId': _type == 'category' ? id : _value('rootId'),
      'parentId': _type == 'category' ? null : _value('parentId'),
      'aliases': _value('aliases')
          .split('\n')
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toList(),
      if (_heading) ...{
        'labels': {
          'en': name,
          for (final locale in ['ru', 'uk', 'pl']) locale: _value(locale)
        },
        if (_icon.isNotEmpty) 'icon': _icon,
      } else ...{
        if (_policy.isNotEmpty) 'policy': _policy,
        if (replacement.isNotEmpty) 'replacementId': replacement,
        for (final field in [
          'officialCode',
          'codeSystem',
          'level',
          'awardingOrganisation',
          'sourceUrl',
          'lastChecked'
        ])
          if (_value(field).isNotEmpty) field: _value(field),
      },
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    Widget field(String key, String label,
            {bool required = false,
            bool readOnly = false,
            int lines = 1,
            int max = 200}) =>
        TextFormField(
            controller: _controller(key),
            readOnly: readOnly,
            maxLength: max,
            maxLines: lines,
            decoration: InputDecoration(labelText: label, counterText: ''),
            validator: (input) {
              final value = input?.trim() ?? '';
              if (required && value.isEmpty) return label;
              if (key == 'displayOrder' &&
                  !RegExp(r'^\d{1,6}$').hasMatch(value)) {
                return label;
              }
              return null;
            });
    Widget select(String label, String value, Map<String, String> options,
            ValueChanged<String?>? change) =>
        DropdownButtonFormField<String>(
            initialValue: value,
            isExpanded: true,
            decoration: InputDecoration(labelText: label),
            onChanged: change,
            items: [
              for (final entry in options.entries)
                DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value, overflow: TextOverflow.ellipsis))
            ]);
    final types = _heading
        ? {
            'category': s.serviceAdminCategory,
            'subcategory': s.serviceAdminSubcategory
          }
        : {
            'service': s.servicesServiceName,
            'course': s.serviceAdminCourse,
            'qualification': s.serviceAdminQualification,
            'assessment': s.serviceAdminAssessment,
            'test': s.serviceAdminTest,
            'card_application_assistance': s.serviceAdminCardApplication,
            'card_renewal_assistance': s.serviceAdminCardRenewal,
            'administrative_support': s.serviceAdminAdministrative,
          };
    return AlertDialog(
        scrollable: true,
        title:
            Text(_heading ? s.serviceAdminCategories : s.serviceAdminCatalogue),
        content: SizedBox(
            width: 520,
            child: Form(
                key: _form,
                child: Column(
                    spacing: 10,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      select(
                          s.serviceAdminType,
                          _type,
                          types,
                          widget.create && !_heading
                              ? (value) => setState(() => _type = value!)
                              : null),
                      field('id', s.serviceAdminRecordId,
                          required: true, readOnly: !widget.create, max: 64),
                      field('name', s.servicesServiceName, required: true),
                      if (_type != 'category') ...[
                        field('rootId', s.serviceAdminRoot,
                            required: true, readOnly: !widget.create, max: 64),
                        field('parentId', s.serviceAdminParent,
                            required: true, max: 64),
                      ],
                      field('displayOrder', s.serviceAdminOrder,
                          required: true, max: 6),
                      field('aliases', s.serviceAdminAliases,
                          lines: 3, max: 1000),
                      if (_heading) ...[
                        for (final (locale, label) in [
                          ('ru', 'Русский'),
                          ('uk', 'Українська'),
                          ('pl', 'Polski')
                        ])
                          field(locale, label, required: true, max: 100),
                        select(
                            s.serviceAdminIcon,
                            _icon,
                            {
                              '': s.serviceAdminCategory,
                              'folder': s.serviceAdminFolder,
                              'accounting': s.serviceAdminAccounting,
                              'legal': s.serviceAdminLegal,
                              'training': s.serviceAdminTraining,
                              'business': s.serviceAdminBusiness,
                              'safety': s.serviceAdminSafety,
                              'construction': s.serviceAdminConstruction,
                            },
                            (value) => setState(() => _icon = value!)),
                      ] else ...[
                        field('officialCode', s.servicesCode, max: 35),
                        field('codeSystem', s.serviceAdminCodeSystem, max: 64),
                        field('level', s.serviceAdminLevel, max: 35),
                        field('awardingOrganisation', s.serviceAdminAwarder,
                            max: 120),
                        field('sourceUrl', s.servicesSource, max: 800),
                        field('lastChecked', s.serviceAdminChecked, max: 10),
                        select(
                            s.serviceAdminPolicy,
                            _policy,
                            {
                              '': s.serviceAdminInactive,
                              'activity_dependent':
                                  s.serviceAdminActivityDependent,
                              'administrative_only':
                                  s.serviceAdminAdministrative,
                              'authorisation_required': s.serviceAdminRequired
                            },
                            (value) => setState(() => _policy = value!)),
                        if (!widget.create)
                          field('replacementId', s.serviceAdminReplacement,
                              max: 64),
                      ],
                      SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _active,
                          title: Text(s.serviceAdminActive),
                          onChanged: (value) =>
                              setState(() => _active = value)),
                    ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(s.cancel)),
          FilledButton(onPressed: _save, child: Text(s.save))
        ]);
  }
}
