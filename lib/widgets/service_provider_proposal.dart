import 'package:flutter/material.dart';

import '../l10n/mobile_strings.dart';
import '../models/service_taxonomy_entry.dart';
import '../services/service_taxonomy_repository.dart';

Future<void> requestProviderService(
    BuildContext context, ServiceTaxonomyRepository catalogue) async {
  final proposal = await showDialog<ServiceTaxonomyProposal>(
      context: context, builder: (_) => _ProposalDialog(catalogue));
  if (proposal == null || !context.mounted) return;
  final s = mobileStrings(context);
  String text;
  try {
    final result = await catalogue.propose(proposal);
    text = switch (result.status) {
      ServiceTaxonomyProposalStatus.pending => s.serviceCataloguePending,
      ServiceTaxonomyProposalStatus.approved => s.serviceCatalogueApproved,
      ServiceTaxonomyProposalStatus.merged => s.serviceCatalogueMerged,
      ServiceTaxonomyProposalStatus.rejected => s.serviceCatalogueRejected,
    };
  } catch (_) {
    text = s.servicesCouldNotSave;
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _ProposalDialog extends StatefulWidget {
  const _ProposalDialog(this.catalogue);
  final ServiceTaxonomyRepository catalogue;

  @override
  State<_ProposalDialog> createState() => _ProposalDialogState();
}

class _ProposalDialogState extends State<_ProposalDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _explanation = TextEditingController();
  final _url = TextEditingController();
  final _code = TextEditingController();
  final _categories = <ServiceTaxonomyEntry>[];
  String? _category, _cursor;
  bool _loading = false, _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final page =
          await widget.catalogue.categories(cursor: more ? _cursor : null);
      if (mounted) {
        setState(() {
          if (!more) _categories.clear();
          _categories.addAll(page.items);
          _cursor = page.nextCursor;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    for (final controller in [_name, _explanation, _url, _code]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    String? optional(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    return AlertDialog(
      scrollable: true,
      title: Text(s.serviceCatalogueProposal),
      content: SizedBox(
          width: 440,
          child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                      controller: _name,
                      maxLength: 120,
                      validator: (v) => (v?.trim().length ?? 0) < 2
                          ? s.servicesServiceName
                          : null,
                      decoration:
                          InputDecoration(labelText: s.servicesServiceName)),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    decoration:
                        InputDecoration(labelText: s.servicesSuggestCategory),
                    items: [
                      for (final item in _categories)
                        DropdownMenuItem(
                            value: item.id,
                            child: Text(
                                item.label(Localizations.localeOf(context)
                                    .languageCode),
                                overflow: TextOverflow.ellipsis))
                    ],
                    validator: (v) =>
                        v == null ? s.servicesSuggestCategory : null,
                    onChanged: (v) => _category = v,
                  ),
                  if (_loading) const LinearProgressIndicator(),
                  if (_error)
                    TextButton(onPressed: _load, child: Text(s.retry)),
                  if (_cursor != null && !_loading)
                    TextButton(
                        onPressed: () => _load(more: true),
                        child: Text(s.servicesMore)),
                  TextFormField(
                      controller: _explanation,
                      maxLength: 1000,
                      decoration:
                          InputDecoration(labelText: s.servicesExplanation)),
                  TextFormField(
                      controller: _url,
                      maxLength: 400,
                      keyboardType: TextInputType.url,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final uri = Uri.tryParse(v.trim());
                        return uri?.scheme == 'https' &&
                                uri!.host.contains('.') &&
                                uri.userInfo.isEmpty
                            ? null
                            : s.servicesSource;
                      },
                      decoration: InputDecoration(labelText: s.servicesSource)),
                  TextFormField(
                      controller: _code,
                      maxLength: 35,
                      decoration: InputDecoration(labelText: s.servicesCode)),
                ],
              ))),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        OutlinedButton(
            onPressed: () {
              if (!_form.currentState!.validate()) return;
              Navigator.pop(
                  context,
                  ServiceTaxonomyProposal(
                      name: _name.text.trim(),
                      categoryId: _category!,
                      explanation: optional(_explanation),
                      sourceUrl: optional(_url),
                      qualificationCode: optional(_code)));
            },
            child: Text(s.serviceCatalogueProposal)),
      ],
    );
  }
}
