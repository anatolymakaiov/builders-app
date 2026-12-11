enum ServiceTaxonomyType {
  category,
  subcategory,
  service,
  course,
  qualification,
  assessment,
  test,
  cardApplicationAssistance,
  cardRenewalAssistance,
  administrativeSupport;

  static ServiceTaxonomyType fromId(String id) => switch (id) {
        'card_application_assistance' => cardApplicationAssistance,
        'card_renewal_assistance' => cardRenewalAssistance,
        'administrative_support' => administrativeSupport,
        _ => values.byName(id),
      };
}

class ServiceTaxonomyEntry {
  ServiceTaxonomyEntry.fromJson(Map<String, dynamic> data)
      : id = data['id'] as String,
        parentId = data['parentId'] as String?,
        rootId = data['rootId'] as String,
        name = data['name'] as String,
        type = ServiceTaxonomyType.fromId(data['type'] as String),
        aliases = List.unmodifiable((data['aliases'] as List).cast<String>()),
        active = data['active'] as bool,
        displayOrder = data['displayOrder'] as int,
        labels = Map.unmodifiable(
            (data['labels'] as Map?)?.cast<String, String>() ?? const {}),
        officialCode = data['officialCode'] as String?,
        codeSystem = data['codeSystem'] as String?,
        level = data['level'] as String?,
        awardingOrganisation = data['awardingOrganisation'] as String?,
        sourceUrl = data['sourceUrl'] as String?,
        lastChecked = data['lastChecked'] as String?,
        replacementId = data['replacementId'] as String?,
        policy = data['policy'] as String?,
        icon = data['icon'] as String?;

  final String id;
  final String? parentId;
  final String rootId;
  final String name;
  final ServiceTaxonomyType type;
  final List<String> aliases;
  final bool active;
  final int displayOrder;
  final Map<String, String> labels;
  final String? officialCode;
  final String? codeSystem;
  final String? level;
  final String? awardingOrganisation;
  final String? sourceUrl;
  final String? lastChecked;
  final String? replacementId;
  final String? policy;
  final String? icon;

  String label(String locale) {
    if (type != ServiceTaxonomyType.category &&
        type != ServiceTaxonomyType.subcategory) {
      return name;
    }
    return labels[locale.split(RegExp('[-_]')).first] ?? name;
  }
}

class ServiceTaxonomyPage {
  ServiceTaxonomyPage.fromJson(Map<String, dynamic> data)
      : items = List.unmodifiable((data['items'] as List).map((item) =>
            ServiceTaxonomyEntry.fromJson(
                Map<String, dynamic>.from(item as Map)))),
        nextCursor = data['nextCursor'] as String?;

  final List<ServiceTaxonomyEntry> items;
  final String? nextCursor;
}

enum ServiceTaxonomyProposalStatus {
  pending,
  approved,
  merged,
  rejected,
  clarification
}

class ServiceTaxonomyProposal {
  const ServiceTaxonomyProposal({
    required this.name,
    required this.categoryId,
    this.explanation,
    this.sourceUrl,
    this.qualificationCode,
  });

  final String name;
  final String categoryId;
  final String? explanation;
  final String? sourceUrl;
  final String? qualificationCode;

  Map<String, dynamic> toJson() => {
        'name': name,
        'categoryId': categoryId,
        if (explanation != null) 'explanation': explanation,
        if (sourceUrl != null) 'sourceUrl': sourceUrl,
        if (qualificationCode != null) 'qualificationCode': qualificationCode,
      };
}

class ServiceTaxonomyProposalResult {
  ServiceTaxonomyProposalResult.fromJson(Map<String, dynamic> data)
      : id = data['id'] as String,
        status = ServiceTaxonomyProposalStatus.values
            .byName(data['status'] as String),
        catalogEntryId = data['catalogEntryId'] as String?;

  final String id;
  final ServiceTaxonomyProposalStatus status;
  final String? catalogEntryId;
}
