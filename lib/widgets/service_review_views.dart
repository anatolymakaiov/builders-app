import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart'
    show FirebaseFunctionsException;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:test_app/theme/app_cards.dart' show PaperCard;
import 'package:intl/intl.dart';

import '../l10n/generated/app_localizations.dart';
import '../l10n/mobile_strings.dart';
import '../services/service_directory_repository.dart';
import '../services/service_review_repository.dart';
import 'service_provider_proposal.dart';
import 'service_conversation_views.dart';
import '../services/service_taxonomy_repository.dart';

String _value(Map? item, String key) => item?[key]?.toString() ?? '';
String _status(AppLocalizations s, Map row) {
  if (row['needsClarification'] == true) return s.serviceReviewClarify;
  return switch (row['status']) {
    'published' => s.servicesPublished,
    'rejected' => s.serviceCatalogueRejected,
    'removed' => s.serviceReviewRemoved,
    _ => s.pending,
  };
}

Map<String, String> _reasons(AppLocalizations s) => {
  'fake': s.serviceReviewFake,
  'incentivised': s.serviceReviewReward,
  'privacy': s.serviceReviewPrivate,
  'abuse': s.serviceReviewAbuse,
  'unrelated': s.serviceReviewUnrelated,
  'other': s.serviceReviewOther,
};

void _message(BuildContext context, String value) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
}

Future<void> _operation(
  BuildContext context,
  Future<void> Function() action,
  String success,
  VoidCallback updated,
) async {
  final s = mobileStrings(context);
  try {
    await action();
    if (!context.mounted) return;
    updated();
    _message(context, success);
  } on FirebaseFunctionsException catch (e) {
    if (!context.mounted) return;
    _message(context, switch (e.code) {
      'already-exists' => s.serviceReviewDuplicate,
      'permission-denied' => s.serviceReviewRestricted,
      'invalid-argument' => s.serviceReviewInvalid,
      'aborted' => s.serviceReviewConflict,
      'resource-exhausted' => s.serviceReviewQuota,
      _ => s.serviceReviewReviewError,
    });
  } catch (_) {
    if (context.mounted) _message(context, s.serviceReviewReviewError);
  }
}

class ServicePublicReviews extends StatefulWidget {
  const ServicePublicReviews({
    super.key,
    required this.profile,
    required this.onChanged,
    this.repository,
  });
  final Map<String, dynamic> profile;
  final VoidCallback onChanged;
  final ServiceReviewRepository? repository;

  @override
  State<ServicePublicReviews> createState() => _PublicReviewsState();
}

class _PublicReviewsState extends State<ServicePublicReviews> {
  late final _repo = widget.repository ?? ServiceReviewRepository();
  bool _busy = false;
  bool _loadingMore = false, _hasLoadedPage = false;
  String? _nextCursor;
  final _additional = <Map<String, dynamic>>[];

  Future<void> _more(String cursor) async {
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _repo.publicPage(
        _value(widget.profile, 'providerId'),
        cursor,
      );
      if (!mounted) return;
      setState(() {
        _hasLoadedPage = true;
        _nextCursor = page['nextCursor'] as String?;
        _additional.addAll(directoryList(page['items']));
      });
    } catch (_) {
      if (mounted) {
        _message(context, mobileStrings(context).serviceReviewReviewError);
      }
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _write() async {
    final s = mobileStrings(context);
    final id = _value(widget.profile, 'providerId');
    if (_busy || id.isEmpty) return;
    setState(() => _busy = true);
    try {
      if (!await _repo.verifiedEmail()) {
        if (mounted) _message(context, s.serviceReviewSecureEmail);
        return;
      }
      final existing = await _repo.own(id);
      if (!mounted) return;
      final draft = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _ReviewForm(
          provider: _value(widget.profile, 'displayName'),
          services: directoryList(widget.profile['services']),
          existing: existing,
        ),
      );
      if (draft != null && mounted) {
        await _operation(
          context,
          () => _repo.submit(id, draft),
          s.serviceReviewSent,
          widget.onChanged,
        );
      }
    } on RelatedProviderAccount {
      if (mounted) _message(context, s.serviceReviewRelated);
    } catch (_) {
      if (mounted) _message(context, s.serviceReviewReviewError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final seen = <Object?>{};
    final rows = [
      ...directoryList(widget.profile['reviews']),
      ..._additional,
    ].where((row) => seen.add(row['reviewId']));
    final cursor = _hasLoadedPage
        ? _nextCursor
        : widget.profile['reviewCursor'] as String?;
    final services = {
      for (final row in directoryList(widget.profile['services']))
        _value(row, 'id'): _value(row, 'name'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(s.servicesReviews, style: Theme.of(context).textTheme.titleMedium),
        _Rating(
          rating: widget.profile['rating'],
          count: widget.profile['reviewCount'],
        ),
        ExpansionTile(
          title: Text(s.serviceReviewPolicy.split('.').first),
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(s.serviceReviewPolicy),
            ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.rate_review_outlined),
            onPressed: _busy ? null : _write,
            label: Text(s.serviceReviewWrite),
          ),
        ),
        for (final row in rows)
          _PublicReviewCard(
            row: row,
            service: services[row['serviceId']] ?? _value(row, 'serviceName'),
            actions: [
              TextButton(
                onPressed: () => _report(context, _repo, row, 'review'),
                child: Text(s.serviceReviewReviewReport),
              ),
              if (_value(row, 'response').isNotEmpty)
                TextButton(
                  onPressed: () => _report(context, _repo, row, 'response'),
                  child: Text(s.serviceReviewResponseReport),
                ),
            ],
          ),
        if (cursor != null)
          TextButton(
            onPressed: _loadingMore ? null : () => _more(cursor),
            child: Text(s.servicesMore),
          ),
      ],
    );
  }
}

class _ReviewForm extends StatefulWidget {
  const _ReviewForm({
    required this.provider,
    required this.services,
    this.existing,
  });
  final String provider;
  final List<Map<String, dynamic>> services;
  final Map<String, dynamic>? existing;

  @override
  State<_ReviewForm> createState() => _FormState();
}

class _FormState extends State<_ReviewForm> {
  late final _text = TextEditingController(
    text: _value(widget.existing, 'text'),
  );
  late String? _service =
      widget.services.any((row) => row['id'] == widget.existing?['serviceId'])
      ? (widget.existing?['serviceId'] as String?)
      : null;
  late int? _rating = widget.existing?['rating'] as int?;
  bool _confirmed = false, _unpaid = false;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final existing = widget.existing;
    final missing = [
      if (existing?['status'] == 'removed') s.serviceReviewRemoved,
      if (_service == null) s.serviceReviewService,
      if (_rating == null) s.serviceReviewRating,
      if (_text.text.trim().length < 15 || _text.text.trim().length > 1200)
        s.serviceReviewText +
            ': 15–1200 (' +
            _text.text.trim().length.toString() +
            ')',
      if (!_confirmed) s.serviceReviewConfirm,
      if (!_unpaid) s.serviceReviewIncentive,
    ];
    final blocked = existing?['status'] == 'removed';
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      title: Text(
        existing == null ? s.serviceReviewWrite : s.serviceReviewEdit,
      ),
      content: SizedBox(
        width: 560,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              widget.provider,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (existing != null) Text(_status(s, existing)),
            if (_value(existing, 'note').isNotEmpty)
              Text(_value(existing, 'note')),
            Text(s.serviceReviewPrivacy),
            DropdownButtonFormField<String>(
              isExpanded: true,
              menuMaxHeight: 320,
              borderRadius: BorderRadius.circular(8),
              initialValue: _service,
              decoration: InputDecoration(labelText: s.serviceReviewService),
              items: [
                for (final service in widget.services)
                  DropdownMenuItem(
                    value: service['id'] as String,
                    child: Text(
                      _value(service, 'name'),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: blocked
                  ? null
                  : (value) => setState(() => _service = value),
            ),
            Text(s.serviceReviewRating),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 1; i <= 5; i++)
                  Flexible(
                    child: IconButton(
                      tooltip: '$i/5',
                      isSelected: (_rating ?? 0) >= i,
                      onPressed: blocked
                          ? null
                          : () => setState(() => _rating = i),
                      icon: const Icon(Icons.star_border),
                      selectedIcon: const Icon(Icons.star),
                    ),
                  ),
              ],
            ),
            TextField(
              controller: _text,
              enabled: !blocked,
              minLines: 3,
              maxLines: 6,
              maxLength: 1200,
              buildCounter:
                  (
                    context, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => Text(
                    _text.text.trim().length.toString() + ' / 1200 (min. 15)',
                  ),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: s.serviceReviewText),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _confirmed,
              title: Text(s.serviceReviewConfirm),
              onChanged: blocked
                  ? null
                  : (v) => setState(() => _confirmed = v == true),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _unpaid,
              title: Text(s.serviceReviewIncentive),
              onChanged: blocked
                  ? null
                  : (v) => setState(() => _unpaid = v == true),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        OutlinedButton(
          onPressed: missing.isNotEmpty
              ? () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    scrollable: true,
                    title: Text(s.serviceReviewWrite),
                    content: Text(missing.map((v) => '• ' + v).join('\n')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(s.close),
                      ),
                    ],
                  ),
                )
              : () => Navigator.pop(context, {
                  'serviceId': _service,
                  'rating': _rating,
                  'confirmed': true,
                  'noIncentive': true,
                  'text': _text.text.trim(),
                  if (existing != null) 'revision': existing['revision'],
                }),
          child: Text(s.save),
        ),
      ],
    );
  }
}

class _Rating extends StatelessWidget {
  const _Rating({this.rating, this.count});
  final Object? rating, count;

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final number = count is num ? count as num : 0;
    final locale = Localizations.localeOf(context).languageCode;
    if (number == 0 || rating is! num) return Text(s.servicesReviewsEmpty);
    return Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Icon(Icons.star_outline, size: 18),
        Text(
          '${NumberFormat('0.#', locale).format(rating)} / 5 · '
          '${NumberFormat.decimalPattern(locale).format(number)}',
        ),
      ],
    );
  }
}

class _PublicReviewCard extends StatelessWidget {
  const _PublicReviewCard({
    super.key,
    required this.row,
    this.service,
    this.actions = const [],
  });
  final Map<String, dynamic> row;
  final String? service;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final author = _value(row, 'author');
    final response = _value(row, 'response');
    return PaperCard(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(
              author.isEmpty ? s.serviceReviewCustomer : author,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text('${_value(row, 'rating')} / 5'),
            if (service?.isNotEmpty == true) Text(service!),
            Text(_value(row, 'text')),
            if (response.isNotEmpty) ...[
              const Divider(),
              Text(
                s.serviceReviewResponse,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(response),
            ],
            if (actions.isNotEmpty)
              Wrap(spacing: 8, runSpacing: 4, children: actions),
          ],
        ),
      ),
    );
  }
}

Future<void> _report(
  BuildContext context,
  ServiceReviewRepository repo,
  Map row,
  String subject,
) async {
  final s = mobileStrings(context);
  final input = await showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _ReviewInput(
      title: subject == 'review'
          ? s.serviceReviewReviewReport
          : s.serviceReviewResponseReport,
      action: s.servicesDirectorySend,
      reasons: _reasons(s),
    ),
  );
  if (input == null || !context.mounted) return;
  await _operation(
    context,
    () => repo.report(
      _value(row, 'reviewId'),
      subject,
      input['reason'] as String,
      input['note'] as String,
    ),
    s.servicesDirectoryReported,
    () {},
  );
}

class _ReviewInput extends StatefulWidget {
  const _ReviewInput({
    required this.title,
    required this.action,
    this.reasons,
    this.initial,
    this.min = 0,
    this.max = 600,
  });
  final String title, action;
  final String? initial;
  final int min, max;
  final Map<String, String>? reasons;

  @override
  State<_ReviewInput> createState() => _InputState();
}

class _InputState extends State<_ReviewInput> {
  late final _note = TextEditingController(text: widget.initial);
  String? _reason;
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        child: Column(
          spacing: 8,
          children: [
            if (widget.reasons case final Map<String, String> choices)
              DropdownButtonFormField<String>(
                isExpanded: true,
                decoration: InputDecoration(labelText: s.serviceReviewReason),
                items: [
                  for (final option in choices.entries)
                    DropdownMenuItem(
                      value: option.key,
                      child: Text(
                        option.value,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _reason = v),
              ),
            TextField(
              controller: _note,
              minLines: 2,
              maxLines: 5,
              maxLength: widget.max,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: widget.min == 0
                    ? s.servicesDirectoryNote
                    : widget.title,
              ),
            ),
            if (widget.max == 1200) Text(s.serviceReviewPrivacy),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        OutlinedButton(
          onPressed:
              (widget.reasons != null && _reason == null) ||
                  _note.text.trim().length < widget.min
              ? null
              : () => Navigator.pop(context, {
                  if (_reason != null) 'reason': _reason,
                  'note': _note.text.trim(),
                }),
          child: Text(widget.action),
        ),
      ],
    );
  }
}

// The inbox dialog and Reviews tab can be open at the same time.
final _reviewChanges = ValueNotifier<int>(0);

class _ReviewDecision extends StatefulWidget {
  const _ReviewDecision(this.repo, this.row, {this.closeDialog = false});
  final ServiceReviewRepository repo;
  final Map row;
  final bool closeDialog;

  @override
  State<_ReviewDecision> createState() => _DecisionState();
}

class _DecisionState extends State<_ReviewDecision> {
  bool _saving = false;

  Future<void> _decide(bool publish) async {
    if (_saving) return;
    setState(() => _saving = true);
    final s = mobileStrings(context);
    try {
      await _operation(
        context,
        () => widget.repo.decide(
          widget.row['reviewId'] as String,
          widget.row['revision'] as int,
          publish ? 'publish' : 'decline',
        ),
        publish ? s.servicesPublished : s.rejected,
        () {
          _reviewChanges.value++;
          if (widget.closeDialog && mounted) Navigator.pop(context);
        },
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return Wrap(
      spacing: 8,
      children: [
        OutlinedButton(
          onPressed: _saving ? null : () => _decide(true),
          child: Text(s.serviceReviewPublish),
        ),
        TextButton(
          onPressed: _saving ? null : () => _decide(false),
          child: Text(s.decline),
        ),
      ],
    );
  }
}

class ServiceProviderReviewsPanel extends StatelessWidget {
  const ServiceProviderReviewsPanel({super.key, this.repository, this.uid});
  final String? uid;
  final ServiceReviewRepository? repository;
  @override
  Widget build(BuildContext context) =>
      _ReviewFeed(key: ValueKey(uid), repository: repository, moderating: false, uid: uid);
}

class ServiceReviewModerationPanel extends StatelessWidget {
  const ServiceReviewModerationPanel({
    super.key,
    this.repository,
    this.initialFilter = 'pending',
  });
  final ServiceReviewRepository? repository;
  final String initialFilter;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      _ReviewFeed(
        repository: repository,
        moderating: true,
        initialFilter: initialFilter,
      ),
    ],
  );
}

class _ReviewFeed extends StatefulWidget {
  const _ReviewFeed({
    super.key,
    this.uid,
    required this.repository,
    required this.moderating,
    this.initialFilter = 'pending',
  });
  final ServiceReviewRepository? repository;
  final bool moderating;
  final String initialFilter;
  final String? uid;
  @override
  State<_ReviewFeed> createState() => _FeedState();
}

class _FeedState extends State<_ReviewFeed> {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _incoming;
  late final _repo = widget.repository ?? ServiceReviewRepository();
  final _rows = <Map<String, dynamic>>[];
  String? _cursor;
  bool _busy = false, _error = false, _writing = false;
  late String _filter = widget.initialFilter;
  Object? _rating, _count;

  @override
  void initState() {
    super.initState();
    if (!widget.moderating) _reviewChanges.addListener(_reload);
    final uid = widget.uid;
    if (uid != null && !widget.moderating) {
      // Reuse the inbox index. Always fetch the private draft through the callable.
      _incoming = FirebaseFirestore.instance.collection('users').doc(uid)
          .collection('notifications')
          .where('targetType', isEqualTo: 'service_review')
          .orderBy('createdAt', descending: true).limit(1)
          .snapshots().listen((snapshot) {
            if (mounted && snapshot.docChanges.isNotEmpty) _reload();
          }, onError: (Object _) {
            // A failed listener must not disable the normal list request.
          });
    }
    _load();
  }

  @override
  void dispose() {
    _incoming?.cancel();
    _reviewChanges.removeListener(_reload);
    super.dispose();
  }

  bool _refreshQueued = false;
  void _reload() {
    if (_busy) {
      _refreshQueued = true;
    } else {
      _load();
    }
  }

  Future<void> _load({bool append = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final cursor = append ? _cursor : null;
      final page = widget.moderating
          ? await _repo.queue(
              cursor,
              published: _filter == 'published',
              filter: _filter,
            )
          : await _repo.owned(cursor);
      if (!mounted) return;
      setState(() {
        if (!append) _rows.clear();
        _cursor = page['nextCursor'] as String?;
        _rows.addAll(directoryList(page['items']));
        _count = page['count'];
        _rating = page['rating'];
      });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_refreshQueued) {
          _refreshQueued = false;
          _load();
        }
      }
    }
  }

  Future<void> _write(Map row, String action, String label) async {
    if (_writing) return;
    final s = mobileStrings(context);
    final isResponse = action == 'respond';
    final response = row['response'] as Map?;
    setState(() => _writing = true);
    try {
      final input = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _ReviewInput(
          title: label,
          action: label,
          initial: isResponse ? _value(response, 'text') : null,
          reasons: ['remove', 'reject'].contains(action) ? _reasons(s) : null,
          min: ['clarify', 'respond', 'reject', 'remove'].contains(action)
              ? 5
              : 0,
          max: isResponse ? 1200 : 600,
        ),
      );
      if (!mounted || input == null) return;
      await _operation(
        context,
        () => isResponse
            ? _repo.respond(
                _value(row, 'reviewId'),
                response?['revision'] as int? ?? 0,
                input['note'] as String,
              )
            : _repo.moderate(
                _value(row, 'caseId'),
                row['revision'] as int,
                action,
                {
                  ...input,
                  if (row['proactive'] == true) ...{
                    'proactive': true,
                    'subject': row['subject'],
                  },
                },
              ),
        isResponse ? s.serviceReviewSubmitted : s.save,
        _load,
      );
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.moderating
                    ? s.serviceReviewModeration
                    : s.servicesReviews,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              onPressed: _busy || _writing ? null : _load,
              tooltip: s.retry,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (widget.moderating)
          DropdownButton<String>(
            isExpanded: true,
            value: _filter,
            items: [
              for (final (value, label) in [
                ('pending', s.serviceAdminPending),
                ('published', s.servicesPublished),
                ('reported', s.serviceAdminReports),
                ('rejected', s.serviceCatalogueRejected),
                ('removed', s.serviceReviewRemoved),
              ])
                DropdownMenuItem(value: value, child: Text(label)),
            ],
            onChanged: _busy || _writing
                ? null
                : (value) {
                    setState(() {
                      _filter = value ?? _filter;
                      _rows.clear();
                      _cursor = null;
                    });
                    _load();
                  },
          ),
        if (_busy) const LinearProgressIndicator(),
        if (_error) Text(s.serviceReviewReviewError),
        if (!widget.moderating && !_busy && !_error)
          _Rating(rating: _rating, count: _count),
        if (widget.moderating && _rows.isEmpty && !_busy && !_error)
          Text(
            _filter == 'published'
                ? s.servicesReviewsEmpty
                : s.serviceReviewEmptyQueue,
          ),
        for (final row in _rows)
          if (widget.moderating)
            PaperCard(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Text(
                      row['subject'] == 'response'
                          ? s.serviceReviewResponse
                          : s.serviceReviewCustomer,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (row['rating'] != null) Text('${row['rating']} / 5'),
                    if (_value(row, 'serviceName').isNotEmpty)
                      Text(_value(row, 'serviceName')),
                    if (row['stale'] == true) Text(s.serviceReviewStale),
                    Text(_value(row, 'text')),
                    if (_reasons(s)[row['reason']] case final String reason)
                      Text(reason),
                    if (_value(row, 'note').isNotEmpty)
                      Text(_value(row, 'note')),
                    if (row['archive'] != true)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final entry
                              in (row['proactive'] == true
                                      ? {'remove': s.serviceReviewRemoved}
                                      : row['report'] == true
                                      ? {
                                          if (row['stale'] != true)
                                            'remove': s.serviceReviewRemoved,
                                          if (row['stale'] != true)
                                            'clarify':
                                                s.serviceReviewClarifyAction,
                                          'dismiss': s.serviceReviewDismiss,
                                        }
                                      : {
                                          'approve': s.serviceReviewPublish,
                                          'reject': s.serviceReviewReject,
                                          'clarify':
                                              s.serviceReviewClarifyAction,
                                        })
                                  .entries)
                            OutlinedButton(
                              onPressed: _writing || _busy
                                  ? null
                                  : () => _write(row, entry.key, entry.value),
                              child: Text(entry.value),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            )
          else if (row['canDecide'] == true)
            _PublicReviewCard(
              key: ValueKey((row['reviewId'], row['revision'])),
              row: row,
              service: _value(row, 'serviceName'),
              actions: [Text(s.pending), _ReviewDecision(_repo, row)],
            )
          else ...[
            _PublicReviewCard(
              row: {...row, 'response': ''},
              service: _value(row, 'serviceName'),
              actions: [
                OutlinedButton(
                  onPressed: _writing
                      ? null
                      : () => _write(row, 'respond', s.serviceReviewRespond),
                  child: Text(s.serviceReviewRespond),
                ),
                TextButton(
                  onPressed: () => _report(context, _repo, row, 'review'),
                  child: Text(s.serviceReviewReviewReport),
                ),
              ],
            ),
            if (row['response'] case final Map response)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      '${s.serviceReviewResponse} · ${_status(s, response)}',
                    ),
                    Text(_value(response, 'text')),
                    if (_value(response, 'note').isNotEmpty)
                      Text(_value(response, 'note')),
                  ],
                ),
              ),
          ],
        if (_cursor != null && !_busy)
          TextButton(
            onPressed: () => _load(append: true),
            child: Text(s.servicesMore),
          ),
      ],
    );
  }
}

class ServiceProviderStatsPanel extends StatefulWidget {
  const ServiceProviderStatsPanel({super.key, this.repository});
  final ServiceReviewRepository? repository;
  @override
  State<ServiceProviderStatsPanel> createState() => _StatsState();
}

class _StatsState extends State<ServiceProviderStatsPanel> {
  late final _repo = widget.repository ?? ServiceReviewRepository();
  String _period = '7';
  late Future<Map<String, dynamic>> _future = _repo.statistics(_period);
  bool _enabled = false;

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final periods = {
      '7': s.serviceReviewWeek,
      '30': s.serviceReviewMonth,
      'all': s.serviceReviewAllTime,
    };
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasData) _enabled = snapshot.data?['enabled'] == true;
        if (snapshot.hasError) return const SizedBox.shrink();
        if (!_enabled) return const SizedBox.shrink();
        final counts = snapshot.data?['counts'] as Map? ?? {};
        final metrics = {
          'view': s.serviceReviewViews,
          'telephone': s.serviceReviewCalls,
          'email': s.serviceReviewEmails,
          'website': s.serviceReviewWebsites,
          'enquiries': s.serviceChatEnquiriesStat,
          'conversations': s.serviceChatConversationsStat,
          'clients': s.serviceChatClientsStat,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(
              s.servicesPerformance,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final period in periods.entries)
                  ChoiceChip(
                    label: Text(period.value),
                    selected: _period == period.key,
                    onSelected: (_) => setState(() {
                      _period = period.key;
                      _future = _repo.statistics(_period);
                    }),
                  ),
              ],
            ),
            if (snapshot.connectionState == ConnectionState.waiting)
              const LinearProgressIndicator()
            else if (snapshot.hasError)
              Text(s.serviceReviewReviewError)
            else
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  for (final metric in metrics.entries)
                    PaperCard(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(metric.value),
                            Text(
                              NumberFormat.decimalPattern(
                                Localizations.localeOf(context).languageCode,
                              ).format(counts[metric.key] ?? 0),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            Text(s.serviceReviewStatsNote),
          ],
        );
      },
    );
  }
}

Future<void> showServiceReviewNotice(
  BuildContext context,
  String id, {
  ServiceReviewRepository? repository,
}) {
  final repo = repository ?? ServiceReviewRepository();
  final load = repo.notice(id);
  final root = context;
  return showDialog<void>(
    context: context,
    builder: (context) {
      final s = mobileStrings(context);
      return AlertDialog(
        scrollable: true,
        title: Text(s.servicesReviews),
        content: SizedBox(
          width: 460,
          child: FutureBuilder(
            future: load,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(s.serviceReviewReviewError);
              }
              final row = snapshot.data;
              if (row == null) return const LinearProgressIndicator();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  if (row['status'] != null) Text(_status(s, row)),
                  if (row['canDecide'] == true) ...[
                    Text(_value(row, 'serviceName')),
                    Text("${row['rating']} / 5"),
                  ],
                  Text(_value(row, 'text')),
                  if (row['canDecide'] == true)
                    _ReviewDecision(repo, row, closeDialog: true),
                  if (_value(row, 'note').isNotEmpty) Text(_value(row, 'note')),
                  if (row['response'] case final Map response) ...[
                    Text(
                      '${s.serviceReviewResponse} · ${_status(s, response)}',
                    ),
                    Text(_value(response, 'text')),
                    if (_value(response, 'note').isNotEmpty)
                      Text(_value(response, 'note')),
                  ],
                  if (row['status'] != 'removed' &&
                      directoryList(row['services']).isNotEmpty)
                    OutlinedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        if (!root.mounted) return;
                        final input = await showDialog<Map<String, dynamic>>(
                          context: root,
                          builder: (_) => _ReviewForm(
                            provider: _value(row, 'providerName'),
                            services: directoryList(row['services']),
                            existing: row,
                          ),
                        );
                        if (input != null && root.mounted) {
                          await _operation(
                            root,
                            () => repo.submit(_value(row, 'providerId'), input),
                            s.serviceReviewSent,
                            () {},
                          );
                        }
                      },
                      child: Text(s.serviceReviewEdit),
                    ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.close),
          ),
        ],
      );
    },
  );
}

class ServiceReviewInboxButton extends StatelessWidget {
  const ServiceReviewInboxButton({
    super.key,
    required this.uid,
    this.notifications,
    this.catalogue,
  });
  final String uid;
  final FirebaseFirestore? notifications;
  final ServiceTaxonomyRepository? catalogue;

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return IconButton(
      icon: const Icon(Icons.notifications_outlined),
      tooltip: s.notifications,
      onPressed: () {
        final query = (notifications ?? FirebaseFirestore.instance)
            .collection('users')
            .doc(uid)
            .collection('notifications')
            .where(
              'targetType',
              whereIn: [
                'service_review',
                'service_proposal',
                'service_conversation',
              ],
            )
            .orderBy('createdAt', descending: true)
            .limit(30);
        final updates = query.snapshots();
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(s.notifications),
            scrollable: true,
            content: SizedBox(
              width: 480,
              child: StreamBuilder(
                stream: updates,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text(s.serviceReviewReviewError);
                  }
                  final list = snapshot.data?.docs;
                  if (list == null) {
                    return const LinearProgressIndicator();
                  }
                  if (list.isEmpty) return Text(s.noNotifications);
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final item in list)
                        ListTile(
                          title: Text(_value(item.data(), 'title')),
                          leading: Icon(
                            item.data()['read'] == true
                                ? Icons.notifications_none
                                : Icons.notifications_active_outlined,
                          ),
                          onTap: () async {
                            if (item.data()['read'] != true) {
                              try {
                                await item.reference.update({'read': true});
                              } catch (_) {
                                // Opening the notice still works if the read receipt fails.
                              }
                            }
                            if (!context.mounted) return;
                            if (item.data()['targetType'] ==
                                'service_conversation') {
                              await openServiceConversation(
                                context,
                                uid,
                                _value(item.data(), 'targetId'),
                              );
                            } else if (item.data()['targetType'] ==
                                'service_proposal') {
                              await showProviderServiceRequests(
                                context,
                                catalogue ?? ServiceTaxonomyRepository(),
                              );
                            } else {
                              await showServiceReviewNotice(
                                context,
                                _value(item.data(), 'targetId'),
                              );
                            }
                          },
                        ),
                    ],
                  );
                },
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
    );
  }
}
