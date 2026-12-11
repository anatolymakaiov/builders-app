import 'package:flutter/material.dart';

import '../l10n/mobile_strings.dart';
import '../models/service_taxonomy_entry.dart';
import '../services/service_taxonomy_repository.dart';

Future<void> showProviderServiceRequests(
        BuildContext context, ServiceTaxonomyRepository catalogue) =>
    showDialog<void>(context: context, builder: (_) => _OwnRequests(catalogue));

class _OwnRequests extends StatefulWidget {
  const _OwnRequests(this.catalogue);
  final ServiceTaxonomyRepository catalogue;

  @override
  State<_OwnRequests> createState() => _OwnRequestsState();
}

class _OwnRequestsState extends State<_OwnRequests> {
  List<Map<String, dynamic>> _items = [];
  String? _cursor;
  bool _busy = false, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false, String? id, String? reply}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      if (id != null) await widget.catalogue.ownProposals(id: id, reply: reply);
      final page =
          await widget.catalogue.ownProposals(cursor: more ? _cursor : null);
      if (!mounted) return;
      setState(() {
        _items = [
          if (more) ..._items,
          for (final item in page['items'] as List)
            Map<String, dynamic>.from(item as Map)
        ];
        _cursor = page['nextCursor'] as String?;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reply(String id) async {
    final s = mobileStrings(context);
    final controller = TextEditingController();
    final reply = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(s.serviceAdminClarification),
              content: TextField(
                  controller: controller,
                  maxLength: 1000,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: s.serviceAdminReply)),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(s.cancel)),
                FilledButton(
                    onPressed: () {
                      final value = controller.text.trim();
                      if (value.isNotEmpty) Navigator.pop(context, value);
                    },
                    child: Text(s.save))
              ],
            ));
    if (mounted && reply != null) await _load(id: id, reply: reply);
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return AlertDialog(
      scrollable: true,
      title: Text(s.serviceAdminRequests),
      content: SizedBox(
          width: 480,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_busy) const LinearProgressIndicator(),
            if (_failed) TextButton(onPressed: _load, child: Text(s.retry)),
            if (!_busy && !_failed && _items.isEmpty) Text(s.servicesNoMatches),
            for (final row in _items)
              ListTile(
                title: Text(row['name'] as String? ?? ''),
                subtitle: Text([
                  switch (row['status']) {
                    'approved' => s.serviceAdminApproved,
                    'merged' => s.serviceAdminMerged,
                    'rejected' => s.serviceReviewReject,
                    'clarification' => s.serviceAdminClarification,
                    _ => s.serviceAdminPending,
                  },
                  if (row['note'] case final String note) note
                ].join('\n')),
                onTap: !_busy && row['status'] == 'clarification'
                    ? () => _reply(row['id'] as String)
                    : null,
                trailing: row['status'] == 'clarification'
                    ? const Icon(Icons.reply)
                    : null,
              ),
            if (_cursor != null && !_busy)
              TextButton(
                  onPressed: () => _load(more: true),
                  child: Text(s.servicesMore)),
          ])),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(s.close))
      ],
    );
  }
}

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
      ServiceTaxonomyProposalStatus.clarification =>
        s.serviceAdminClarification,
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
