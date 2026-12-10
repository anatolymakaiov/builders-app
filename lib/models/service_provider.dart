/// Reserved server-authorized role. It is not a registration choice yet.
const serviceProviderRole = 'service_provider';

enum ServiceProviderType {
  individualSpecialist('individual_specialist'),
  independentAdviser('independent_adviser'),
  administrativeAssistant('administrative_assistant'),
  selfEmployed('self_employed'),
  soleTrader('sole_trader'),
  limitedCompany('limited_company'),
  trainingOrganisation('training_organisation'),
  other('other');

  const ServiceProviderType(this.id);
  final String id;
}

enum ServiceProviderPublicationState { draft, pending, published, suspended }

/// Service IDs are opaque, canonical catalog IDs; the catalog is a later phase.
class ServiceProviderProfile {
  const ServiceProviderProfile({
    required this.providerId,
    required this.providerType,
    required this.displayName,
    this.bio = '',
    this.serviceIds = const [],
    this.location,
  });

  final String providerId;
  final ServiceProviderType providerType;
  final String displayName;
  final String bio;
  final List<String> serviceIds;
  final ServiceProviderArea? location;
}

/// The public contract holds only a general area, never a home address or pin.
class ServiceProviderArea {
  const ServiceProviderArea({
    required this.countryCode,
    required this.townCity,
    this.postcodeOutward = '',
  });

  final String countryCode;
  final String townCity;
  final String postcodeOutward;
}

class PrivateServiceProviderAccount {
  const PrivateServiceProviderAccount({
    required this.profile,
    required this.publicationState,
    this.entitlementRef,
    this.reviewSummaryRef,
  });

  final ServiceProviderProfile profile;
  final ServiceProviderPublicationState publicationState;

  /// References carry no authority or payment credentials. Use server stores.
  final String? entitlementRef;
  final String? reviewSummaryRef;
}

class PublicServiceProviderProfile {
  const PublicServiceProviderProfile({required this.profile});

  /// Only published records from the dedicated projection belong here.
  final ServiceProviderProfile profile;
}
