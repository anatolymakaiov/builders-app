import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../../l10n/mobile_strings.dart';
import '../../services/service_taxonomy_repository.dart';
import '../../widgets/service_review_views.dart';
import '../../widgets/service_provider_documents.dart';
import 'service_billing_admin_panel.dart';
import 'service_catalogue_admin_editor.dart';
import 'service_media_admin_dialog.dart';

enum _Tab {
  overview,
  providers,
  categories,
  catalogue,
  requests,
  reviews,
  plans,
  subscriptions,
  featured,
  reports,
}

Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};
String _str(Map row, String key) => row[key]?.toString() ?? '';
List<Map<String, dynamic>> _rows(Object? value) =>
    value is List ? value.map(_map).toList() : [];

class ServiceManagementPage extends StatefulWidget {
  const ServiceManagementPage({super.key, this.call});
  final TaxonomyCall? call;

  @override
  State<ServiceManagementPage> createState() => _ServiceManagementState();
}

class _ServiceManagementState extends State<ServiceManagementPage> {
  final _search = TextEditingController();
  final _parents = <Map<String, dynamic>>[];
  _Tab _tab = _Tab.overview;
  String _state = '', _query = '';
  String? _cursor;
  bool _loading = false, _error = false, _writing = false;
  int _epoch = 0;
  List<Map<String, dynamic>> _items = [];
  Map<String, dynamic> _totals = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, dynamic> data,
  ) async {
    if (widget.call case final call?) return call(name, data);
    return _map(
      (await FirebaseFunctions.instance.httpsCallable(name).call<dynamic>(data))
          .data,
    );
  }

  bool get _catalogue => _tab == _Tab.categories || _tab == _Tab.catalogue;

  void _select(_Tab tab) {
    if (_tab == tab || _writing) return;
    setState(() {
      _tab = tab;
      _state = switch (tab) {
        _Tab.requests || _Tab.reports => 'pending',
        _ => '',
      };
      _reset();
    });
    _load();
  }

  void _reset() {
    _parents.clear();
    _search.clear();
    _query = '';
    _items = [];
    _cursor = null;
  }

  Future<void> _load({bool more = false}) async {
    final epoch = ++_epoch;
    final tab = _tab;
    if (tab == _Tab.reviews) {
      setState(() {
        _loading = false;
        _error = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final data = await (_catalogue
          ? _call('browseServiceTaxonomy', {
              'includeInactive': true,
              if (_query.isNotEmpty)
                'query': _query
              else if (_parents.isNotEmpty)
                'parentId': _parents.last['id'],
              if (more) 'cursor': _cursor,
            })
          : _call('readServiceManagement', {
              'view': tab.name,
              if (_state.isNotEmpty) 'state': _state,
              if (_query.isNotEmpty) 'query': _query,
              if (more) 'cursor': _cursor,
            }));
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _totals = _map(data['totals']);
        _items = [if (more) ..._items, ..._rows(data['items'])];
        _cursor = data['nextCursor'] as String?;
      });
    } catch (_) {
      if (mounted && epoch == _epoch) setState(() => _error = true);
    } finally {
      if (mounted && epoch == _epoch) setState(() => _loading = false);
    }
  }

  Future<void> _write(String name, Map<String, dynamic> data) async {
    if (_writing) return;
    final s = mobileStrings(context);
    setState(() => _writing = true);
    try {
      await _call(name, data);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.save)));
      await _load();
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      final label = switch (error.code) {
        'already-exists' => s.serviceAdminMerge,
        'aborted' => s.servicesDraftConflict,
        _ => s.servicesCouldNotSave,
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(label)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.servicesCouldNotSave)));
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<Map<String, String>?> _ask(String title, Map<String, String> fields) =>
      showDialog<Map<String, String>>(
        context: context,
        builder: (_) => _ActionInput(title: title, fields: fields),
      );

  Future<void> _edit(
    Map<String, dynamic> item, {
    bool create = false,
    String? requestId,
  }) async {
    final entry = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => ServiceCatalogueAdminEditor(entry: item, create: create),
    );
    if (!mounted || entry == null) return;
    await (requestId == null
        ? _write('putServiceTaxonomyEntry', {
            'entry': entry,
            'createOnly': create,
          })
        : _write('reviewServiceTaxonomyProposal', {
            'requestId': requestId,
            'status': 'approved',
            'entry': entry,
          }));
  }

  Future<void> _action(Map row, String action, String title) async {
    final s = mobileStrings(context);
    final fields = await _ask(title, {
      'reason': s.serviceReviewReason,
      if (['authorizeService', 'revokeService'].contains(action))
        'serviceId': s.serviceAdminRecordId,
      if (action == 'authorizeService') 'date': s.serviceBillingEndDate,
    });
    if (fields == null || !mounted) return;
    final dateText = fields.remove('date');
    final end = dateText == null
        ? null
        : DateTime.tryParse('${dateText}T00:00:00Z');
    await _write('updateServiceManagement', {
      ...fields,
      'action': action,
      'id': row['id'],
      if (['publish', 'requestChanges'].contains(action))
        'revision': row['revision'],
      if (end != null && end.toIso8601String().startsWith('${dateText}T'))
        'endsAt': end.millisecondsSinceEpoch,
    });
  }

  String _date(Object? millis) => millis is num
      ? MaterialLocalizations.of(context).formatMediumDate(
          DateTime.fromMillisecondsSinceEpoch(millis.toInt(), isUtc: true),
        )
      : '';

  String _label(String status) {
    final s = mobileStrings(context);
    return switch (status) {
      'pending' => s.serviceAdminPending,
      'changes_requested' => s.servicesPublicationChanges,
      'draft' => s.serviceAdminDraft,
      'published' => s.servicesPublished,
      'suspended' || 'listingHold' => s.serviceBillingSuspended,
      'approved' => s.serviceAdminApproved,
      'merged' => s.serviceAdminMerged,
      'rejected' => s.serviceCatalogueRejected,
      'clarification' => s.serviceAdminClarification,
      'resolved' => s.serviceAdminResolved,
      'dismissed' => s.serviceAdminDismissed,
      'active' => s.serviceAdminActive,
      'inactive' => s.serviceAdminInactive,
      'failed' => s.serviceBillingFailed,
      'expired' => s.serviceBillingExpired,
      'cancelled' => s.serviceBillingCancelled,
      'past_due' => s.serviceBillingPastDue,
      _ => s.serviceAdminAll,
    };
  }

  String _plan(String plan) {
    final s = mobileStrings(context);
    return switch (plan) {
      'basic' => s.serviceBillingBasic,
      'professional' => s.serviceBillingProfessional,
      'featured' => s.serviceBillingFeatured,
      _ => s.serviceBillingNone,
    };
  }

  Widget _card(String title, List<String> lines, List<Widget> actions) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 5,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              for (final line in lines.where((line) => line.isNotEmpty))
                SelectableText(line),
              if (actions.isNotEmpty)
                Wrap(spacing: 8, runSpacing: 4, children: actions),
            ],
          ),
        ),
      );

  Widget _button(IconData icon, String label, VoidCallback run) =>
      OutlinedButton.icon(
        onPressed: _writing || _loading ? null : run,
        icon: Icon(icon),
        label: Text(label),
      );

  Widget _provider(Map<String, dynamic> row) {
    final s = mobileStrings(context);
    final id = _str(row, 'id');
    final profile = _map(row['profile']);
    final contacts = _map(profile['contacts']);
    final services = _rows(row['selected']);
    final approvals = _map(row['authorized']);
    final held = row['suspended'] == true;
    final sponsoredHeld = row['sponsoredSuspended'] == true;
    return _card(
      _str(row, 'name').isEmpty ? id : _str(row, 'name'),
      [
        id,
        '${_label(_str(row, 'status'))} · ${_plan(_str(row, 'plan'))}',
        if (row['sponsored'] == true) s.servicesDirectorySponsored,
        if (held) s.serviceBillingSuspended,
        row['eligible'] == true
            ? s.serviceAdminEligible
            : s.serviceAdminNotEligible,
        _date(row['expiresAt']),
        if (_str(row, 'moderatorNote').isNotEmpty) _str(row, 'moderatorNote'),
        _str(profile, 'bio'),
        _str(_map(profile['location']), 'townCity'),
        ...contacts.values.whereType<String>(),
        if (services.isNotEmpty)
          '${s.servicesSelected}: ${services.map((item) => _str(item, 'name')).join(', ')}',
        for (final entry in approvals.entries)
          '${s.serviceAdminAuthorize}: ${entry.key} · ${_date(entry.value)}',
      ],
      [
        if (row['status'] == 'pending' && !held && row['eligible'] == true)
          _button(
            Icons.publish,
            s.serviceReviewPublish,
            () => _action(row, 'publish', s.serviceReviewPublish),
          ),
        if (row['status'] == 'pending' && !held)
          _button(
            Icons.edit_note,
            s.servicesRequestChanges,
            () => _action(row, 'requestChanges', s.servicesRequestChanges),
          ),
        _button(
          held ? Icons.restore : Icons.visibility_off_outlined,
          held ? s.serviceAdminRestoreListing : s.serviceAdminSuspendListing,
          () => _action(
            row,
            held ? 'restoreListing' : 'suspendListing',
            held ? s.serviceAdminRestoreListing : s.serviceAdminSuspendListing,
          ),
        ),
        if (_tab == _Tab.featured)
          _button(
            sponsoredHeld ? Icons.play_arrow : Icons.pause_circle_outline,
            sponsoredHeld
                ? s.serviceAdminRestoreSponsored
                : s.serviceAdminPauseSponsored,
            () => _action(
              row,
              sponsoredHeld ? 'restoreSponsored' : 'suspendSponsored',
              sponsoredHeld
                  ? s.serviceAdminRestoreSponsored
                  : s.serviceAdminPauseSponsored,
            ),
          ),
        if (services.isNotEmpty)
          _button(
            Icons.verified_user_outlined,
            s.serviceAdminAuthorize,
            () => _action(row, 'authorizeService', s.serviceAdminAuthorize),
          ),
        if (approvals.isNotEmpty)
          _button(
            Icons.remove_moderator_outlined,
            s.serviceAdminRevoke,
            () => _action(row, 'revokeService', s.serviceAdminRevoke),
          ),
        if (row['completed'] == true)
          _button(Icons.photo_library_outlined, s.serviceAdminPhotos, () async {
            await showDialog<bool>(
              context: context,
              builder: (_) =>
                  ServiceMediaAdminDialog(providerId: id, call: _call),
            );
          }),
        if (row['completed'] == true)
          _button(
            Icons.description_outlined,
            s.servicesDocumentsHeading,
            () async {
              await showDialog<void>(
                context: context,
                builder: (_) => AlertDialog(
                  title: Text(s.servicesDocumentsHeading),
                  content: SizedBox(
                    width: 560,
                    child: SingleChildScrollView(
                      child: ServiceProviderDocuments(
                        providerId: id,
                        moderator: true,
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(s.close),
                    ),
                  ],
                ),
              );
            },
          ),
        if (row['completed'] == true)
          _button(
            Icons.receipt_long_outlined,
            s.serviceAdminManageGrant,
            () async {
              await showDialog<void>(
                context: context,
                builder: (context) => Dialog(
                  child: SizedBox(
                    width: 560,
                    child: ServiceBillingAdminPanel(providerId: id),
                  ),
                ),
              );
              if (mounted) await _load();
            },
          ),
      ],
    );
  }

  Widget _entry(Map<String, dynamic> row) {
    final s = mobileStrings(context);
    final heading = ['category', 'subcategory'].contains(row['type']);
    final name = _str(
      _map(row['labels']),
      Localizations.localeOf(context).languageCode,
    );
    return _card(
      name.isEmpty ? _str(row, 'name') : name,
      [
        _str(row, 'id'),
        row['active'] == true ? s.serviceAdminActive : s.serviceAdminInactive,
        _str(row, 'officialCode'),
        _str(row, 'sourceUrl'),
        _str(row, 'replacementId'),
      ],
      [
        if (heading)
          _button(Icons.chevron_right, s.serviceAdminCatalogue, () {
            setState(() {
              _search.clear();
              _query = '';
              _parents.add(row);
              _items = [];
            });
            _load();
          }),
        _button(Icons.edit_outlined, s.edit, () => _edit(row)),
      ],
    );
  }

  Widget _request(Map<String, dynamic> row) {
    final s = mobileStrings(context);
    final open = ['pending', 'clarification'].contains(row['status']);
    final id = _str(row, 'id');
    Future<void> decide(String status, String label) async {
      final data = await _ask(
        label,
        status == 'merged'
            ? {'targetId': s.serviceAdminReplacement}
            : {'reason': s.serviceReviewReason},
      );
      if (!mounted || data == null) return;
      await _write('reviewServiceTaxonomyProposal', {
        ...data,
        'requestId': id,
        'status': status,
      });
    }

    return _card(
      _str(row, 'name'),
      [
        _label(_str(row, 'status')),
        _date(row['createdAt']),
        _str(row, 'providerName'),
        _str(row, 'providerId'),
        _str(row, 'categoryName'),
        _str(row, 'categoryId'),
        _str(row, 'qualificationCode'),
        _str(row, 'sourceUrl'),
        _str(row, 'explanation'),
        _str(row, 'moderatorNote'),
        _str(row, 'clarificationReply'),
        _str(row, 'catalogEntryId'),
      ],
      [
        if (open) ...[
          _button(
            Icons.check,
            s.serviceReviewPublish,
            () => _edit(
              {
                'name': row['name'],
                'rootId': row['rootId'],
                if (row['categoryId'] != row['rootId'])
                  'parentId': row['categoryId'],
                'sourceUrl': row['sourceUrl'],
                'officialCode': row['qualificationCode'],
              },
              create: true,
              requestId: id,
            ),
          ),
          _button(
            Icons.merge_type,
            s.serviceAdminMerge,
            () => decide('merged', s.serviceAdminMerge),
          ),
          _button(
            Icons.chat_outlined,
            s.serviceReviewClarifyAction,
            () => decide('clarification', s.serviceReviewClarifyAction),
          ),
          _button(
            Icons.close,
            s.serviceReviewReject,
            () => decide('rejected', s.serviceReviewReject),
          ),
        ],
      ],
    );
  }

  Widget _report(Map<String, dynamic> row) {
    final s = mobileStrings(context);
    final label = switch (row['reason']) {
      'misleading' => s.servicesDirectoryMisleading,
      'claims' => s.servicesDirectoryClaims,
      'contacts' => s.servicesDirectoryContacts,
      'content' => s.servicesDirectoryContent,
      'fraud' => s.servicesDirectoryFraud,
      _ => s.serviceReviewOther,
    };
    return _card(
      label,
      [
        _str(row, 'providerName'),
        _str(row, 'providerId'),
        _date(row['createdAt']),
        _label(_str(row, 'status')),
        _str(row, 'note'),
        _str(row, 'resolution'),
      ],
      [
        _button(Icons.business_outlined, s.serviceAdminProviders, () {
          setState(() {
            _tab = _Tab.providers;
            _state = '';
            _reset();
            _query = _str(row, 'providerId');
            _search.text = _query;
          });
          _load();
        }),
        if (row['status'] == 'pending') ...[
          _button(
            Icons.check,
            s.serviceAdminResolve,
            () => _action(row, 'resolveReport', s.serviceAdminResolve),
          ),
          _button(
            Icons.close,
            s.serviceReviewDismiss,
            () => _action(row, 'dismissReport', s.serviceReviewDismiss),
          ),
        ],
      ],
    );
  }

  String _price(Object? pence) =>
      pence is num ? 'GBP ${(pence / 100).toStringAsFixed(2)}' : '';

  Widget _billing(Map<String, dynamic> row) {
    final s = mobileStrings(context);
    final plan = _plan(_str(row, 'plan'));
    final features = _map(row['features']);
    if (_tab == _Tab.plans) {
      return _card(plan, [
        '${_price(row['amountPence'])} ${s.serviceBillingMonthly}',
        if (features['listing'] == true) s.serviceBillingListing,
        if (features['gallery'] == true) s.serviceBillingGallery,
        if (features['statistics'] == true) s.serviceReviewStats,
        if (features['sponsored'] == true) s.serviceBillingSponsored,
      ], []);
    }
    final id = _str(row, 'id');
    final provider = _str(row, 'providerName');
    return _card(provider.isEmpty ? id : provider, [
      if (provider.isNotEmpty) id,
      _label(_str(row, 'status')),
      plan,
      _price(row['amountPence']),
      _date(row['expiresAt']),
      if (row['paid'] == true) s.serviceBillingSandbox,
      if (row['kind'] != null) s.serviceBillingGrant,
      if (row['nextPlan'] != null)
        '${s.serviceBillingNext}: ${_plan(_str(row, 'nextPlan'))}',
    ], []);
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final nav = <_Tab, String>{
      _Tab.overview: s.serviceAdminOverview,
      _Tab.providers: s.serviceAdminProviders,
      _Tab.categories: s.serviceAdminCategories,
      _Tab.catalogue: s.serviceAdminCatalogue,
      _Tab.requests: s.serviceAdminRequests,
      _Tab.reviews: s.serviceAdminReviews,
      _Tab.plans: s.serviceAdminPlans,
      _Tab.subscriptions: s.serviceAdminSubscriptions,
      _Tab.featured: s.serviceAdminFeatured,
      _Tab.reports: s.serviceAdminReports,
    };
    final filters = switch (_tab) {
      _Tab.providers => [
        '',
        'pending',
        'changes_requested',
        'published',
        'draft',
        'listingHold',
      ],
      _Tab.requests => [
        '',
        'pending',
        'clarification',
        'approved',
        'merged',
        'rejected',
      ],
      _Tab.reports => ['', 'pending', 'resolved', 'dismissed'],
      _ => <String>[],
    };
    final overview = {
      'providers': s.serviceAdminProviderCount,
      'published': s.serviceAdminPublishedCount,
      'subscriptions': s.serviceAdminSubscriptionCount,
      'suspended': s.serviceAdminSuspendedCount,
      'proposals': s.serviceAdminRequestCount,
      'reviews': s.serviceAdminReviewCount,
      'catalogue': s.serviceAdminCatalogueCount,
      'complaints': s.serviceAdminReportCount,
      for (final plan in ['basic', 'professional', 'featured'])
        plan: _plan(plan),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            spacing: 8,
            children: [
              for (final entry in nav.entries)
                FilterChip(
                  key: ValueKey('service-admin-${entry.key.name}'),
                  label: Text(entry.value),
                  selected: _tab == entry.key,
                  onSelected: _writing ? null : (_) => _select(entry.key),
                ),
            ],
          ),
        ),
        if (_tab == _Tab.reviews)
          const Expanded(child: ServiceReviewModerationPanel())
        else
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (_tab == _Tab.providers || _catalogue)
                      SizedBox(
                        width: 280,
                        child: TextField(
                          controller: _search,
                          onSubmitted: _writing ? null : (_) => _searchNow(),
                          decoration: InputDecoration(
                            labelText: _catalogue
                                ? s.servicesSearch
                                : s.serviceAdminSearchProvider,
                            suffixIcon: IconButton(
                              tooltip: s.servicesDirectoryFind,
                              onPressed: _writing ? null : _searchNow,
                              icon: const Icon(Icons.search),
                            ),
                          ),
                        ),
                      ),
                    if (filters.isNotEmpty)
                      DropdownButton<String>(
                        value: _state,
                        items: [
                          for (final status in filters)
                            DropdownMenuItem(
                              value: status,
                              child: Text(_label(status)),
                            ),
                        ],
                        onChanged: _writing
                            ? null
                            : (value) {
                                setState(() {
                                  _state = value ?? '';
                                  _query = '';
                                  _search.clear();
                                  _items = [];
                                });
                                _load();
                              },
                      ),
                    IconButton(
                      tooltip: s.retry,
                      onPressed: _loading || _writing ? null : _load,
                      icon: const Icon(Icons.refresh),
                    ),
                    if (_tab == _Tab.categories && _parents.isEmpty)
                      _button(
                        Icons.add,
                        s.serviceAdminNewCategory,
                        () => _edit({'type': 'category'}, create: true),
                      ),
                    if (_tab == _Tab.categories &&
                        _parents.length == 1 &&
                        _parents.last['type'] == 'category')
                      _button(
                        Icons.add,
                        s.serviceAdminNewSubcategory,
                        () => _edit({
                          'type': 'subcategory',
                          'rootId': _parents.last['id'],
                          'parentId': _parents.last['id'],
                        }, create: true),
                      ),
                    if (_tab == _Tab.catalogue)
                      _button(
                        Icons.add,
                        s.serviceAdminNewService,
                        () => _edit({
                          if (_parents.isNotEmpty)
                            'rootId': _parents.last['rootId'],
                          if (_parents.isNotEmpty &&
                              _parents.last['type'] == 'subcategory')
                            'parentId': _parents.last['id'],
                        }, create: true),
                      ),
                    if (_catalogue && _parents.isNotEmpty)
                      _button(
                        Icons.arrow_back,
                        _str(_parents.last, 'name'),
                        () {
                          setState(() {
                            _parents.removeLast();
                            _query = '';
                            _search.clear();
                            _items = [];
                          });
                          _load();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_loading || _writing) const LinearProgressIndicator(),
                if (_error) Text(s.servicesDirectoryError),
                if (_tab == _Tab.overview && _totals.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final entry in overview.entries)
                        SizedBox(
                          width: 235,
                          child: _card(entry.value, [
                            _str(_totals, entry.key),
                          ], []),
                        ),
                    ],
                  ),
                if (_tab != _Tab.overview &&
                    !_error &&
                    !_loading &&
                    _items.isEmpty)
                  Text(s.serviceAdminEmpty),
                for (final row in _items)
                  if (_tab != _Tab.categories ||
                      ['category', 'subcategory'].contains(row['type']))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: switch (_tab) {
                        _Tab.providers || _Tab.featured => _provider(row),
                        _Tab.categories || _Tab.catalogue => _entry(row),
                        _Tab.requests => _request(row),
                        _Tab.reports => _report(row),
                        _Tab.plans || _Tab.subscriptions => _billing(row),
                        _ => const SizedBox.shrink(),
                      },
                    ),
                if (_cursor != null && !_loading)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _button(
                      Icons.expand_more,
                      s.servicesMore,
                      () => _load(more: true),
                    ),
                  ),
                if (_tab == _Tab.plans || _tab == _Tab.subscriptions)
                  ServiceBillingAdminPanel(
                    key: ValueKey(_tab),
                    priceOnly: _tab == _Tab.plans,
                    grantsOnly: _tab == _Tab.subscriptions,
                    planFeatures: {
                      if (_tab == _Tab.plans)
                        for (final row in _items)
                          _str(row, 'id'): _map(row['features']),
                    },
                    onSaved: _load,
                  ),
                if (_tab == _Tab.reports)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.flag_outlined),
                    label: Text(s.serviceAdminReviewReports),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => const Dialog(
                        child: SizedBox(
                          width: 680,
                          child: ServiceReviewModerationPanel(
                            initialFilter: 'reported',
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  void _searchNow() {
    setState(() {
      _query = _search.text.trim();
      _state = '';
      _parents.clear();
      _items = [];
    });
    _load();
  }
}

class _ActionInput extends StatefulWidget {
  const _ActionInput({required this.title, required this.fields});
  final String title;
  final Map<String, String> fields;

  @override
  State<_ActionInput> createState() => _ActionInputState();
}

class _ActionInputState extends State<_ActionInput> {
  final _form = GlobalKey<FormState>();
  late final _controllers = widget.fields.map(
    (key, _) => MapEntry(key, TextEditingController()),
  );

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(
            spacing: 8,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final field in widget.fields.entries)
                TextFormField(
                  controller: _controllers[field.key],
                  maxLength: field.key == 'reason' ? 300 : 64,
                  decoration: InputDecoration(labelText: field.value),
                  validator: (input) =>
                      (input?.trim().isEmpty ?? true) ? field.value : null,
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (_form.currentState!.validate()) {
              Navigator.pop(
                context,
                _controllers.map(
                  (key, value) => MapEntry(key, value.text.trim()),
                ),
              );
            }
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}
