import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../l10n/mobile_strings.dart';
import '../theme/app_profile_widgets.dart';
import '../theme/stroyka_background.dart';

String providerTypeLabel(AppLocalizations s, Object? type) => switch (type) {
  'limited_company' => s.servicesCompany,
  'training_organisation' => s.servicesTraining,
  'sole_trader' => s.servicesSoleTrader,
  'self_employed' => s.servicesSelfEmployed,
  'independent_adviser' => s.servicesAdviser,
  'administrative_assistant' => s.servicesAssistant,
  'other' => s.servicesOther,
  _ => s.servicesIndividual,
};

class ServiceProviderProfileContent extends StatefulWidget {
  const ServiceProviderProfileContent({
    super.key,
    required this.data,
    required this.services,
    required this.contacts,
    required this.photos,
    required this.reviews,
    this.ownerStatus,
    this.privateDetails,
  });

  final Map<String, dynamic> data;
  final List<String> services;
  final Widget contacts, photos, reviews;
  final Widget? ownerStatus, privateDetails;

  @override
  State<ServiceProviderProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends State<ServiceProviderProfileContent> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final data = widget.data;
    final location = data['location'];
    final town =
        (data['townCity'] ?? (location is Map ? location['townCity'] : null))
            as String? ??
        '';
    final rating = data['rating'];
    final count = data['reviewCount'];
    Text heading(String value) =>
        Text(value, style: Theme.of(context).textTheme.titleMedium);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (widget.ownerStatus != null) widget.ownerStatus!,
        StroykaSurface(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.star_outline, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  rating is num && count is num && count > 0
                      ? '${rating.toStringAsFixed(1)} / 5 ($count)'
                      : s.servicesReviewsEmpty,
                ),
              ),
            ],
          ),
        ),
        DefaultTabController(
          length: 4,
          child: StroykaTabBar(
            labels: [s.info, s.contacts, s.photos, s.servicesReviews],
            margin: EdgeInsets.zero,
            onTap: (index) => setState(() => _tab = index),
          ),
        ),
        StroykaSurface(
          child: switch (_tab) {
            1 => widget.contacts,
            2 => widget.photos,
            3 => widget.reviews,
            _ => Column(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading(s.about),
                if (data['bio'] case final String value when value.isNotEmpty)
                  Text(value),
                if (town.isNotEmpty) Text('${s.townCity}: $town'),
                if (data['spokenLanguages'] case final String value
                    when value.isNotEmpty)
                  Text('${s.servicesLanguages}: $value'),
                if (data['online'] == true) Text(s.servicesOnline),
                if (data['inPerson'] == true) Text(s.servicesInPerson),
                if (widget.services.isNotEmpty) ...[
                  const Divider(),
                  heading(s.servicesSelect),
                  for (final service in widget.services) Text(service),
                ],
                if (data['professionalInfo'] case final String value
                    when value.isNotEmpty) ...[
                  const Divider(),
                  heading(s.servicesProfessional),
                  Text(value),
                ],
                if (widget.privateDetails != null) widget.privateDetails!,
              ],
            ),
          },
        ),
      ],
    );
  }
}
