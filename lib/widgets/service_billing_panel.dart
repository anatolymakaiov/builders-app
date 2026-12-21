import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
  return 'GBP ${pence % 100 == 0 ? pence ~/ 100 : (pence / 100).toStringAsFixed(2)}';
}

List<String> _features(AppLocalizations s, Map plan) {
  final features = plan['features'] as Map? ?? {};
  return [
    if (features['listing'] == true) s.serviceBillingListing,
    if (features['gallery'] == true) s.serviceBillingGallery,
    if (features['statistics'] == true) s.serviceReviewStats,
    if (features['sponsored'] == true) s.serviceBillingSponsored,
  ];
}

class ServiceBillingPanel extends StatefulWidget {
  const ServiceBillingPanel({
    super.key,
    this.repository,
    this.allowBrowserCheckout =
        kIsWeb || ServiceBillingRepository.internalNativeSandbox,
    this.preferredPlanId,
    this.onPlanPreferred,
    this.onStatusChanged,
    this.desktopLayout = false,
  });
  final ServiceBillingRepository? repository;
  final bool allowBrowserCheckout;
  final bool desktopLayout;
  final String? preferredPlanId;
  final Future<bool> Function(String)? onPlanPreferred;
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_busy) {
        _refreshOnResume = true;
        return;
      }
      _load(
        operation:
            _state?['sandboxManagement'] == true &&
                _state?['status'] == 'pending'
            ? _repo.refresh
            : _repo.status,
      );
    }
  }

  Future<void> _load({
    Future<Map<String, dynamic>> Function()? operation,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = false;
      _checkout = null;
    });
    try {
      var data = await (operation ?? _repo.status)();
      if (operation == null &&
          data['sandboxManagement'] == true &&
          data['status'] == 'pending') {
        data = await _repo.refresh();
      }
      if (mounted) {
        setState(() => _state = data);
        widget.onStatusChanged?.call(data);
      }
    } catch (error) {
      if (!mounted) return;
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
      _finishOperation();
    }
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

  Future<void> _select(Map plan, {bool change = false}) async {
    final s = mobileStrings(context);
    final when = _state?['changeDate'] as String?;
    final trial = _state?['sandboxTrialAvailable'] == true;
    if (change && when == null) return;
    final accepted = await _consent(
      change ? billingPlanName(s, plan['id']) : s.servicesConfirmSubscription,
      '${_price(plan)} / ${s.serviceBillingMonthly}',
      change
          ? '${s.serviceBillingEffective}: ${_date(when)}\n${s.serviceBillingChangeNote}\n\n${s.serviceBillingTerms}'
          : s.serviceBillingTerms,
      change ? s.serviceBillingChange : s.servicesContinueGoCardless,
      details: change
          ? null
          : '${billingPlanName(s, plan['id'])}\n${s.servicesDueToday}: GBP 0\n${trial ? '${s.servicesTrialDuration}\n${s.servicesEstimatedFirstPayment}: ${_date(_state?['estimatedFirstTrialCharge']).isEmpty ? s.servicesPaymentDatePending : _date(_state?['estimatedFirstTrialCharge'])}\n${s.servicesSandboxTrialConsent}\n' : '${s.serviceBillingRenewal}: ${s.servicesPaymentDatePending}\n'}${s.servicesDirectDebit}\n${s.servicesMonthlyRenewal}\n${s.serviceBillingCancelNote}\n\n${s.servicesCheckoutRedirect}',
    );
    if (!mounted || !accepted) return;
    if (change) {
      await _load(operation: () => _repo.change(plan, when!));
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = false;
      _checkout = null;
    });
    Uri? link;
    try {
      link = await _repo.start(plan);
      final status = await _repo.status();
      if (mounted) {
        setState(() {
          _state = status;
          _checkout = link;
        });
        widget.onStatusChanged?.call(status);
        if (kIsWeb || ServiceBillingRepository.internalNativeSandbox) {
          await _open(link);
        }
      }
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

  Future<void> _startTrial(Map plan) async {
    final s = mobileStrings(context);
    if (await _consent(
          billingPlanName(s, plan['id']),
          '${_price(plan)} / ${s.serviceBillingMonthly}',
          s.servicesTrialConsent,
          s.servicesStartTrial,
        ) &&
        mounted) {
      await _load(operation: () => _repo.startTrial(plan));
    }
  }

  Future<void> _prefer(String id) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPlanPreferred?.call(id);
    } finally {
      if (mounted) setState(() => _busy = false);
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

  Future<void> _open(Uri url) async {
    final s = mobileStrings(context);
    try {
      if (await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_self',
      )) {
        return;
      }
    } catch (_) {
      // Do not treat a browser navigation as a billing status change.
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.serviceBillingError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final data = _state;
    final browser =
        widget.allowBrowserCheckout && data?['sandboxCheckout'] == true;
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
        if (browser || management) Text(s.serviceBillingSandbox),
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
          Text(status, style: Theme.of(context).textTheme.titleMedium),
          if (active != null && grantPlan == null)
            Text(
              '${data['entitled'] == true ? s.serviceBillingCurrent : s.servicesPreferredPlan}: ${billingPlanName(s, active['id'])} · ${_price(active)} / ${s.serviceBillingMonthly}',
            ),
          if (next != null)
            Text(
              '${s.serviceBillingNext}: ${billingPlanName(s, next['id'])} · ${_price(next)} / ${s.serviceBillingMonthly}',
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
          if (!browser &&
              data['entitled'] != true &&
              !(kIsWeb && data['canStartTrial'] == true))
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
          if (data['directDebit'] == true)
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
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                          color:
                              widget.preferredPlanId == plan['id'] ||
                                  (data['entitled'] == true &&
                                      (grantPlan ?? active)?['id'] ==
                                          plan['id'])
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
                                  '${_price(plan)} / ${s.serviceBillingMonthly}',
                                ),
                                if (data['entitled'] == true &&
                                    (grantPlan ?? active)?['id'] == plan['id'])
                                  Text(s.serviceBillingCurrent),
                                if (widget.preferredPlanId == plan['id'])
                                  Text(s.servicesPreferredPlan),
                                for (final feature in _features(s, plan))
                                  Text(feature),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 6,
                              children: [
                                if (kIsWeb &&
                                    !browser &&
                                    data['canStartTrial'] == true)
                                  OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _startTrial(plan),
                                    child: Text(s.servicesStartTrial),
                                  ),
                                if (!browser &&
                                    (!widget.allowBrowserCheckout ||
                                        data['canStartTrial'] != true) &&
                                    widget.onPlanPreferred != null &&
                                    plan['id'] is String)
                                  OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _prefer(plan['id'] as String),
                                    child: Text(s.servicesPreferredPlan),
                                  ),
                                if (browser && data['canStart'] == true)
                                  FilledButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _select(plan),
                                    child: Text(
                                      data['sandboxTrialAvailable'] == true
                                          ? s.servicesStartFreeTrial
                                          : s.servicesSubscribe,
                                    ),
                                  ),
                                if (browser &&
                                    data['canResume'] == true &&
                                    active?['id'] == plan['id'])
                                  OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _select(active!),
                                    child: Text(s.serviceBillingResume),
                                  ),
                                if (browser &&
                                    data['canChange'] == true &&
                                    active?['id'] != plan['id'])
                                  OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _select(plan, change: true),
                                    child: Text(s.serviceBillingChange),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ];
                return horizontal
                    ? IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final card in cards) Expanded(child: card),
                          ],
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: cards,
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
