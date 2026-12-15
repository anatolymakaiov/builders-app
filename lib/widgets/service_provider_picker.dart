import 'dart:async';
import 'package:flutter/material.dart';

import '../l10n/mobile_strings.dart';
import '../models/service_taxonomy_entry.dart';
import '../services/service_provider_workspace.dart';
import '../services/service_taxonomy_repository.dart';
import '../theme/app_theme.dart' show AppColors;
import 'service_provider_proposal.dart';

class ServiceProviderPicker extends StatefulWidget {
  const ServiceProviderPicker(
      {super.key,
      required this.catalogue,
      required this.basket,
      required this.save});
  final ServiceTaxonomyRepository catalogue;
  final ProviderServiceBasket basket;
  final Future<bool> Function() save;

  @override
  State<ServiceProviderPicker> createState() => _ServiceProviderPickerState();
}

class _ServiceProviderPickerState extends State<ServiceProviderPicker> {
  final _query = TextEditingController();
  final _path = <ServiceTaxonomyEntry>[];
  final _rows = <ServiceTaxonomyEntry>[];
  bool _selected = false, _loading = true, _error = false, _writing = false;
  Timer? _debounce;
  String? _cursor;
  int _sequence = 0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _fetch({bool append = false}) async {
    final run = ++_sequence;
    final cursor = append ? _cursor : null;
    final query = _query.text.trim();
    final parent = _path.lastOrNull;
    setState(() {
      _loading = true;
      _error = false;
      if (!append) {
        _rows.clear();
        _cursor = null;
      }
    });
    try {
      final page = query.length >= 2
          ? await widget.catalogue.search(query, cursor: cursor)
          : parent == null
              ? await widget.catalogue.categories(cursor: cursor)
              : parent.type == ServiceTaxonomyType.category
                  ? await widget.catalogue
                      .subcategories(parent.id, cursor: cursor)
                  : await widget.catalogue.services(parent.id, cursor: cursor);
      if (!mounted || run != _sequence) return;
      setState(() {
        _rows.addAll(page.items);
        _cursor = page.nextCursor;
        _loading = false;
      });
    } catch (_) {
      if (mounted && run == _sequence) {
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  void _searchChanged(String _) {
    _debounce?.cancel();
    _sequence++;
    setState(() {
      _loading = true;
      _rows.clear();
      _cursor = null;
    });
    _debounce = Timer(const Duration(milliseconds: 270), _fetch);
  }

  Future<void> _toggle(SelectedProviderService value) async {
    if (_writing) return;
    final prior = widget.basket.contains(value.id);
    setState(() {
      _writing = true;
      if (prior) {
        widget.basket.remove(value.id);
      } else {
        widget.basket.add(value);
      }
    });
    var saved = false;
    try {
      saved = await widget.save();
    } finally {
      if (!saved) {
        if (prior) {
          widget.basket.add(value);
        } else {
          widget.basket.remove(value.id);
        }
      }
      if (mounted) setState(() => _writing = false);
    }
  }

  Widget _row(Widget child, {bool selected = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: selected ? AppColors.canvas : AppColors.surfaceAlt,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: selected ? AppColors.navy : AppColors.blueprintLine,
              width: selected ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final locale = Localizations.localeOf(context).languageCode;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() => _selected = !_selected),
              icon: Icon(_selected ? Icons.arrow_back : Icons.checklist),
              label: Text(_selected
                  ? s.servicesKeepSelecting
                  : '${s.servicesSelected} (${widget.basket.ids.length})'),
            ),
            if (!_selected)
              OutlinedButton(
                  onPressed: () =>
                      requestProviderService(context, widget.catalogue),
                  child: Text(s.servicesMissing)),
            if (!_selected)
              OutlinedButton(
                  onPressed: () =>
                      showProviderServiceRequests(context, widget.catalogue),
                  child: Text(s.serviceAdminRequests)),
          ]),
      const SizedBox(height: 12),
      if (_selected)
        ...widget.basket.values.map((item) => _row(ListTile(
              key: ValueKey('selected-${item.id}'),
              title: Text(item.name),
              subtitle: item.code == null ? null : Text(item.code!),
              trailing: IconButton(
                onPressed: _writing ? null : () => _toggle(item),
                icon: const Icon(Icons.remove_circle_outline),
                tooltip: s.servicesRemove,
              ),
            ), selected: true))
      else ...[
        TextField(
          controller: _query,
          onChanged: _searchChanged,
          decoration: InputDecoration(
              hintText: s.servicesSearch,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: s.servicesClear,
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _query.clear();
                        _debounce?.cancel();
                        _fetch();
                      },
                    )),
        ),
        if (_path.isNotEmpty && _query.text.trim().length < 2)
          Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                  onPressed: () {
                    _path.removeLast();
                    _fetch();
                  },
                  icon: const Icon(Icons.arrow_back),
                  label: Text(_path.last.label(locale)))),
        if (_loading) const LinearProgressIndicator(),
        if (_error)
          TextButton(
              onPressed: () => _fetch(append: _rows.isNotEmpty),
              child: Text(s.retry)),
        if (!_loading && !_error && _rows.isEmpty) Text(s.servicesNoMatches),
        for (final item in _rows)
          if (item.type == ServiceTaxonomyType.category ||
              item.type == ServiceTaxonomyType.subcategory)
            _row(ListTile(
              key: ValueKey('catalogue-${item.id}'),
              leading: Icon(switch (item.icon) {
                'accounting' => Icons.calculate_outlined,
                'legal' => Icons.gavel_outlined,
                'training' => Icons.school_outlined,
                'construction' => Icons.construction_outlined,
                'business' => Icons.business_center_outlined,
                'safety' => Icons.health_and_safety_outlined,
                'folder' => Icons.folder_outlined,
                _ => Icons.category_outlined,
              }),
              title: Text(item.label(locale)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(widget.basket.count(item.id).toString()),
                const Icon(Icons.chevron_right),
              ]),
              onTap: () {
                _debounce?.cancel();
                _query.clear();
                if (item.type == ServiceTaxonomyType.category) {
                  _path
                    ..clear()
                    ..add(item);
                } else {
                  _path.removeWhere((node) => node.id != item.parentId);
                  _path.add(item);
                }
                _fetch();
              },
            ))
          else
            _row(CheckboxListTile(
              key: ValueKey('catalogue-${item.id}'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              title: Text(item.name),
              subtitle:
                  item.officialCode == null ? null : Text(item.officialCode!),
              value: widget.basket.contains(item.id),
              onChanged: _writing
                  ? null
                  : (_) => _toggle(SelectedProviderService.fromEntry(item)),
            ), selected: widget.basket.contains(item.id)),
        if (_cursor != null && !_loading)
          TextButton(
              onPressed: () => _fetch(append: true),
              child: Text(s.servicesMore)),
      ],
    ]);
  }
}
