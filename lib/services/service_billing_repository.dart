import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'service_taxonomy_repository.dart';

class ServiceBillingRepository {
  // Store binaries do not opt in. The callable still verifies the account
  // and the server's own Sandbox access list on every payment operation.
  static const internalNativeSandbox =
      !kIsWeb && String.fromEnvironment('STROYKA_DISTRIBUTION') == 'direct';
  static const checkoutChannel = kIsWeb || internalNativeSandbox;

  static bool checkoutAvailable(Map? status, {required bool enabled}) {
    if (!enabled || status == null) return false;
    if (status['sandboxCheckout'] == true) return true;
    // Older Web status responses may lack Origin. Never override a native denial.
    return !internalNativeSandbox &&
        status['sandboxManagement'] == true &&
        status['sandbox'] == true;
  }

  ServiceBillingRepository({TaxonomyCall? call})
    : _call =
          call ??
          ((name, payload) async => Map<String, dynamic>.from(
            (await FirebaseFunctions.instance
                        .httpsCallable(name)
                        .call<dynamic>(payload))
                    .data
                as Map,
          ));
  final TaxonomyCall _call;

  Map<String, dynamic> get _testContext => {
    if (internalNativeSandbox) 'nativeSandboxTest': true,
  };

  Map<String, dynamic>? _lastStatus;
  DateTime? _readAt;
  Map<String, dynamic>? get recentStatus =>
      _readAt != null && DateTime.now().difference(_readAt!).inSeconds < 30
      ? _lastStatus
      : null;
  void remember(Map<String, dynamic> data) {
    _lastStatus = data;
    _readAt = DateTime.now();
  }

  Future<Map<String, dynamic>>? _reading;
  Future<Map<String, dynamic>> status() =>
      _reading ??= _call('getServiceProviderBilling', _testContext)
          .timeout(const Duration(seconds: 10))
          .then((data) {
            remember(data);
            return data;
          })
          .whenComplete(() => _reading = null);
  Future<Map<String, dynamic>> startTrial(Map plan) => _call(
    'startServiceProviderTrial',
    {'planId': plan['id'], 'version': plan['version'], 'accepted': true},
  );
  Future<Map<String, dynamic>> cancelTrial() =>
      _call('cancelServiceProviderTrial', {});
  Future<Map<String, dynamic>>? _pendingRefresh;

  Future<Map<String, dynamic>> refresh() => _pendingRefresh ??= _refreshOnce()
      .whenComplete(() => _pendingRefresh = null);

  Future<Map<String, dynamic>> _refreshOnce() async {
    try {
      return await _call('refreshServiceProviderSandboxBilling', _testContext);
    } on FirebaseFunctionsException catch (error) {
      // A concurrent webhook or another tab holds the provider billing lease.
      if (error.code != 'aborted') rethrow;
      return status();
    }
  }

  Future<Map<String, dynamic>> cancel() =>
      _call('cancelServiceProviderSandboxBilling', _testContext);

  Future<Uri> start(Map plan) async {
    final result = await _call('startServiceProviderSandboxBilling', {
      ..._testContext,
      'planId': plan['id'],
      'version': plan['version'],
      'accepted': true,
    });
    final url = Uri.parse(result['checkoutUrl'] as String);
    if (!url.hasAuthority ||
        url.scheme != 'https' ||
        url.host != 'pay-sandbox.gocardless.com' ||
        url.userInfo.isNotEmpty ||
        url.port != 443 ||
        url.path.isEmpty ||
        url.path == '/' ||
        url.authority.contains('@')) {
      throw const FormatException('Unexpected checkout host');
    }
    return url;
  }

  Future<Map<String, dynamic>> change(Map plan, String date, String review) =>
      _call('changeServiceProviderSandboxPlan', {
        ..._testContext,
        'planId': plan['id'],
        'version': plan['version'],
        'date': date,
        'review': review,
        'accepted': true,
      });

  Future<void> admin(Map<String, dynamic> input) async =>
      _call('setServiceProviderBillingAdmin', input);
}
