import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:test_app/theme/app_cards.dart' show PaperCard;
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/generated/app_localizations.dart';
import '../l10n/mobile_strings.dart';
import '../services/service_billing_repository.dart';
import '../services/service_directory_repository.dart';

String billingPlanName(AppLocalizations s, Object? value) => switch (value) {
  'service_basic' => s.serviceBillingBasic,
  'service_professional' => s.serviceBillingProfessional,
  'service_featured' => s.serviceBillingFeatured,
  _ => s.serviceBillingNone,
};

String serviceBillingStatusLabel(AppLocalizations s, Object? status) =>
    switch (status) {
      'pending' => s.pending,
      'active' => s.active,
      'trial' => s.servicesTrialActive,
      'past_due' => s.serviceBillingPastDue,
      'cancelled' => s.serviceBillingCancelled,
      'expired' => s.serviceBillingExpired,
      'suspended' => s.serviceBillingSuspended,
      _ => s.serviceBillingNone,
    };

String _price(Map plan) {
  final pence = plan['amountPence'] as int? ?? 0;
  return '\u00a3${pence % 100 == 0 ? pence ~/ 100 : (pence / 100).toStringAsFixed(2)}';
}

List<String> _features(AppLocalizations s, Map plan) {
  final features = plan['features'] as Map? ?? {};
  return [
    if (features['listing'] == true) ...[
      s.servicesDirectoryListing,
      s.servicesCustomerReviews,
    ],
    if (features['gallery'] == true) s.serviceBillingGallery,
    if (features['statistics'] == true) s.serviceReviewStats,
  ];
}

class ServiceBillingPanel extends StatefulWidget {
  const ServiceBillingPanel({
    super.key,
    this.repository,
    this.onStatusChanged,
    this.active = true,
    this.desktopLayout = false,
  });
  final ServiceBillingRepository? repository;
  final bool active;
  final bool desktopLayout;
  final ValueChanged<Map<String, dynamic>>? onStatusChanged;

  @override
  State<ServiceBillingPanel> createState() => _BillingState();
}

class _BillingState extends State<ServiceBillingPanel>
    with WidgetsBindingObserver {
  late final _repo = widget.repository ?? ServiceBillingRepository();
  Map<String, dynamic>? _state;
  Uri? _checkout;
  bool _busy = false, _error = false;
  bool _refreshOnResume = false;
  DateTime? _lastBillingRead;
  bool _waitingForReturn = false;
  Timer? _retry;
  int _attempts = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state = _repo.recentStatus;
    _load(retry: _state != null);
  }

  @override
  void dispose() {
    _retry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(ServiceBillingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) {
      _retry?.cancel();
    } else if (!oldWidget.active &&
        !_busy &&
        (_lastBillingRead == null ||
            _waitingForReturn ||
            DateTime.now().difference(_lastBillingRead!).inSeconds > 15)) {
      if (_waitingForReturn) {
        _waitingForReturn = false;
        _load(operation: _repo.refresh);
      } else {
        _load(retry: true);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.active) return;
    if (state == AppLifecycleState.resumed) {
      if (_busy) {
        _refreshOnResume = true;
        return;
      }
      if (_waitingForReturn) {
        _waitingForReturn = false;
        _load(operation: _repo.refresh);
      } else {
        _load();
      }
    }
  }

  Future<void> _load({
    Future<Map<String, dynamic>> Function()? operation,
    bool retry = false,
  }) async {
    if (_busy) return;
    final background = retry && _state != null;
    final initial = _state;
    _retry?.cancel();
    if (!retry) _attempts = 0;
    setState(() {
      _busy = !background;
      _error = false;
    });
    try {
      var data = await (operation ?? _repo.status)().timeout(
        Duration(seconds: operation == null ? 10 : 45),
      );
      _lastBillingRead = DateTime.now();
      if (operation == null &&
          data['sandboxManagement'] == true &&
          (data['status'] == 'pending' || data['adjustment'] != null)) {
        // A webhook may still hold the billing lease when the browser returns.
        // Keep the server's pending state visible even if reconciliation fails.
        if (!background) _publish(data);
        if (!mounted) return;
        data = await _repo.refresh().timeout(const Duration(seconds: 15));
      }
      if (mounted) {
        if (!background || (!_busy && identical(initial, _state))) {
          _publish(data);
        }
      }
    } catch (error) {
      if (!mounted || (background && _state != null)) return;
      final s = mobileStrings(context);
      setState(() => _error = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is FirebaseFunctionsException &&
                    error.code == 'failed-precondition'
                ? s.serviceBillingChangeBlocked
                : s.serviceBillingError,
          ),
        ),
      );
    } finally {
      if (!background) _finishOperation();
      if (mounted &&
          widget.active &&
          !_busy &&
          _state?['sandboxManagement'] == true &&
          (_state?['status'] == 'pending' || _state?['adjustment'] != null) &&
          !(_state?['directDebit'] == true &&
              _state?['subscriptionStartedAt'] == null) &&
          _attempts < 3) {
        _retry = Timer(Duration(seconds: 3 << _attempts++), () {
          if (mounted) _load(retry: true);
        });
      }
    }
  }

  void _publish(Map<String, dynamic> data) {
    _repo.remember(data);
    setState(() {
      _state = data;
      if (data['canResume'] == false ||
          data['entitled'] == true ||
          data['directDebit'] == true ||
          data['status'] != 'pending') {
        _checkout = null;
      }
    });
    widget.onStatusChanged?.call(data);
  }

  void _finishOperation() {
    if (!mounted) return;
    setState(() => _busy = false);
    if (_refreshOnResume) {
      _refreshOnResume = false;
      didChangeAppLifecycleState(AppLifecycleState.resumed);
    }
  }

  String _date(Object? value) {
    final date = switch (value) {
      String input => DateTime.tryParse(input),
      int input => DateTime.fromMillisecondsSinceEpoch(input, isUtc: true),
      _ => null,
    };
    return date == null
        ? ''
        : DateFormat.yMMMd(Localizations.localeOf(context).languageCode)
              .format(date);
  }

  bool _canCheckout(Map? data) =>
      ServiceBillingRepository.checkoutAvailable(data);

  String _action(AppLocalizations s, Map? q) => switch (q?['action']) {
    'upgrade' => s.billingUpgrade,
    'downgrade' => s.billingDowngrade,
    'undo' => s.billingUndo,
    _ => s.serviceBillingChange,
  };

  Future<void> _select(Map plan, {bool change = false}) async {
    if (_busy) return;
    final checkout = _canCheckout(_state);
    final s = mobileStrings(context);
    final when = _state?['changeDate'] as String?;
    final trial = _state?['sandboxTrialAvailable'] == true;
    final q = (_state?['quotes'] as Map?)?[plan['id']] as Map?;
    if (change && (when == null || !checkout || q == null)) return;
    final resume =
        _state?['canResume'] == true &&
        (_state?['currentPlan'] as Map?)?['id'] == plan['id'];
    if (!checkout || (!change && !resume && _state?['canStart'] != true)) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(s.servicesConfirmSubscription),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text(billingPlanName(s, plan['id'])),
              Text('${_price(plan)} / ${s.servicesBillingMonth}'),
              for (final feature in _features(s, plan)) Text(feature),
              if (trial && _state?['canStart'] == true) ...[
                Text(s.servicesTrialDuration),
                Text(
                  '${s.servicesEstimatedFirstPayment}: ${_date(_state?['estimatedFirstTrialCharge'])}',
                ),
              ],
              Text(s.servicesMonthlyRenewal),
              Text(s.serviceBillingCancelNote),
              Text(
                _state?['entitled'] == true
                    ? serviceBillingStatusLabel(s, _state?['status'])
                    : _state?['canResume'] == true
                    ? s.pending
                    : s.servicesCheckoutUnavailable,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(s.close),
            ),
          ],
        ),
      );
      return;
    }
    final accepted = await _consent(
      change
          ? "${billingPlanName(s, q?['current'])} → ${billingPlanName(s, plan['id'])}"
          : s.servicesConfirmSubscription,
      "${_price(change ? {'amountPence': q?['price']} : plan)} / ${s.servicesBillingMonth}",
      change
          ? "${s.billingDifference}: ${_price({'amountPence': q?['amount']})}\n${s.serviceBillingEffective}: ${_date(q?['action'] == 'downgrade' ? when : q?['date'])}\n${s.serviceBillingChangeNote}\n\n${s.serviceBillingTerms}"
          : s.serviceBillingTerms,
      change ? _action(s, q) : s.servicesContinueGoCardless,
      details: change
          ? null
          : '${billingPlanName(s, plan['id'])}\n${s.servicesDueToday}: \u00a30\n${trial ? '${s.servicesTrialDuration}\n${s.servicesEstimatedFirstPayment}: ${_date(_state?['estimatedFirstTrialCharge']).isEmpty ? s.servicesPaymentDatePending : _date(_state?['estimatedFirstTrialCharge'])}\n${s.servicesSandboxTrialConsent}\n' : '${s.serviceBillingRenewal}: ${s.servicesPaymentDatePending}\n'}${s.servicesDirectDebit}\n${s.servicesMonthlyRenewal}\n${s.serviceBillingCancelNote}\n\n${s.servicesCheckoutRedirect}',
    );
    if (!mounted ||
        !widget.active ||
        !accepted ||
        _busy ||
        !_canCheckout(_state)) {
      return;
    }
    if (change) {
      await _load(
        operation: () => _repo.change(plan, when!, q!['review'] as String),
      );
      return;
    }
    if (_busy) return;
    _retry?.cancel();
    setState(() {
      _busy = true;
      _error = false;
      _checkout = null;
    });
    Uri? link;
    try {
      link = await _repo.start(plan);
      if (!mounted) return;
      setState(() => _checkout = link);
      // A same-tab Web redirect unloads this page. Reconcile on return,
      // without racing navigation with another Firebase request.
      final opened = await _open(link);
      if (kIsWeb && opened) return;
      if (!mounted) return;
      final status = await _repo.status();
      if (!mounted) return;
      _publish(status);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = true);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.serviceBillingError)));
      if (link != null) setState(() => _checkout = link);
    } finally {
      _finishOperation();
    }
  }

  Future<bool> _consent(
    String title,
    String terms,
    String note,
    String action, {
    String? details,
  }) async {
    final s = mobileStrings(context);
    var accepted = false;
    return await showDialog<bool>(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
              title: Text(title),
              scrollable: true,
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(terms),
                    if (details != null) ...[
                      const SizedBox(height: 8),
                      Text(details),
                    ],
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: accepted,
                      title: Text(note),
                      onChanged: (value) =>
                          update(() => accepted = value == true),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(s.cancel),
                ),
                OutlinedButton(
                  onPressed: accepted
                      ? () => Navigator.pop(context, true)
                      : null,
                  child: Text(action),
                ),
              ],
            ),
          ),
        ) ??
        false;
  }

  Future<void> _cancel() async {
    final s = mobileStrings(context);
    final accepted = await _consent(
      s.serviceBillingCancel,
      '',
      s.serviceBillingCancelNote,
      s.serviceBillingCancel,
    );
    if (accepted && mounted) await _load(operation: _repo.cancel);
  }

  Future<bool> _open(Uri url) async {
    final s = mobileStrings(context);
    try {
      _waitingForReturn = !kIsWeb;
      if (await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_self',
      )) {
        return true;
      }
    } catch (_) {
      // Do not treat a browser navigation as a billing status change.
    }
    _waitingForReturn = false;
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.serviceBillingError)));
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final data = _state;
    final browser = _canCheckout(data);
    final management = data?['sandboxManagement'] == true;
    final active = data?['currentPlan'] as Map?;
    final next = data?['nextPlan'] as Map?;
    final grant = data?['accessGrant'] as Map?;
    final grantPlan = grant?['plan'] as Map?;
    final status = serviceBillingStatusLabel(s, data?['status']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(s.billing, style: Theme.of(context).textTheme.titleLarge),
        if (_busy) const LinearProgressIndicator(),
        if (_error)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: _busy ? null : _load,
              child: Text(s.retry),
            ),
          ),
        if (data != null) ...[
          Text(
            s.subscriptionStatus,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (active == null || data['status'] != 'pending')
            Text(
              data['status'] == 'inactive' || data['status'] == null
                  ? s.servicesNoActiveSubscription
                  : status,
            ),
          if (active != null &&
              grantPlan == null &&
              (data['entitled'] == true || data['status'] == 'pending'))
            Text(
              '${data['entitled'] == true ? s.serviceBillingCurrent : s.pending}: ${billingPlanName(s, active['id'])} · ${_price(active)} / ${s.servicesBillingMonth}',
            ),
          if (data['adjustment'] case final Map pendingCharge)
            Text(
              "${s.pending}: ${billingPlanName(s, (pendingCharge['plan'] as Map)['id'])} · ${_price({'amountPence': pendingCharge['amount']})}",
            ),
          if (next != null)
            Text(
              '${s.serviceBillingNext}: ${billingPlanName(s, next['id'])} · ${_price(next)} / ${s.serviceBillingMonthly} · ${s.serviceBillingEffective}: ${_date(data['effectiveDate'] ?? data['changeDate'])}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          if (grantPlan != null)
            Text(
              '${switch (grant?['kind']) {
                'testing' => s.serviceBillingTesting,
                'complimentary' => s.serviceBillingComplimentary,
                'promotional' => s.serviceBillingPromotion,
                'trial' => s.servicesTrialActive,
                _ => s.serviceBillingGrant,
              }}: ${billingPlanName(s, grantPlan['id'])}${grant?['kind'] == 'trial' ? '' : ' · ${_date(grant?['endsAt'])}'}',
            ),
          if (grant?['kind'] == 'trial')
            Text('${s.servicesTrialEnds}: ${_date(grant?['endsAt'])}'),
          for (final (label, key) in [
            (s.serviceBillingRenewal, 'renewalDate'),
            (s.serviceBillingEffective, 'effectiveDate'),
            (s.serviceBillingUntil, 'accessUntil'),
          ])
            if (data[key] != null) Text('$label: ${_date(data[key])}'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (management && data['canCancel'] == true)
                OutlinedButton(
                  onPressed: _busy ? null : _cancel,
                  child: Text(s.serviceBillingCancel),
                ),
              if (browser || management)
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _load(operation: _repo.refresh),
                  icon: const Icon(Icons.refresh),
                  label: Text(
                    browser ? s.serviceBillingSync : s.servicesBillingRefresh,
                  ),
                ),
              if (!browser && !management)
                OutlinedButton.icon(
                  onPressed: _busy ? null : _load,
                  icon: const Icon(Icons.refresh),
                  label: Text(s.servicesBillingRefresh),
                ),
              if (browser && _checkout != null)
                FilledButton.icon(
                  onPressed: _busy ? null : () => _open(_checkout!),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(s.serviceBillingOpen),
                ),
            ],
          ),
          if (!browser && data['entitled'] != true)
            Text(s.servicesCheckoutUnavailable),
          if (data['subscriptionStartedAt'] != null)
            Text(
              '${s.servicesSubscriptionStarted}: ${_date(data['subscriptionStartedAt'])}',
            ),
          if (data['nextPaymentAmountPence'] is int)
            Text(
              '${s.servicesNextPaymentAmount}: ${_price({'amountPence': data['nextPaymentAmountPence']})}',
            ),
          if (data['directDebit'] == true) Text(s.servicesDirectDebit),
          if (data['directDebit'] == true && data['status'] == 'pending')
            Text(
              data['subscriptionStartedAt'] == null
                  ? s.servicesAwaitingMandate
                  : s.servicesAwaitingPayment,
            ),
          if (data['directDebit'] == true &&
              (data['status'] != 'pending' ||
                  data['subscriptionStartedAt'] != null))
            Text(
              '${s.servicesAutoRenew}: ${data['autoRenew'] == true ? s.active : s.serviceBillingCancelled}',
            ),
          if (browser &&
              data['sandboxTrialAvailable'] == true &&
              data['canStart'] == true)
            Text(s.servicesSandboxTrialConsent),
          if (data['status'] == 'trial' && !management)
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _load(operation: _repo.cancelTrial),
              child: Text(s.serviceBillingCancel),
            ),
          if (data['plans'] is List)
            LayoutBuilder(
              builder: (context, constraints) {
                final horizontal =
                    widget.desktopLayout && constraints.maxWidth >= 850;
                final cards = [
                  for (final plan in directoryList(data['plans']))
                    PaperCard(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                          color:
                              (data['entitled'] == true &&
                                  (grantPlan ?? active)?['id'] == plan['id'])
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 6,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 6,
                              children: [
                                Text(
                                  billingPlanName(s, plan['id']),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(
                                  '${_price(plan)} / ${s.servicesBillingMonth}',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (data['entitled'] == true &&
                                    (grantPlan ?? active)?['id'] == plan['id'])
                                  Text(s.serviceBillingCurrent),
                                for (final feature in _features(s, plan))
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.check,
                                        size: 18,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(child: Text(feature)),
                                    ],
                                  ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 6,
                              children: [
                                if (browser &&
                                    data['canStart'] == true &&
                                    _checkout == null)
                                  FilledButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _select(plan),
                                    child: Text(
                                      data['reactivating'] == true
                                          ? s.billingReactivate
                                          : data['sandboxTrialAvailable'] ==
                                                true
                                          ? s.servicesStartFreeTrial
                                          : s.servicesSubscribe,
                                    ),
                                  ),
                                if (browser &&
                                    data['canResume'] == true &&
                                    data['directDebit'] != true &&
                                    active?['id'] == plan['id'])
                                  OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _select(active!),
                                    child: Text(s.serviceBillingResume),
                                  ),
                                if (browser &&
                                    data['canChange'] == true &&
                                    (data['quotes'] as Map?)?[plan['id']] !=
                                        null)
                                  OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _select(plan, change: true),
                                    child: Text(
                                      _action(
                                        s,
                                        (data['quotes'] as Map)[plan['id']]
                                            as Map?,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ];
                if (!horizontal || cards.isEmpty) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: cards,
                  );
                }
                // Size the row from the laid-out text, including wrapped benefits.
                return Table(
                  defaultVerticalAlignment:
                      TableCellVerticalAlignment.intrinsicHeight,
                  columnWidths: {
                    for (var i = 1; i < cards.length; i++)
                      2 * i - 1: const FixedColumnWidth(12),
                  },
                  children: [
                    TableRow(
                      children: [
                        for (var i = 0; i < cards.length; i++) ...[
                          if (i > 0) const SizedBox.shrink(),
                          cards[i],
                        ],
                      ],
                    ),
                  ],
                );
              },
            ),
          if (directoryList(data['history']) case final rows
              when rows.isNotEmpty) ...[
            Text(
              s.serviceBillingHistory,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final row in rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_price(row)),
                subtitle: Text(_date(row['date'])),
                trailing: Text(switch (row['status']) {
                  'confirmed' || 'paid_out' => s.serviceBillingSettled,
                  'failed' ||
                  'charged_back' ||
                  'customer_approval_denied' => s.serviceBillingFailed,
                  'cancelled' => s.serviceBillingCancelled,
                  _ => s.pending,
                }),
              ),
          ],
        ],
      ],
    );
  }
}
