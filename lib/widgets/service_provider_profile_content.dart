import '../web_app/widgets/web_panel.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../l10n/mobile_strings.dart';
import '../theme/app_profile_widgets.dart';
import '../services/service_directory_repository.dart';
import '../theme/stroyka_background.dart';
import 'service_provider_documents.dart';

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
    this.onAddress,
    this.privateDetails,
    this.infoEditor,
    this.initialTab = 0,
    this.onTabChanged,
  });

  final Map<String, dynamic> data;
  final List<String> services;
  final Widget contacts, photos, reviews;
  final Widget? ownerStatus, privateDetails;
  final Widget? infoEditor;
  final VoidCallback? onAddress;
  final int initialTab;
  final ValueChanged<int>? onTabChanged;

  @override
  State<ServiceProviderProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends State<ServiceProviderProfileContent> {
  late int _tab = widget.initialTab;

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
    Widget item(String value) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('•  '),
        Expanded(child: Text(value)),
      ],
    );
    Widget heading(String value) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        value,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
    final contacts = data['contacts'] as Map? ?? const {};
    final details = data['professionalDetails'] as Map? ?? const {};
    final info =
        widget.infoEditor ??
        Column(
          spacing: 4,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (data['bio'] case final String value when value.isNotEmpty) ...[
              heading(s.about),
              Text(value),
            ],
            if (town.isNotEmpty || contacts['businessAddress'] != null) ...[
              heading(s.location),
              _contactText(
                context,
                contacts['businessAddress']?.toString() ?? town,
                widget.onAddress,
              ),
            ],
            if (data['spokenLanguages'] case final String value
                when value.isNotEmpty) ...[
              heading(s.servicesLanguages),
              Text(value),
            ],
            if (data['online'] == true || data['inPerson'] == true)
              heading(s.servicesDelivery),
            if (data['online'] == true) item(s.servicesOnline),
            if (data['inPerson'] == true) item(s.servicesInPerson),
            if (widget.services.isNotEmpty) ...[
              const Divider(),
              heading(s.servicesProvided),
              for (final service in widget.services) item(service),
            ],
            if ((data['professionalInfo'] is String &&
                    (data['professionalInfo'] as String).isNotEmpty) ||
                details.isNotEmpty) ...[
              const Divider(),
              heading(s.servicesProfessionalHeading),
            ],
            if (data['professionalInfo'] case final String value
                when value.isNotEmpty)
              Text(value),
            if (details.isNotEmpty) ...[
              for (final entry in <String, String>{
                'companyNumber': s.servicesCompanyNumber,
                'professionalMembership': s.servicesMembership,
                'registrationAuthority': s.servicesRegistrationAuthority,
                'licenceNumber': s.servicesLicenceNumber,
                'qualifications': s.qualifications,
                'professionalInsurance': s.servicesInsurance,
              }.entries)
                if (details[entry.key] case final String value
                    when value.isNotEmpty)
                  Text('${entry.value}: $value'),
              if (details['certificates'] case final String value
                  when value.isNotEmpty) ...[
                heading(s.certificates),
                Text(value),
              ],
            ],
            if (data['professionalDocuments'] is List &&
                (data['professionalDocuments'] as List).isNotEmpty) ...[
              const Divider(),
              heading(s.servicesDocumentsHeading),
              Text(s.servicesDocumentSelfReported),
              for (final doc
                  in (data['professionalDocuments'] as List).whereType<Map>())
                if ((doc['name'] ?? '').toString().isNotEmpty)
                  Text(
                    [
                          documentKinds(s)[doc['kind']],
                          doc['name'],
                          doc['issuer'],
                          doc['issued'],
                          doc['expires'],
                        ]
                        .where(
                          (value) =>
                              value != null && value.toString().isNotEmpty,
                        )
                        .join(' · '),
                  ),
            ],
            if (widget.privateDetails != null) widget.privateDetails!,
          ],
        );
    if (kIsWeb &&
        widget.infoEditor == null &&
        widget.ownerStatus == null &&
        widget.privateDetails == null) {
      Widget section(String title, Widget child) => WebPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [heading(title), child],
        ),
      );
      final main = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 18,
        children: [
          if (rating is num && count is num && count > 0)
            WebPanel(
              child: Row(
                children: [
                  const Icon(Icons.star, color: Color(0xFFA55B00)),
                  const SizedBox(width: 8),
                  Text(
                    rating.toStringAsFixed(1) +
                        ' / 5 (' +
                        count.toString() +
                        ')',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          section(s.info, info),
          section(s.photos, widget.photos),
          WebPanel(child: widget.reviews),
        ],
      );
      final side = section(s.contacts, widget.contacts);
      return LayoutBuilder(
        builder: (ctx, box) => box.maxWidth >= 840
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: main),
                  const SizedBox(width: 22),
                  Expanded(flex: 3, child: side),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  ...main.children.take(main.children.length - 2),
                  side,
                  ...main.children.skip(main.children.length - 2),
                ],
              ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (widget.ownerStatus != null) widget.ownerStatus!,
        if (rating is num && count is num && count > 0)
          StroykaSurface(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.star_outline, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${rating.toStringAsFixed(1)} / 5 ($count)'),
                ),
              ],
            ),
          ),
        DefaultTabController(
          length: 4,
          initialIndex: _tab,
          child: StroykaTabBar(
            labels: [s.info, s.contacts, s.photos, s.servicesReviews],
            margin: EdgeInsets.zero,
            onTap: (index) {
              setState(() => _tab = index);
              widget.onTabChanged?.call(index);
            },
          ),
        ),
        StroykaSurface(
          child: Material(
            type: MaterialType.transparency,
            child: switch (_tab) {
              1 => widget.contacts,
              2 => widget.photos,
              3 => widget.reviews,
              _ => info,
            },
          ),
        ),
      ],
    );
  }
}

/// The public view receives only the server's consent-filtered contacts.
/// The owner can also see their saved private information, clearly marked.
class ServiceProviderContacts extends StatelessWidget {
  const ServiceProviderContacts({
    super.key,
    required this.data,
    this.owner,
    this.onOpen,
  });
  final void Function(DirectoryContact, Uri)? onOpen;

  final Map<String, dynamic> data;
  final Map<String, dynamic>? owner;

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final contacts = data['contacts'] as Map? ?? const {};
    final location = data['location'] as Map? ?? const {};
    final private = owner;
    final links = directoryContacts(contacts);
    final rows = <(String, String, bool, VoidCallback?)>[];
    void add(String label, Object? value, [bool hidden = false]) {
      if (value is String && value.trim().isNotEmpty) {
        final key = {
          s.servicesTelephone: DirectoryContact.call,
          s.servicesBusinessEmail: DirectoryContact.email,
          s.servicesWebsite: DirectoryContact.website,
          s.servicesContactAddress: DirectoryContact.address,
        }[label];
        final uri = links[key];
        rows.add((
          label,
          value.trim(),
          hidden,
          private == null &&
                  !hidden &&
                  onOpen != null &&
                  key != null &&
                  uri != null
              ? () => onOpen!(key, uri)
              : null,
        ));
      }
    }

    for (final (key, label) in [
      ('telephone', s.servicesTelephone),
      ('businessEmail', s.servicesBusinessEmail),
      ('website', s.servicesWebsite),
    ]) {
      add(
        label,
        private?[key] ?? contacts[key],
        private != null && contacts[key] == null,
      );
    }
    if (private != null) {
      final address =
          [private['address'], private['townCity'], private['postcode']]
              .whereType<String>()
              .map((value) => value.trim())
              .where((value) => value.isNotEmpty)
              .toList();
      if (address.isNotEmpty) {
        add(
          s.servicesContactAddress,
          [...address, 'United Kingdom'].join(', '),
          private['publishAddress'] != true,
        );
      }
    } else {
      add(s.servicesContactAddress, contacts['businessAddress']);
      if (contacts['businessAddress'] == null) {
        add(s.townCity, location['townCity'] ?? data['townCity']);
        add(s.postcode, location['postcodeOutward']);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (rows.isEmpty) Text(s.noContacts),
        for (final (label, value, hidden, open) in rows)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              _contactText(context, value, open),
              if (hidden)
                Text(
                  s.servicesOwnerPrivate,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
      ],
    );
  }
}

Widget _contactText(BuildContext context, String value, VoidCallback? open) =>
    open == null
    ? SelectableText(value)
    : Semantics(
        link: true,
        child: InkWell(
          onTap: open,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ),
      );
