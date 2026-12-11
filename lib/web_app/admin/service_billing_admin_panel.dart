import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/mobile_strings.dart';
import '../../services/service_billing_repository.dart';
import '../../widgets/service_billing_panel.dart';

class ServiceBillingAdminPanel extends StatefulWidget {
  const ServiceBillingAdminPanel(
      {super.key,
      this.providerId,
      this.priceOnly = false,
      this.grantsOnly = false,
      this.planFeatures = const {},
      this.onSaved});

  final String? providerId;
  final bool priceOnly, grantsOnly;
  final Map<String, Map<String, dynamic>> planFeatures;
  final VoidCallback? onSaved;

  @override
  State<ServiceBillingAdminPanel> createState() => _AdminBillingState();
}

class _AdminBillingState extends State<ServiceBillingAdminPanel> {
  static const _plans = [
    'service_basic',
    'service_professional',
    'service_featured'
  ];
  final _repo = ServiceBillingRepository();
  late final _uid = TextEditingController(text: widget.providerId);
  final _reason = TextEditingController();
  final _start = TextEditingController(), _end = TextEditingController();
  final _amount = TextEditingController();
  late String _operation = widget.priceOnly ? 'price' : 'grant';
  String _plan = _plans.first, _kind = 'testing';
  final _featurePatch = <String, bool>{};
  bool _busy = false;
  bool get _catalogue => _operation == 'price' || _operation == 'features';
  bool _feature(String key) =>
      _featurePatch[key] ?? (widget.planFeatures[_plan]?[key] == true);

  @override
  void dispose() {
    for (final controller in [_uid, _reason, _start, _end, _amount]) {
      controller.dispose();
    }
    super.dispose();
  }

  int? _date(String text) {
    final value = text.trim();
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return null;
    final date = DateTime.tryParse('${value}T00:00:00Z');
    return date?.toIso8601String().split('T').first == value
        ? date?.millisecondsSinceEpoch
        : null;
  }

  Future<void> _save() async {
    final s = mobileStrings(context);
    final startsAt = _date(_start.text), endsAt = _date(_end.text);
    final amount = int.tryParse(_amount.text.trim());
    if (_reason.text.trim().isEmpty ||
        (!_catalogue && _uid.text.trim().isEmpty) ||
        (_operation == 'grant' &&
            (startsAt == null || endsAt == null || endsAt <= startsAt)) ||
        (_operation == 'price' && amount == null)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.serviceBillingError)));
      return;
    }
    setState(() => _busy = true);
    try {
      await _repo.admin({
        'type': _operation,
        'reason': _reason.text.trim(),
        if (!_catalogue) 'providerId': _uid.text.trim(),
        if (_operation == 'grant' || _catalogue) 'planId': _plan,
        if (_operation == 'grant') ...{
          'kind': _kind,
          'startsAt': startsAt,
          'endsAt': endsAt
        },
        if (_operation == 'price') 'amountPence': amount,
        if (_operation == 'features')
          'features': {
            'listing': true,
            for (final key in ['gallery', 'statistics', 'sponsored'])
              key: _feature(key),
          },
      });
      if (mounted) {
        _reason.clear();
        setState(_featurePatch.clear);
        widget.onSaved?.call();
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.save)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.serviceBillingError)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _select(String value, Map<String, String> values,
          ValueChanged<String> onChanged) =>
      DropdownButtonFormField<String>(
          key: ValueKey(values.keys.first),
          initialValue: value,
          isExpanded: true,
          items: [
            for (final item in values.entries)
              DropdownMenuItem(
                  value: item.key,
                  child: Text(item.value, overflow: TextOverflow.ellipsis))
          ],
          onChanged: _busy
              ? null
              : (value) {
                  if (value != null) onChanged(value);
                });

  Widget _field(TextEditingController controller, String label,
          {int max = 80, bool numeric = false}) =>
      TextField(
          controller: controller,
          enabled: !_busy,
          maxLength: max,
          keyboardType: numeric ? TextInputType.number : null,
          inputFormatters:
              numeric ? [FilteringTextInputFormatter.digitsOnly] : null,
          decoration: InputDecoration(labelText: label, counterText: ''));

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
            child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 550),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [
                        _select(
                            _operation,
                            {
                              if (!widget.priceOnly) ...{
                                'grant': s.serviceBillingGrantAction,
                                'revoke': s.serviceBillingRevoke,
                                'suspend': s.serviceBillingSuspend,
                                'restore': s.serviceBillingRestore,
                              },
                              if (!widget.grantsOnly &&
                                  widget.providerId == null) ...{
                                'price': s.serviceBillingPrice,
                                'features': s.serviceAdminPlanFeatures,
                              },
                            },
                            (value) => setState(() => _operation = value)),
                        if (!_catalogue && widget.providerId == null)
                          _field(_uid, s.serviceBillingProviderId, max: 128),
                        if (_operation == 'grant' || _catalogue)
                          _select(
                              _plan,
                              {
                                for (final plan in _plans)
                                  plan: billingPlanName(s, plan)
                              },
                              (value) => setState(() {
                                    _plan = value;
                                    _featurePatch.clear();
                                  })),
                        if (_operation == 'features' &&
                            widget.planFeatures.containsKey(_plan))
                          for (final (key, label) in [
                            ('gallery', s.serviceBillingGallery),
                            ('statistics', s.serviceReviewStats),
                            ('sponsored', s.serviceBillingSponsored)
                          ])
                            SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                value: _feature(key),
                                title: Text(label),
                                onChanged: _busy ||
                                        _plan == _plans.first ||
                                        (key == 'sponsored' &&
                                            _plan != _plans.last)
                                    ? null
                                    : (value) => setState(
                                        () => _featurePatch[key] = value)),
                        if (_operation == 'price')
                          _field(_amount, s.serviceBillingPence,
                              numeric: true, max: 7),
                        if (_operation == 'grant') ...[
                          _select(
                              _kind,
                              {
                                'complimentary': s.serviceBillingComplimentary,
                                'promotional': s.serviceBillingPromotion,
                                'testing': s.serviceBillingTesting
                              },
                              (value) => setState(() => _kind = value)),
                          _field(_start, s.serviceBillingStartDate, max: 10),
                          _field(_end, s.serviceBillingEndDate, max: 10),
                        ],
                        _field(_reason, s.serviceReviewReason, max: 300),
                        Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton(
                                onPressed: _busy ||
                                        (_operation == 'features' &&
                                            !widget.planFeatures
                                                .containsKey(_plan))
                                    ? null
                                    : _save,
                                child: Text(s.save))),
                      ]),
                ))));
  }
}
