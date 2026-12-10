import 'package:cloud_firestore/cloud_firestore.dart';

class Job {
  final String id;

  final String title;
  final String trade;
  final String site;
  final String siteId;
  final String canonicalRoleId;
  final String canonicalRoleName;
  final String originalEmployerInput;

  final String location;
  final String street;
  final String addressLine2;
  final String addressLine3;
  final String city;
  final String postcode;
  final String county;
  final String country;

  final double rate;

  final double lat;
  final double lng;

  final String description;
  final String responsibilities;
  final String candidateRequirements;
  final String requiredDocuments;
  final String additionalInformation;

  final String companyName;
  final String? companyLogo;

  final List<String> photos;

  /// hourly / price / negotiable
  final String jobType;

  final String duration;
  final String weeklyHours;
  final DateTime? startDate;
  final String employmentType;

  /// 🔥 FIX: теперь НЕ nullable
  final String ownerId;

  final int applicantsCount;
  final DateTime? createdAt;
  final DateTime? postedAt;
  final String status;
  final String moderationStatus;
  final String moderationReason;
  final bool active;
  final bool deleted;
  final bool employerDeleted;
  final bool companyDeleted;

  /// 🔥 NEW (КРИТИЧНО ДЛЯ БРИГАД)
  final int positions;
  final int filledPositions;

  Job({
    required this.id,
    required this.title,
    required this.trade,
    required this.site,
    this.siteId = '',
    this.canonicalRoleId = "",
    this.canonicalRoleName = "",
    this.originalEmployerInput = "",
    required this.location,
    required this.street,
    this.addressLine2 = "",
    this.addressLine3 = "",
    required this.city,
    required this.postcode,
    this.county = "",
    this.country = "United Kingdom",
    required this.rate,
    required this.lat,
    required this.lng,
    required this.description,
    this.responsibilities = "",
    this.candidateRequirements = "",
    this.requiredDocuments = "",
    this.additionalInformation = "",
    required this.companyName,
    this.companyLogo,
    required this.photos,
    required this.jobType,
    required this.duration,
    this.weeklyHours = "",
    this.startDate,
    required this.employmentType,
    required this.ownerId,
    this.applicantsCount = 0,
    this.createdAt,
    this.postedAt,
    this.status = "active",
    this.moderationStatus = "",
    this.moderationReason = "",
    this.active = true,
    this.deleted = false,
    this.employerDeleted = false,
    this.companyDeleted = false,

    /// 🔥 NEW
    this.positions = 1,
    this.filledPositions = 0,
  });

  Job copyWith({
    String? companyName,
    String? companyLogo,
    String? ownerId,
    double? rate,
    String? jobType,
    String? duration,
    DateTime? startDate,
    String? status,
    String? moderationStatus,
    bool? active,
    bool? deleted,
    bool? employerDeleted,
    bool? companyDeleted,
  }) {
    return Job(
      id: id,
      title: title,
      trade: trade,
      site: site,
      siteId: siteId,
      canonicalRoleId: canonicalRoleId,
      canonicalRoleName: canonicalRoleName,
      originalEmployerInput: originalEmployerInput,
      location: location,
      street: street,
      addressLine2: addressLine2,
      addressLine3: addressLine3,
      city: city,
      postcode: postcode,
      county: county,
      country: country,
      rate: rate ?? this.rate,
      lat: lat,
      lng: lng,
      description: description,
      responsibilities: responsibilities,
      candidateRequirements: candidateRequirements,
      requiredDocuments: requiredDocuments,
      additionalInformation: additionalInformation,
      companyName: companyName ?? this.companyName,
      companyLogo: companyLogo ?? this.companyLogo,
      photos: photos,
      jobType: jobType ?? this.jobType,
      duration: duration ?? this.duration,
      weeklyHours: weeklyHours,
      startDate: startDate ?? this.startDate,
      employmentType: employmentType,
      ownerId: ownerId ?? this.ownerId,
      applicantsCount: applicantsCount,
      createdAt: createdAt,
      postedAt: postedAt,
      status: status ?? this.status,
      moderationStatus: moderationStatus ?? this.moderationStatus,
      moderationReason: moderationReason,
      active: active ?? this.active,
      deleted: deleted ?? this.deleted,
      employerDeleted: employerDeleted ?? this.employerDeleted,
      companyDeleted: companyDeleted ?? this.companyDeleted,
      positions: positions,
      filledPositions: filledPositions,
    );
  }

  /// 🔥 PAYMENT TEXT
  String get rateText {
    if (jobType == "negotiable") {
      return "Price negotiable";
    }

    if (jobType == "price") {
      return "£${rate.toInt()} project";
    }

    return "£${rate.toInt()}/hour";
  }

  String get workFormatText {
    if (jobType.trim().isEmpty) return "";
    if (jobType == "price") return "Price";
    if (jobType == "negotiable") return "Negotiable";
    return "Daywork";
  }

  String get listRateText {
    if (jobType != "hourly" || rate <= 0) return "";
    return "£${rate.toInt()}/hour";
  }

  String get displayTitle {
    final cleanTitle = title.trim();
    if (cleanTitle.isNotEmpty) return cleanTitle;
    return trade.trim();
  }

  bool get shouldShowTrade {
    final cleanTrade = trade.trim();
    if (cleanTrade.isEmpty) return false;
    return cleanTrade.toLowerCase() != displayTitle.toLowerCase();
  }

  /// 🔥 SHORT META
  String get shortMeta {
    final parts = <String>[];

    parts.add(rateText);

    if (duration.isNotEmpty) {
      parts.add(duration);
    }

    if (startDate != null) {
      parts.add("Start ${_formatDate(startDate!)}");
    }

    /// 🔥 показываем если больше 1
    if (positions > 1) {
      parts.add("$positions workers needed");
    }

    return parts.join(" • ");
  }

  /// 🔥 СКОЛЬКО ОСТАЛОСЬ МЕСТ
  int get remainingPositions =>
      (positions - filledPositions).clamp(0, positions);

  bool get isFullyFilled => remainingPositions == 0;

  bool get isOpenForHiring => isPubliclyVisible && !isFullyFilled;

  bool get isClosed {
    final normalizedStatus = status.trim().toLowerCase();
    return normalizedStatus == "completed" ||
        normalizedStatus == "closed" ||
        normalizedStatus == "inactive" ||
        normalizedStatus == "deactivated" ||
        normalizedStatus == "deleted" ||
        normalizedStatus == "archived" ||
        normalizedStatus == "cancelled" ||
        normalizedStatus == "suspended" ||
        normalizedStatus == "expired";
  }

  bool get isApproved => moderationStatus == "approved";

  bool get isPubliclyVisible {
    final normalizedStatus = status.trim().toLowerCase();
    return active &&
        !deleted &&
        !employerDeleted &&
        !companyDeleted &&
        moderationStatus == "approved" &&
        (normalizedStatus.isEmpty ||
            normalizedStatus == "active" ||
            normalizedStatus == "published" ||
            normalizedStatus == "open");
  }

  String get moderationLabel {
    switch (moderationStatus) {
      case "pending_review":
        return "Pending";
      case "approved":
        return "Approved";
      case "rejected":
        return "Rejected";
      case "on_hold":
        return "On hold";
      default:
        return "Not reviewed";
    }
  }

  /// 🔥 ADDRESS
  String get fullAddress {
    final fromParts = [
      street.trim(),
      city.trim(),
      postcode.trim(),
    ].where((part) => part.isNotEmpty).join(", ");

    if (fromParts.isNotEmpty) return fromParts;

    return location.trim();
  }

  String _formatDate(DateTime date) {
    return "${date.day}/${date.month}";
  }

  /// 🔥 FACTORY
  factory Job.fromFirestore(String id, Map<String, dynamic> data) {
    double safeDouble(dynamic value) {
      if (value == null) return 0;

      if (value is int) return value.toDouble();
      if (value is double) return value;

      if (value is String) {
        return double.tryParse(value) ?? 0;
      }

      return 0;
    }

    List<String> safePhotos(dynamic value) {
      if (value is List) {
        return value.map((e) => e.toString()).toList();
      }
      return [];
    }

    DateTime? safeDate(dynamic value) {
      if (value is Timestamp) {
        return value.toDate();
      }
      if (value is DateTime) return value;
      if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
      return null;
    }

    int safeInt(dynamic value) {
      if (value == null) return 0;

      if (value is int) return value;
      if (value is double) return value.toInt();
      if (value is String) return int.tryParse(value.trim()) ?? 0;

      return 0;
    }

    /// 🔥 ВАЖНО: вычисляем ДО return
    final positionsRaw = safeInt(data["positions"]);
    final ownerId = (data["ownerId"] ??
            data["employerId"] ??
            data["createdBy"] ??
            data["userId"] ??
            "unknown")
        .toString();

    return Job(
      id: id,

      title: data["title"] ?? "",
      trade: data["trade"] ?? "",
      site: data["site"] ?? "",
      siteId: (data["siteId"] ?? "").toString(),
      canonicalRoleId: (data["canonicalRoleId"] ??
              data["roleCanonicalId"] ??
              data["roleId"] ??
              "")
          .toString(),
      canonicalRoleName: (data["canonicalRoleName"] ??
              data["roleCanonical"] ??
              data["canonicalRole"] ??
              data["trade"] ??
              data["title"] ??
              "")
          .toString(),
      originalEmployerInput:
          (data["originalEmployerInput"] ?? data["originalTradeInput"] ?? "")
              .toString(),

      location:
          (data["location"] ?? data["siteAddress"] ?? data["fullAddress"] ?? "")
              .toString(),
      street: (data["street"] ?? data["siteStreet"] ?? "").toString(),
      addressLine2:
          (data["addressLine2"] ?? data["siteAddressLine2"] ?? "").toString(),
      addressLine3:
          (data["addressLine3"] ?? data["siteAddressLine3"] ?? "").toString(),
      city: (data["city"] ?? data["siteCity"] ?? "").toString(),
      postcode: (data["postcode"] ?? data["sitePostcode"] ?? "").toString(),
      county: (data["county"] ?? data["siteCounty"] ?? "").toString(),
      country: (data["country"] ?? data["siteCountry"] ?? "United Kingdom")
          .toString(),

      rate: safeDouble(data["rate"]),

      lat: safeDouble(data["lat"]),
      lng: safeDouble(data["lng"]),

      description: data["description"] ?? "",
      responsibilities: data["responsibilities"]?.toString() ?? "",
      candidateRequirements: data["candidateRequirements"]?.toString() ?? "",
      requiredDocuments: data["requiredDocuments"]?.toString() ?? "",
      additionalInformation: data["additionalInformation"]?.toString() ?? "",

      companyName: data["companyName"] ?? "",
      companyLogo: data["companyLogo"],

      photos: safePhotos(data["photos"]),

      jobType: data["jobType"] ?? "hourly",

      duration: data["duration"] ?? "",
      weeklyHours: data["weeklyHours"]?.toString() ?? "",
      startDate: safeDate(data["startDate"]),
      employmentType: data["employmentType"] ?? "",

      ownerId: ownerId,

      applicantsCount: safeInt(data["applicantsCount"]),
      createdAt: safeDate(data["createdAt"]),
      postedAt: safeDate(data["publishedAt"]) ??
          safeDate(data["approvedAt"]) ??
          safeDate(data["postedAt"]) ??
          safeDate(data["createdAt"]),
      status: data["status"]?.toString() ?? "active",
      moderationStatus: data["moderationStatus"]?.toString() ?? "",
      moderationReason: data["moderationReason"]?.toString() ?? "",
      active: data["active"] != false && data["isActive"] != false,
      deleted: data["deleted"] == true || data["isDeleted"] == true,
      employerDeleted: data["employerDeleted"] == true,
      companyDeleted: data["companyDeleted"] == true,

      /// 🔥 FIX
      positions: positionsRaw == 0 ? 1 : positionsRaw,
      filledPositions: safeInt(
        data["filledPositions"] ??
            data["acceptedSlotTotal"] ??
            data["hiredCount"] ??
            data["acceptedCount"],
      ),
    );
  }
}
