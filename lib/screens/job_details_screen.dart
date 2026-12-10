import '../l10n/mobile_strings.dart';
import '../l10n/mobile_labels.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'employer_applications_screen.dart';
import 'post_job_screen.dart';
import 'chat_screen.dart';

import '../models/job.dart';
import '../services/job_start_date.dart';
import '../services/application_activity_service.dart';
import '../services/mobile_offer_snapshot.dart';
import '../services/calendar_service.dart';
import '../services/chat_service.dart';
import '../services/moderation_hold_service.dart';
import '../services/notification_service.dart';
import '../services/offer_acceptance_service.dart';
import '../services/report_service.dart';
import '../services/safe_profile_service.dart';
import '../services/stroyka_action_feedback.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';
import '../widgets/app_cached_image.dart';
import '../widgets/app_photo_grid_gallery.dart';
import '../widgets/company_profile_sections.dart';
import '../widgets/job_card.dart';

class JobDetailScreen extends StatefulWidget {
  final Job job;
  final String? applicationId;
  final bool autoApply;

  const JobDetailScreen({
    super.key,
    required this.job,
    this.applicationId,
    this.autoApply = false,
  });

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  bool isApplying = false;
  bool isApplied = false;
  String? currentApplicationId;
  String role = "worker";
  int companyProfileRefreshTick = 0;
  Job? liveJob;
  StreamSubscription<DocumentSnapshot>? jobSubscription;
  final List<StreamSubscription> applyStateSubscriptions = [];
  final Set<String> _slotCounterLogKeys = <String>{};

  Job get activeJob => liveJob ?? widget.job;
  String? get userId => FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    currentApplicationId = widget.applicationId;
    isApplied =
        widget.applicationId != null && widget.applicationId!.isNotEmpty;
    watchJob();
    init();
  }

  void watchJob() {
    jobSubscription = FirebaseFirestore.instance
        .collection("jobs")
        .doc(widget.job.id)
        .snapshots()
        .listen((snapshot) {
      final data = snapshot.data();
      if (!mounted || data == null) return;
      debugPrint(
        "JOB STATUS STREAM UPDATED "
        "id=${snapshot.id} "
        "status=${data["moderationStatus"]?.toString() ?? data["status"]?.toString() ?? ""}",
      );
      setState(() => liveJob = Job.fromFirestore(snapshot.id, data));
    });
  }

  Future<void> init() async {
    await loadRole();
    await checkIfApplied();
    await watchApplyState();
    if (widget.autoApply && mounted && role == "worker" && !isApplied) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !isApplied) apply();
      });
    }
  }

  @override
  void dispose() {
    jobSubscription?.cancel();
    for (final subscription in applyStateSubscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  Future<void> watchApplyState() async {
    final uid = userId;
    if (uid == null || role != "worker" || applyStateSubscriptions.isNotEmpty) {
      return;
    }

    final applicationsRef =
        FirebaseFirestore.instance.collection("applications");

    final initialApplicationId = widget.applicationId;
    if (initialApplicationId != null && initialApplicationId.isNotEmpty) {
      applyStateSubscriptions.add(
        applicationsRef.doc(initialApplicationId).snapshots().listen(
          (_) {
            if (!mounted || isApplying) return;
            checkIfApplied();
          },
          onError: (_) {
            if (!mounted || isApplying) return;
            checkIfApplied();
          },
        ),
      );
    }

    void addListener(Query<Map<String, dynamic>> query) {
      applyStateSubscriptions.add(
        query.snapshots().listen(
          (_) {
            if (!mounted || isApplying) return;
            checkIfApplied();
          },
          onError: (_) {},
        ),
      );
    }

    addListener(applicationsRef
        .where("jobId", isEqualTo: activeJob.id)
        .where("workerId", isEqualTo: uid));

    final teams = await loadMyTeams();
    for (final teamDoc in teams) {
      final applicationId = teamApplicationDocumentId(teamDoc.id);
      applyStateSubscriptions.add(
        applicationsRef.doc(applicationId).snapshots().listen(
          (_) {
            if (!mounted || isApplying) return;
            checkIfApplied();
          },
          onError: (_) {},
        ),
      );
    }
  }

  Future<void> loadRole() async {
    final uid = userId;
    if (uid == null) return;

    final doc =
        await FirebaseFirestore.instance.collection("users").doc(uid).get();

    if (doc.exists) {
      role = doc.data()?["role"] ?? "worker";
    }
  }

  Future<void> checkIfApplied() async {
    final uid = userId;
    if (uid == null) return;

    final currentApplication = await findCurrentUserApplication(uid);

    if (mounted) {
      setState(() {
        isApplied = currentApplication != null;
        currentApplicationId = currentApplication?.id;
      });
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> findCurrentUserApplication(
      String uid) async {
    final applications = <DocumentSnapshot<Map<String, dynamic>>>[];
    final seenIds = <String>{};
    final applicationsRef =
        FirebaseFirestore.instance.collection("applications");

    Future<void> addQuery(Query<Map<String, dynamic>> query) async {
      try {
        final snap = await query.get();
        for (final doc in snap.docs) {
          if (seenIds.add(doc.id)) applications.add(doc);
        }
      } on FirebaseException catch (e) {
        if (e.code != "permission-denied" && e.code != "failed-precondition") {
          rethrow;
        }
      }
    }

    Future<DocumentSnapshot<Map<String, dynamic>>?> safeApplicationDoc(
      String id,
    ) async {
      try {
        return await applicationsRef.doc(id).get();
      } on FirebaseException catch (e) {
        if (e.code == "permission-denied" || e.code == "failed-precondition") {
          return null;
        }
        rethrow;
      }
    }

    final initialApplicationId = widget.applicationId;
    if (initialApplicationId != null && initialApplicationId.isNotEmpty) {
      final appDoc = await safeApplicationDoc(initialApplicationId);
      final appData = appDoc?.data();
      if (appDoc != null &&
          appDoc.exists &&
          appData != null &&
          applicationBelongsToJob(appData) &&
          isCurrentUserApplicationData(appData, uid)) {
        return appDoc;
      }
    }

    await addQuery(applicationsRef
        .where("jobId", isEqualTo: activeJob.id)
        .where("workerId", isEqualTo: uid));

    final teams = await loadMyTeams();
    for (final teamDoc in teams) {
      final appDoc =
          await safeApplicationDoc(teamApplicationDocumentId(teamDoc.id));
      if (appDoc != null && appDoc.exists && seenIds.add(appDoc.id)) {
        applications.add(appDoc);
      }
    }

    for (final doc in applications) {
      final data = doc.data();
      if (data != null &&
          applicationBelongsToJob(data) &&
          isCurrentUserApplicationData(data, uid)) {
        return doc;
      }
    }

    return null;
  }

  bool isActiveApplicationData(Map<String, dynamic> data) {
    final status = data["status"]?.toString().toLowerCase().trim();
    return status != "withdrawn" &&
        status != "cancelled" &&
        status != "deleted";
  }

  bool applicationBelongsToJob(Map<String, dynamic> data) {
    return data["jobId"]?.toString() == activeJob.id;
  }

  bool sameUserId(dynamic value, String uid) {
    return value?.toString() == uid;
  }

  bool isSingleApplicationData(Map<String, dynamic> data) {
    final type = data["type"]?.toString();
    return type != "team" && isActiveApplicationData(data);
  }

  bool isTeamApplicationForUser(Map<String, dynamic> data, String uid) {
    final type = data["type"]?.toString();
    if (type != "team" || !isActiveApplicationData(data)) return false;

    return sameUserId(data["workerId"], uid) ||
        sameUserId(data["applicantId"], uid) ||
        teamMemberIds(data["members"]).contains(uid);
  }

  bool isCurrentUserApplicationData(Map<String, dynamic> data, String uid) {
    return isSingleApplicationData(data) &&
            (sameUserId(data["workerId"], uid) ||
                sameUserId(data["applicantId"], uid) ||
                teamMemberIds(data["members"]).contains(uid)) ||
        isTeamApplicationForUser(data, uid);
  }

  /// 🔥 LOAD MY TEAMS
  Future<List<QueryDocumentSnapshot>> loadMyTeams() async {
    final uid = userId;
    if (uid == null) return [];

    final snap = await FirebaseFirestore.instance.collection("teams").get();

    return snap.docs.where((doc) {
      final data = doc.data();
      final active = data["deleted"] != true &&
          data["accountDeleted"] != true &&
          data["active"] != false &&
          data["status"] != "deleted" &&
          data["status"] != "suspended" &&
          data["status"] != "on_hold";
      if (!active) return false;
      return teamApplicationMemberIds(data).contains(uid);
    }).toList();
  }

  List<String> teamMemberIds(dynamic value) {
    if (value is! List) return [];

    return value
        .map((item) {
          if (item is String) return item;
          if (item is Map) {
            return (item["userId"] ??
                    item["uid"] ??
                    item["workerId"] ??
                    item["id"])
                ?.toString();
          }
          return null;
        })
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
  }

  void addTeamStatusMemberIds(Set<String> ids, dynamic value) {
    if (value is! Map) return;

    value.forEach((key, status) {
      final id = key?.toString().trim() ?? "";
      if (id.isEmpty) return;

      final normalizedStatus = status?.toString().toLowerCase().trim() ?? "";
      if (normalizedStatus == "removed" ||
          normalizedStatus == "deleted" ||
          normalizedStatus == "inactive" ||
          normalizedStatus == "left" ||
          normalizedStatus == "rejected") {
        return;
      }

      ids.add(id);
    });
  }

  List<String> teamApplicationMemberIds(Map<String, dynamic> data) {
    final ids = <String>{
      ...teamMemberIds(data["members"]),
      ...teamMemberIds(data["memberIds"]),
    };

    for (final key in const ["ownerId", "createdBy", "leaderId"]) {
      final id = data[key]?.toString().trim() ?? "";
      if (id.isNotEmpty) ids.add(id);
    }

    addTeamStatusMemberIds(ids, data["memberStatuses"]);
    addTeamStatusMemberIds(ids, data["membersStatus"]);

    return ids.toList();
  }

  String teamApplicationDocumentId(String teamId) {
    return "team_${activeJob.id}_$teamId";
  }

  /// 🔥 PICK TEAM
  Future<Map<String, dynamic>?> pickTeam(BuildContext context) async {
    final teams = await loadMyTeams();

    if (!context.mounted) return null;
    if (teams.isEmpty) return null;

    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      builder: (_) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: teams.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final members = teamApplicationMemberIds(data);
            final avatarUrl = data["avatarUrl"] ?? data["photo"];

            return ListTile(
              leading: AppCachedCircleAvatar(
                imageUrl: avatarUrl is String ? avatarUrl : null,
                fallbackIcon: Icons.group,
              ),
              title: Text(data["name"] ?? "Team"),
              subtitle:
                  Text(mobileStrings(context).memberCount(members.length)),
              onTap: () {
                Navigator.pop(context, {
                  "teamId": doc.id,
                  "teamName": data["name"]?.toString() ?? "Team",
                  "teamAvatarUrl": avatarUrl?.toString(),
                  "members": members,
                });
              },
            );
          }).toList(),
        );
      },
    );
  }

  /// 🔥 PICK APPLY TYPE
  Future<String?> pickApplyType(BuildContext context) async {
    return showModalBottomSheet<String>(
      context: context,
      builder: (_) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.person),
                title: Text(mobileStrings(context).applyAsWorker),
                onTap: () => Navigator.pop(context, "single"),
              ),
              ListTile(
                leading: const Icon(Icons.group),
                title: Text(mobileStrings(context).applyAsTeam),
                onTap: () => Navigator.pop(context, "team"),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> apply() async {
    final uid = userId;
    if (uid == null) return;

    if (!await ModerationHoldService().ensureCurrentUserNotHeld(context)) {
      return;
    }

    if (ModerationHoldService.isJobHeld(liveJobData())) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).vacancyTemporarilyHeld)),
      );
      return;
    }

    final employerSnap =
        await SafeProfileService().profile(activeJob.ownerId).get();
    if (employerSnap.data()?['active'] == false ||
        ModerationHoldService.isProfileHeld(employerSnap.data())) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).employerTemporarilyHeld)),
      );
      return;
    }

    if (isApplying) return;
    setState(() => isApplying = true);

    var remainingPositions = 0;
    try {
      final existingApplication = await findCurrentUserApplication(uid);
      if (existingApplication != null) {
        if (mounted) {
          setState(() {
            isApplying = false;
            isApplied = true;
            currentApplicationId = existingApplication.id;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(mobileStrings(context).alreadyApplied)),
          );
        }
        return;
      }

      /// 🔥 CHECK AVAILABLE POSITIONS
      remainingPositions = await loadRemainingPositions();
      if (!mounted) return;

      if (remainingPositions <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).noPositionsLeft)),
        );
        setState(() => isApplying = false);
        return;
      }

      if (isApplied) {
        setState(() {
          isApplying = false;
          isApplied = true;
        });
        return;
      }
    } catch (e) {
      debugPrint("POSITION CHECK ERROR: $e");
      if (mounted) {
        setState(() => isApplying = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(positionCheckErrorMessage(e))),
        );
      }
      return;
    }

    String? selectedApplyType;
    try {
      /// 🔥 ШАГ 1 — ВЫБОР ТИПА
      if (!mounted) return;
      final type = await pickApplyType(context);
      selectedApplyType = type;

      /// ❌ пользователь закрыл выбор
      if (!mounted) return;
      if (type == null) {
        setState(() => isApplying = false);
        return;
      }

      /// =====================================================
      /// 👥 TEAM APPLY
      /// =====================================================
      if (type == "team") {
        if (!mounted) return;
        final team = await pickTeam(context);

        /// ❌ закрыл выбор команды
        if (team == null) {
          setState(() => isApplying = false);
          return;
        }

        final members = List<String>.from(team["members"] ?? [])
            .where((id) => id.trim().isNotEmpty)
            .toSet()
            .toList();
        final teamId = team["teamId"]?.toString() ?? "";

        if (teamId.isEmpty) {
          throw Exception("missing_team");
        }
        if (members.isEmpty) {
          throw Exception("team_has_no_members");
        }
        if (!members.contains(uid)) {
          members.add(uid);
        }

        /// ❗ проверка мест
        if (members.length > remainingPositions) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(mobileStrings(context).notEnoughSpots)),
            );
          }
          setState(() => isApplying = false);
          return;
        }

        final applicationRef = FirebaseFirestore.instance
            .collection("applications")
            .doc(teamApplicationDocumentId(teamId));

        debugPrint(
          "APPLY FUNCTION START "
          "name=submitTeamApplication "
          "path=applications/${applicationRef.id} "
          "type=team "
          "workerId=$uid "
          "teamId=$teamId "
          "jobId=${activeJob.id} "
          "authUid=$uid "
          "payloadKeys=jobId,teamId",
        );

        final callable =
            FirebaseFunctions.instance.httpsCallable("submitTeamApplication");
        final result = await callable.call(<String, dynamic>{
          "jobId": activeJob.id,
          "teamId": teamId,
        });
        final responseData = result.data;
        final applicationId = responseData is Map
            ? responseData["applicationId"]?.toString()
            : null;

        debugPrint(
          "APPLY FUNCTION SUCCESS "
          "name=submitTeamApplication "
          "path=applications/${applicationId ?? applicationRef.id} "
          "type=team "
          "workerId=$uid "
          "teamId=$teamId "
          "jobId=${activeJob.id}",
        );

        if (mounted) {
          setState(() {
            isApplying = false;
            isApplied = true;
            currentApplicationId = applicationId ?? applicationRef.id;
          });
          StroykaActionFeedback.showSuccess(
            context,
            semanticLabel: mobileStrings(context).teamApplicationSent,
          );
        }

        return;

        /// 🔥 КРИТИЧНО: НЕ ПРОВАЛИВАЕМСЯ ДАЛЬШЕ
      }

      /// =====================================================
      /// 👤 SINGLE APPLY
      /// =====================================================
      if (type == "single") {
        /// 🔥 защита от дублей
        final existing = await FirebaseFirestore.instance
            .collection("applications")
            .where("jobId", isEqualTo: activeJob.id)
            .where("workerId", isEqualTo: uid)
            .get();

        final existingSingle = existing.docs
            .where((doc) => isSingleApplicationData(doc.data()))
            .toList();

        if (existingSingle.isNotEmpty) {
          if (mounted) {
            setState(() {
              isApplying = false;
              isApplied = true;
              currentApplicationId = existingSingle.first.id;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(mobileStrings(context).alreadyApplied)),
            );
          }
          return;
        }

        final userDoc =
            await FirebaseFirestore.instance.collection("users").doc(uid).get();
        final workerName = userDoc.data()?["name"] ?? "Worker";

        final applicationRef =
            FirebaseFirestore.instance.collection("applications").doc();

        debugPrint(
          "APPLY WRITE START "
          "path=applications/${applicationRef.id} "
          "type=single "
          "workerId=$uid "
          "teamId= "
          "jobId=${activeJob.id} "
          "authUid=$uid "
          "payloadKeys=jobId,jobTitle,jobTrade,jobSite,workerId,applicantId,workerName,type,members,workersCount,membersStatus,employerId,ownerId,status,createdAt,applicationActivityAt,unreadFor",
        );

        await FirebaseFirestore.instance.runTransaction((transaction) async {
          final jobRef =
              FirebaseFirestore.instance.collection("jobs").doc(activeJob.id);
          final jobSnap = await transaction.get(jobRef);

          if (!jobSnap.exists) throw Exception("Job not found");

          final jobData = jobSnap.data() as Map<String, dynamic>;
          final ownerId = jobOwnerId(jobData);
          final counts = jobPositionCounts(jobData);
          ensureValidPositionCounts(counts);
          if (ownerId.isEmpty) throw Exception("missing_employer");
          if (counts.remaining <= 0) throw Exception("no_positions_left");

          transaction.set(applicationRef, {
            "jobId": activeJob.id,
            "jobTitle":
                (jobData["title"] ?? jobData["trade"] ?? activeJob.displayTitle)
                    .toString(),
            "jobTrade": jobData["trade"] ?? activeJob.trade,
            "jobSite": jobData["site"] ?? activeJob.site,
            ...applicationPhysicalAddressFields(jobData),
            ...applicationJobSnapshotFields(jobData),
            "workerId": uid,
            "applicantId": uid,
            "workerName": workerName,
            "type": "single",
            "members": [uid],
            "workersCount": 1,
            "membersStatus": {uid: "pending"},
            "employerId": ownerId,
            "ownerId": ownerId,
            "status": "pending",
            "createdAt": FieldValue.serverTimestamp(),
            ...ApplicationActivityService.createdForEmployer(ownerId),
          });
        });

        if (mounted) {
          setState(() {
            isApplying = false;
            isApplied = true;
            currentApplicationId = applicationRef.id;
          });
          StroykaActionFeedback.showSuccess(
            context,
            semanticLabel: mobileStrings(context).applicationSent,
          );
        }

        return;
      }
    } catch (e) {
      debugPrint("APPLY ERROR: $e");
      if (mounted) {
        setState(() => isApplying = false);
        StroykaActionFeedback.showError(
          context,
          message: applicationErrorMessage(e, applyType: selectedApplyType),
          semanticLabel: mobileStrings(context).couldNotSendApplication,
        );
      }
    }
  }

  Future<void> withdrawApplication() async {
    final uid = userId;
    if (uid == null || isApplying) return;

    setState(() => isApplying = true);

    try {
      final refs = <DocumentReference<Map<String, dynamic>>>[];

      if (currentApplicationId != null) {
        final doc = await FirebaseFirestore.instance
            .collection("applications")
            .doc(currentApplicationId)
            .get();

        final data = doc.data();
        if (doc.exists &&
            data != null &&
            applicationBelongsToJob(data) &&
            isCurrentUserApplicationData(data, uid)) {
          refs.add(doc.reference);
        }
      }

      if (refs.isEmpty) {
        final currentApplication = await findCurrentUserApplication(uid);
        if (currentApplication != null) {
          refs.add(currentApplication.reference);
        }
      }

      for (final ref in refs) {
        await ref.delete();
      }

      if (!mounted) return;
      setState(() {
        isApplied = false;
        isApplying = false;
        currentApplicationId = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).applicationWithdrawn)),
      );
    } catch (e) {
      debugPrint("WITHDRAW APPLICATION ERROR: $e");
      if (!mounted) return;
      setState(() => isApplying = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(mobileStrings(context).couldNotWithdrawApplication)),
      );
    }
  }

  Future<void> openMaps() async {
    final query = activeJob.lat != 0 || activeJob.lng != 0
        ? "${activeJob.lat},${activeJob.lng}"
        : activeJob.fullAddress;
    final url =
        "https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}";

    final uri = Uri.parse(url);

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  int acceptedSlotsFromDocs(List<QueryDocumentSnapshot> docs) {
    int accepted = 0;

    for (final doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      if (OfferAcceptanceService.isAcceptedStatus(data["status"])) {
        accepted += OfferAcceptanceService.applicationSlotCount(data);
      }
    }

    return accepted;
  }

  int readInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? "") ?? 0;
  }

  String jobOwnerId(Map<String, dynamic>? data) {
    final candidates = [
      data?["ownerId"],
      data?["employerId"],
      data?["createdBy"],
      data?["userId"],
      activeJob.ownerId,
    ];

    for (final value in candidates) {
      final id = value?.toString().trim() ?? "";
      if (id.isNotEmpty && id != "unknown") return id;
    }

    return "";
  }

  String textFromJob(Map<String, dynamic> data, String primary, String legacy) {
    final value = data[primary]?.toString().trim();
    if (value != null && value.isNotEmpty) return value;
    return data[legacy]?.toString().trim() ?? "";
  }

  String composePhysicalAddress({
    required String street,
    required String city,
    required String postcode,
  }) {
    return [
      street.trim(),
      city.trim(),
      postcode.trim(),
    ].where((part) => part.isNotEmpty).join(", ");
  }

  Map<String, dynamic> applicationPhysicalAddressFields(
    Map<String, dynamic> jobData,
  ) {
    final street = textFromJob(jobData, "siteStreet", "street");
    final city = textFromJob(jobData, "siteCity", "city");
    final postcode = textFromJob(jobData, "sitePostcode", "postcode");
    final county = jobData["siteCounty"]?.toString().trim() ?? "";
    final composedAddress = composePhysicalAddress(
      street: street,
      city: city,
      postcode: postcode,
    );
    final projectName =
        (jobData["site"] ?? activeJob.site).toString().trim().toLowerCase();
    final address = [
      jobData["siteAddress"],
      jobData["fullAddress"],
      jobData["location"],
      composedAddress,
    ]
        .map((value) => value?.toString().trim() ?? "")
        .where((value) => value.isNotEmpty)
        .firstWhere(
          (value) => value.toLowerCase() != projectName,
          orElse: () => composedAddress,
        )
        .trim();

    return {
      "siteStreet": street,
      "siteCity": city,
      "sitePostcode": postcode,
      "siteCounty": county,
      "siteAddress": address.isNotEmpty ? address : composedAddress,
      "fullAddress": address.isNotEmpty ? address : composedAddress,
    };
  }

  Map<String, dynamic> applicationJobSnapshotFields(
    Map<String, dynamic> jobData,
  ) {
    return {
      "jobType": (jobData["jobType"] ?? activeJob.jobType).toString(),
      "rate": jobData["rate"] ?? activeJob.rate,
      "jobRate": jobData["rate"] ?? activeJob.rate,
      "duration": (jobData["duration"] ?? activeJob.duration).toString(),
      "jobDuration": (jobData["duration"] ?? activeJob.duration).toString(),
    };
  }

  ({int positions, int filledPositions, int remaining}) jobPositionCounts(
    Map<String, dynamic>? data,
  ) {
    final rawPositions = readInt(data?["positions"]);
    final rawRemaining = readInt(
      data?["remainingPositions"] ??
          data?["openSlots"] ??
          data?["availableSlots"] ??
          data?["availablePositions"] ??
          data?["positionsAvailable"],
    );
    final rawFilledPositions = readInt(
      data?["filledPositions"] ??
          data?["acceptedSlotTotal"] ??
          data?["hiredCount"] ??
          data?["acceptedCount"],
    );
    final fallbackPositions = activeJob.positions > 0 ? activeJob.positions : 0;
    final positions = rawPositions > 0
        ? rawPositions
        : rawRemaining > 0
            ? rawRemaining + rawFilledPositions
            : fallbackPositions;
    final safePositions = positions <= 0 ? 0 : positions;
    final filledPositions = safePositions <= 0
        ? 0
        : rawFilledPositions <= 0 && rawRemaining > 0
            ? (safePositions - rawRemaining).clamp(0, safePositions).toInt()
            : rawFilledPositions.clamp(0, safePositions).toInt();
    final remaining = safePositions <= 0
        ? 0
        : (safePositions - filledPositions).clamp(0, safePositions).toInt();

    return (
      positions: safePositions,
      filledPositions: filledPositions,
      remaining: remaining,
    );
  }

  void ensureValidPositionCounts(
    ({int positions, int filledPositions, int remaining}) counts,
  ) {
    if (counts.positions <= 0) {
      throw Exception("invalid_positions");
    }
  }

  String positionCheckErrorMessage(Object error) {
    final text = error.toString();
    if (text.contains("invalid_positions")) {
      return "This job has invalid position data";
    }
    if (text.contains("Job not found")) {
      return "Job is no longer available";
    }
    return "Could not check available positions";
  }

  String applicationErrorMessage(Object error, {String? applyType}) {
    final text = error.toString();
    if (text.contains("no_positions_left") ||
        text.contains("not_enough_spots") ||
        text.contains("Not enough positions")) {
      return "Not enough positions available";
    }
    if (text.contains("duplicate_team_application") ||
        text.contains("already-exists")) {
      return "This team already applied for this job";
    }
    if (text.contains("team_has_no_members")) {
      return "Team has no members";
    }
    if (text.contains("missing_team")) {
      return "Team information is missing";
    }
    if (text.contains("invalid_positions")) {
      return "This job has invalid position data";
    }
    if (text.contains("missing_employer")) {
      return "This job is missing employer information";
    }
    if (text.contains("Job not found")) {
      return "Job is no longer available";
    }
    if (text.contains("permission-denied")) {
      return applyType == "team"
          ? "Could not send team application because access was denied. Please try again."
          : "Could not send application because access was denied. Please try again.";
    }
    if (text.contains("failed-precondition")) {
      return applyType == "team"
          ? "Could not send team application because this query needs updating. Please try again."
          : "Could not send application because this query needs updating. Please try again.";
    }
    return "Could not send application";
  }

  Future<int> loadRemainingPositions() async {
    final jobDoc = await FirebaseFirestore.instance
        .collection("jobs")
        .doc(activeJob.id)
        .get();

    if (!jobDoc.exists) {
      throw Exception("Job not found");
    }

    final data = jobDoc.data();
    final ownerId = jobOwnerId(data);
    final counts = jobPositionCounts(data);

    debugPrint(
      "POSITION CHECK jobId=${activeJob.id} "
      "positions=${counts.positions} "
      "filledPositions=${counts.filledPositions} "
      "remainingPositions=${counts.remaining} "
      "rawPositions=${data?["positions"]} "
      "rawFilledPositions=${data?["filledPositions"]} "
      "rawRemainingPositions=${data?["remainingPositions"]} "
      "ownerId=$ownerId "
      "moderationStatus=${data?["moderationStatus"]} "
      "status=${data?["status"]}",
    );

    ensureValidPositionCounts(counts);

    return counts.remaining;
  }

  Future<void> deleteJob() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(mobileStrings(context).deleteJob),
        content: Text(mobileStrings(context).confirmDeleteJob),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(mobileStrings(context).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              mobileStrings(context).delete,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance
          .collection("jobs")
          .doc(activeJob.id)
          .delete();

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).jobDeleted)),
        );
      }
    } catch (e) {
      debugPrint("DELETE ERROR: $e");
    }
  }

  Future<String?> askJobHoldMessage() async {
    final controller = TextEditingController();
    String? errorText;
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(ModerationHoldService.isJobHeld(liveJobData())
                  ? mobileStrings(context).restoreVacancy
                  : mobileStrings(context).holdVacancy),
              content: TextField(
                controller: controller,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: mobileStrings(context).messageToEmployer,
                  hintText: mobileStrings(context).holdVacancyReason,
                  errorText: errorText,
                  border: const StroykaInputBorder(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(mobileStrings(context).cancel),
                ),
                ElevatedButton(
                  onPressed: () {
                    final text = controller.text.trim();
                    if (text.isEmpty) {
                      setDialogState(() {
                        errorText = "Moderator message is required";
                      });
                      return;
                    }
                    Navigator.pop(context, text);
                  },
                  child: Text(mobileStrings(context).hold),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
    return result;
  }

  Map<String, dynamic> liveJobData() {
    final job = activeJob;
    return {
      "status": job.status,
      "moderationStatus": job.moderationStatus,
    };
  }

  Future<void> holdVacancy() async {
    final message = await askJobHoldMessage();
    if (message == null || message.trim().isEmpty) return;
    await Future<void>.delayed(const Duration(milliseconds: 80));
    final service = ModerationHoldService();
    await service.holdJob(jobId: activeJob.id, message: message);
    await service.sendAdminHoldMessage(
      userId: activeJob.ownerId,
      role: "employer",
      title: 'Vacancy temporarily suspended',
      message: "${activeJob.displayTitle}\n\n$message",
      relatedTargetType: "job_hold",
      relatedTargetId: activeJob.id,
    );
    if (!mounted) return;
    ModerationHoldService.showSafeSnackBar(
      context,
      "Vacancy temporarily suspended.",
    );
  }

  Future<void> restoreVacancy() async {
    await ModerationHoldService().restoreJob(activeJob.id);
    if (!mounted) return;
    ModerationHoldService.showSafeSnackBar(
      context,
      "Vacancy restored.",
    );
  }

  Widget buildApplyButton() {
    if (role != "worker") return const SizedBox();

    return Align(
      alignment: Alignment.center,
      child: FractionallySizedBox(
        widthFactor: 0.86,
        child: SizedBox(
          height: 42,
          child: ElevatedButton(
            style: compactPrimaryActionStyle,
            onPressed: isApplying
                ? null
                : () async {
                    if (isApplied) {
                      await withdrawApplication();
                    } else {
                      await apply();
                    }
                  },
            child: Text(
              isApplied
                  ? mobileStrings(context).withdrawApplication
                  : mobileStrings(context).applyForJob,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildEditButton() {
    final uid = userId;

    if (uid == null || uid != activeJob.ownerId) {
      return const SizedBox();
    }

    return SizedBox(
      width: double.infinity,
      height: 42,
      child: OutlinedButton.icon(
        style: compactSecondaryActionStyle,
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PostJobScreen(
                existingJob: activeJob,
                onJobCreated: (_) {},
              ),
            ),
          );
        },
        icon: const Icon(Icons.edit),
        label: Text(mobileStrings(context).editJob),
      ),
    );
  }

  Widget buildDeleteButton() {
    final uid = userId;

    if (uid == null || uid != activeJob.ownerId) {
      return const SizedBox();
    }

    return SizedBox(
      width: double.infinity,
      height: 42,
      child: OutlinedButton.icon(
        onPressed: deleteJob,
        icon: const Icon(Icons.delete, color: Colors.red),
        label: Text(
          mobileStrings(context).deleteJob,
          style: const TextStyle(color: Colors.red),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.red),
        ),
      ),
    );
  }

  /// 🔥 EMPLOYER BLOCK (FULL FIX)
  Widget buildCompany() {
    final ownerId = activeJob.ownerId;

    /// ❌ защита от битых данных
    if (ownerId.isEmpty || ownerId == "unknown") {
      return const SizedBox();
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: SafeProfileService().profile(ownerId).snapshots(),
      builder: (context, snapshot) {
        /// ⏳ LOADING
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                const CircleAvatar(radius: 28),
                const SizedBox(width: 12),
                Text(mobileStrings(context).loading),
              ],
            ),
          );
        }

        /// ❌ нет данных
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox();
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;

        final name = data["companyName"] ?? data["name"] ?? "Company";
        final photo = data["companyLogo"] ?? data["photo"] ?? data["avatarUrl"];
        final companyCard = Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              AppCachedCircleAvatar(
                imageUrl: photo,
                fallbackIcon: Icons.business,
                radius: 28,
                backgroundColor: Colors.grey.shade300,
                iconSize: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mobileStrings(context).employer,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

        return companyCard;
      },
    );
  }

  Widget buildPhotos() {
    if (activeJob.ownerId.isEmpty || activeJob.ownerId == "unknown") {
      return const SizedBox();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          mobileStrings(context).photos,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        AppPhotoGridGallery(imageUrls: activeJob.photos),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget buildRateCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.payments),
          const SizedBox(width: 10),
          Text(
            activeJob.rateText,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.greenDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildLocation() {
    return InkWell(
      onTap: openMaps,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            const Icon(Icons.location_on, color: AppColors.greenDark),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                activeJob.fullAddress,
                style: const TextStyle(
                  color: AppColors.greenDark,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildDescription() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          mobileStrings(context).jobDescription,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        Text(activeJob.description.isNotEmpty
            ? activeJob.description
            : mobileStrings(context).noDescription),
      ],
    );
  }

  Widget buildJobInfoSection(String title, String body) {
    final text = body.trim();
    if (text.isEmpty) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(text),
        ],
      ),
    );
  }

  Widget buildPositionsInfo() {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection("jobs")
          .doc(activeJob.id)
          .snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final counts = jobPositionCounts(data);
        final logKey = [
          activeJob.id,
          counts.remaining,
          counts.positions,
          counts.filledPositions,
        ].join(":");
        if (_slotCounterLogKeys.add(logKey)) {
          debugPrint(
            "SLOT_COUNTER_DISPLAY_SOURCE "
            "screen=JobDetailScreen "
            "file=lib/screens/job_details_screen.dart "
            "jobId=${activeJob.id} "
            "displayText=${counts.remaining}/${counts.positions} spots available "
            "fieldsUsed=positions,filledPositions,remainingPositions "
            "fieldA=positions:${data?["positions"] ?? activeJob.positions} "
            "fieldB=filledPositions:${data?["filledPositions"] ?? ""} "
            "fieldC=remainingPositions:${data?["remainingPositions"] ?? ""} "
            "sourcePath=jobs/${activeJob.id} "
            "availableField=${data?["remainingPositions"] ?? data?["openSlots"] ?? data?["availableSlots"] ?? ""} "
            "totalField=${data?["positions"] ?? activeJob.positions} "
            "acceptedHiredCount=${counts.filledPositions}",
          );
        }

        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              const Icon(Icons.group, size: 18),
              const SizedBox(width: 6),
              Text(
                "${counts.remaining}/${counts.positions} spots available",
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> buildOfferDetails(Map<String, dynamic> offer) {
    final rows = mobileOfferSnapshotRows(offer);
    if (rows.isEmpty) return [Text(mobileStrings(context).noOfferDetails)];
    return [
      for (final row in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(mobileStrings(context).labelValue(
            mobileOfferLabel(context, row.key),
            row.key == 'Work format' &&
                    mobileStrings(context).localeName != 'en' &&
                    const {'hourly', 'price', 'negotiable'}
                        .contains(offer['jobType'])
                ? mobileWorkFormat(context, offer['jobType'] as String)
                : row.value,
          )),
        ),
    ];
  }

  Future<void> acceptOffer(String applicationId) async {
    try {
      debugPrint(
        "OFFER_ACCEPT_HANDLER_START "
        "entryPoint=JobDetailScreen.acceptOffer "
        "applicationId=$applicationId "
        "jobId=${activeJob.id} "
        "offerId= "
        "previousStatus=unknown "
        "newStatus=offer_accepted",
      );
      final accepted = await OfferAcceptanceService.acceptOffer(
        applicationId: applicationId,
        currentUserId: userId,
      );
      if (!accepted) return;

      if (userId != null) {
        await ApplicationActivityService.markRead(applicationId, userId!);
        await NotificationService().markApplicationNotificationsRead(
          userId: userId!,
          applicationId: applicationId,
        );
      }

      final appSnap = await FirebaseFirestore.instance
          .collection("applications")
          .doc(applicationId)
          .get();
      final appData = appSnap.data();
      final offer = appData?["offer"];

      if (appData != null && offer is Map<String, dynamic>) {
        try {
          await NotificationService().notifyEmployerOfferDecision(
            applicationId: applicationId,
            applicationData: appData,
            status: "offer_accepted",
          );
        } catch (e) {
          debugPrint("OFFER ACCEPTED NOTIFICATION ERROR: $e");
        }
        try {
          await NotificationService().scheduleWorkerStartReminders(
            applicationId: applicationId,
            applicationData: appData,
            offer: offer,
          );
        } catch (e) {
          debugPrint("WORKER START REMINDER ERROR: $e");
        }
        try {
          await addOfferToCalendar(offer);
        } catch (e) {
          debugPrint("OFFER CALENDAR ERROR: $e");
        }
      }
      if (!mounted) return;
      StroykaActionFeedback.showSuccess(
        context,
        semanticLabel: mobileStrings(context).offerAccepted,
      );
    } catch (e) {
      debugPrint("ACCEPT OFFER ERROR: $e");
      if (!mounted) return;
      StroykaActionFeedback.showError(
        context,
        message: mobileStrings(context).couldNotAcceptOffer,
        semanticLabel: mobileStrings(context).couldNotAcceptOffer,
      );
    }
  }

  Future<void> withdrawOfferAcceptance(String applicationId) async {
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final appRef = FirebaseFirestore.instance
          .collection("applications")
          .doc(applicationId);
      final jobRef =
          FirebaseFirestore.instance.collection("jobs").doc(activeJob.id);

      final appSnap = await transaction.get(appRef);
      final jobSnap = await transaction.get(jobRef);

      if (!appSnap.exists || !jobSnap.exists) return;

      final appData = appSnap.data() as Map<String, dynamic>;
      final jobData = jobSnap.data() as Map<String, dynamic>;

      final currentStatus = appData["status"] ?? "";
      if (currentStatus != "accepted" && currentStatus != "offer_accepted") {
        return;
      }

      final workersCount = (appData["workersCount"] as num?)?.toInt() ?? 1;
      final filled = (jobData["filledPositions"] as num?)?.toInt() ?? 0;
      final nextFilled = (filled - workersCount).clamp(0, filled).toInt();

      transaction.update(appRef, {
        "status": "offer_sent",
        "applicationActivityAt": FieldValue.serverTimestamp(),
        "updatedAt": FieldValue.serverTimestamp(),
        "unreadFor": FieldValue.arrayUnion(
          ApplicationActivityService.employerRecipients(appData),
        ),
      });
      transaction.update(jobRef, {
        "filledPositions": nextFilled,
      });
    });
  }

  Future<void> rejectOffer(
    String applicationId,
    Map<String, dynamic> appData,
  ) async {
    await ApplicationActivityService.updateStatus(
      applicationId: applicationId,
      status: "offer_rejected",
      unreadFor: ApplicationActivityService.employerRecipients(appData),
    );

    await NotificationService().notifyEmployerOfferDecision(
      applicationId: applicationId,
      applicationData: {
        ...appData,
        "status": "offer_rejected",
      },
      status: "offer_rejected",
    );
  }

  Future<void> addOfferToCalendar(Map<String, dynamic> offer) async {
    final added = await CalendarService.addOfferToCalendar(
      title: activeJob.displayTitle,
      offer: offer,
      fallbackLocation: activeJob.fullAddress,
      employerName: activeJob.companyName,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added
              ? mobileStrings(context).offerCalendarAdded
              : mobileStrings(context).calendarReadableDate,
        ),
      ),
    );
  }

  ButtonStyle get compactPrimaryActionStyle => ElevatedButton.styleFrom(
        minimumSize: const Size.fromHeight(42),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      );

  ButtonStyle get compactSecondaryActionStyle => OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(42),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      );

  Widget buildYourOfferTab(Map<String, dynamic> appData) {
    final applicationId = widget.applicationId;
    if (applicationId == null) return const SizedBox();

    final offer = appData["offer"] as Map<String, dynamic>?;
    final status = appData["status"] ?? "";

    if (offer == null) return const SizedBox();

    final accepted = status == "accepted" || status == "offer_accepted";
    final canAccept = status == "offer" || status == "offer_sent";

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      children: [
        StroykaSurface(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mobileStrings(context).yourOffer,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              ...buildOfferDetails(offer),
              const SizedBox(height: 12),
              if (accepted)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: compactSecondaryActionStyle,
                    onPressed: () => addOfferToCalendar(offer),
                    icon: const Icon(Icons.calendar_month),
                    label: Text(mobileStrings(context).addToPhoneCalendar),
                  ),
                ),
              if (canAccept)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: compactPrimaryActionStyle,
                      onPressed: () => acceptOffer(applicationId),
                      child: Text(mobileStrings(context).acceptOffer),
                    ),
                  ),
                ),
              if (accepted)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    mobileStrings(context).offerAccepted,
                    style: const TextStyle(
                      color: AppColors.greenDark,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget buildMessageEmployerButton() {
    return SizedBox(
      width: double.infinity,
      height: 42,
      child: OutlinedButton.icon(
        style: compactSecondaryActionStyle,
        onPressed: () async {
          final uid = userId;
          if (uid == null) return;

          final employerId = activeJob.ownerId;
          if (employerId.isEmpty) return;

          final chatId = await ChatService.getOrCreateChat(
            workerId: uid,
            employerId: employerId,
            jobId: activeJob.id,
            jobTitle: activeJob.displayTitle,
          );

          if (!mounted) return;

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatScreen(chatId: chatId),
            ),
          );
        },
        icon: const Icon(Icons.chat),
        label: Text(mobileStrings(context).messageEmployer),
      ),
    );
  }

  Future<void> openEmployerChat() async {
    final uid = userId;
    if (uid == null) return;

    final employerId = activeJob.ownerId;
    if (employerId.isEmpty) return;

    final chatId = await ChatService.getOrCreateChat(
      workerId: uid,
      employerId: employerId,
      jobId: activeJob.id,
      jobTitle: activeJob.displayTitle,
    );

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(chatId: chatId),
      ),
    );
  }

  Widget buildActionPanel() {
    final isOwner = userId == activeJob.ownerId;

    if (!isOwner) return const SizedBox();

    return StroykaSurface(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          buildEditButton(),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton.icon(
              style: compactSecondaryActionStyle,
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection("jobs")
                    .doc(activeJob.id)
                    .update({
                  "status": "completed",
                });

                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(mobileStrings(context).jobCompleted)),
                );
              },
              icon: const Icon(Icons.check_circle),
              label: Text(mobileStrings(context).completeJob),
            ),
          ),
        ],
      ),
    );
  }

  String workerApplicationStatus(Map<String, dynamic>? appData) {
    if (appData == null || !isActiveApplicationData(appData)) {
      return "not_applied";
    }

    final status =
        appData["status"]?.toString().toLowerCase().trim() ?? "pending";
    if (status == "review" || status == "applied") return "pending";
    return status.isEmpty ? "pending" : status;
  }

  String workerApplicationStatusLabel(String status) {
    switch (status) {
      case "not_applied":
        return mobileStrings(context).notApplied;
      case "in_review":
        return mobileStrings(context).inReview;
      case "negotiation":
        return mobileStrings(context).negotiation;
      case "offer":
      case "offer_sent":
        return mobileStrings(context).offerReceived;
      case "offer_accepted":
      case "accepted":
        return mobileStrings(context).localeName == 'en'
            ? 'Offer Accepted'
            : mobileStrings(context).offerAccepted;
      case "offer_rejected":
        return mobileStrings(context).localeName == 'en'
            ? 'Offer Rejected'
            : mobileStrings(context).offerRejected;
      case "rejected":
        return mobileStrings(context).rejected;
      case "withdrawn":
        return mobileStrings(context).withdrawn;
      default:
        return mobileStrings(context).applied;
    }
  }

  Color workerApplicationStatusColor(String status) {
    switch (status) {
      case "not_applied":
        return AppColors.muted;
      case "negotiation":
        return Colors.purple;
      case "offer":
      case "offer_sent":
        return AppColors.greenDark;
      case "offer_accepted":
      case "accepted":
        return Colors.green;
      case "offer_rejected":
        return Colors.deepOrange;
      case "rejected":
      case "withdrawn":
        return Colors.red;
      default:
        return AppColors.ink;
    }
  }

  Widget buildWorkerStatusBadge(String status) {
    final color = workerApplicationStatusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.74),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        workerApplicationStatusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget buildWorkerJobActionHeader() {
    if (role != "worker") return const SizedBox();

    final applicationId = widget.applicationId ?? currentApplicationId;
    if (applicationId == null || applicationId.isEmpty) {
      return buildWorkerJobActionHeaderContent(null, null);
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection("applications")
          .doc(applicationId)
          .snapshots(),
      builder: (context, snapshot) {
        final appData = snapshot.data?.data();
        final currentUserId = userId;
        if (currentUserId != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            NotificationService().markApplicationNotificationsRead(
              userId: currentUserId,
              applicationId: applicationId,
            );
          });
        }
        return buildWorkerJobActionHeaderContent(applicationId, appData);
      },
    );
  }

  Widget buildWorkerJobActionHeaderContent(
    String? applicationId,
    Map<String, dynamic>? appData,
  ) {
    final status = workerApplicationStatus(appData);
    final activeApplication = applicationId != null && status != "not_applied";
    final canHandleOffer = activeApplication &&
        (status == "offer" || status == "offer_sent") &&
        appData != null;
    final canWithdrawApplication =
        activeApplication && (status == "pending" || status == "in_review");
    final acceptedOffer = status == "offer_accepted" || status == "accepted";

    final actions =
        <({bool danger, String label, Future<void> Function() run})>[
      (
        danger: false,
        label: mobileStrings(context).messageEmployer,
        run: openEmployerChat,
      ),
      if (!acceptedOffer)
        (
          danger: false,
          label: mobileStrings(context).showLocationOnMap,
          run: () async => openMaps(),
        ),
      if (!activeApplication)
        (
          danger: false,
          label: mobileStrings(context).applyForJob,
          run: apply,
        )
      else if (canWithdrawApplication)
        (
          danger: true,
          label: mobileStrings(context).withdrawApplication,
          run: withdrawApplication,
        ),
      if (canHandleOffer)
        (
          danger: false,
          label: mobileStrings(context).acceptOffer,
          run: () => acceptOffer(applicationId),
        ),
      if (canHandleOffer)
        (
          danger: true,
          label: mobileStrings(context).rejectOffer,
          run: () => rejectOffer(applicationId, appData),
        ),
    ];

    return StroykaSurface(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          buildWorkerStatusBadge(status),
          const Spacer(),
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.ink.withValues(alpha: 0.08),
              ),
            ),
            child: StroykaPopupMenuButton<int>(
              tooltip: mobileStrings(context).actions,
              enabled: !isApplying,
              icon: const Icon(Icons.more_vert, color: AppColors.ink),
              actions: [
                for (var i = 0; i < actions.length; i++)
                  StroykaMenuAction<int>(
                    value: i,
                    label: actions[i].label,
                    danger: actions[i].danger,
                  ),
              ],
              onSelected: (index) async {
                await actions[index].run();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget buildEmployerStats() {
    if (userId != activeJob.ownerId) return const SizedBox();

    void openApplicationsFor(String status) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EmployerApplicationsScreen(
            initialJobId: activeJob.id,
            initialStatus: status,
          ),
        ),
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("applications")
          .where("jobId", isEqualTo: activeJob.id)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(),
          );
        }

        final docs = snapshot.data!.docs;

        int inReview = 0;
        int offer = 0;
        int acceptedSlots = 0;
        int rejected = 0;

        for (var doc in docs) {
          final status =
              ((doc.data() as Map<String, dynamic>)["status"] ?? "pending")
                  .toString();

          if (status == "pending" ||
              status == "applied" ||
              status == "review" ||
              status == "in_review") {
            inReview++;
          }
          if (status == "offer_sent") offer++;
          if (OfferAcceptanceService.isAcceptedStatus(status)) {
            acceptedSlots += OfferAcceptanceService.applicationSlotCount(
              doc.data() as Map<String, dynamic>,
            );
          }
          if (status == "rejected" || status == "withdrawn") rejected++;
        }

        final spotsLeft =
            (activeJob.positions - acceptedSlots).clamp(0, activeJob.positions);
        final traceKey =
            "employer:${activeJob.id}:$spotsLeft:${activeJob.positions}:$acceptedSlots";
        if (_slotCounterLogKeys.add(traceKey)) {
          debugPrint(
            "SLOT_COUNTER_DISPLAY_SOURCE "
            "screen=JobDetailScreenEmployerStats "
            "file=lib/screens/job_details_screen.dart "
            "jobId=${activeJob.id} "
            "displayText=$spotsLeft/${activeJob.positions} left "
            "fieldsUsed=applications.status,applications.offer.selectedWorkerIds,job.positions "
            "fieldA=positions:${activeJob.positions} "
            "fieldB=acceptedApplications:$acceptedSlots "
            "fieldC=filledPositions:${activeJob.filledPositions} "
            "sourcePath=applications where jobId=${activeJob.id}",
          );
        }

        final stats = [
          (
            label: mobileStrings(context).applied,
            value: docs.length,
            color: AppColors.ink,
            status: "all"
          ),
          (
            label: mobileStrings(context).review,
            value: inReview,
            color: AppColors.greenDark,
            status: "pending"
          ),
          (
            label: mobileStrings(context).offers,
            value: offer,
            color: AppColors.green,
            status: "offer_sent"
          ),
          (
            label: mobileStrings(context).accepted,
            value: acceptedSlots,
            color: Colors.green,
            status: "offer_accepted"
          ),
          (
            label: mobileStrings(context).rejected,
            value: rejected,
            color: Colors.red,
            status: "rejected"
          ),
          (
            label: mobileStrings(context).left,
            value: spotsLeft,
            color: Colors.deepPurple,
            status: null
          ),
        ];

        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: StroykaSurface(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mobileStrings(context).applications,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: stats.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    mainAxisExtent: 42,
                  ),
                  itemBuilder: (context, index) {
                    final stat = stats[index];
                    return buildEmployerStatTile(
                      label: stat.label,
                      value: stat.value,
                      color: stat.color,
                      onTap: stat.status == null
                          ? null
                          : () => openApplicationsFor(stat.status!),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget buildEmployerStatTile({
    required String label,
    required int value,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: value > 0 ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.20)),
          ),
          child: Row(
            children: [
              Text(
                value.toString(),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildInfoTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
      children: [
        StroykaSurface(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (activeJob.shouldShowTrade)
                Text(
                  activeJob.trade,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                activeJob.displayTitle,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  metaPill(
                    mobileWorkFormat(context, activeJob.jobType),
                    icon: Icons.work_outline,
                    color: AppColors.ink,
                  ),
                  if (activeJob.duration.isNotEmpty)
                    metaPill(
                      activeJob.duration,
                      icon: Icons.schedule,
                      color: AppColors.greenDark,
                    ),
                  metaPill(
                    mobileStrings(context).labelValue(
                      mobileStrings(context).expectedStart,
                      activeJob.startDate == null
                          ? mobileStrings(context).notSpecified
                          : formatJobStartDate(activeJob.startDate),
                    ),
                    icon: Icons.event_outlined,
                    color: AppColors.ink,
                  ),
                  if (activeJob.listRateText.isNotEmpty)
                    metaPill(
                      activeJob.listRateText,
                      icon: Icons.payments_outlined,
                      color: AppColors.greenDark,
                    ),
                ],
              ),
              buildPositionsInfo(),
              if (activeJob.weeklyHours.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: [
                      const Icon(Icons.schedule, size: 18),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          mobileStrings(context)
                              .hoursPerWeekValue(activeJob.weeklyHours),
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              buildLocation(),
            ],
          ),
        ),
        const SizedBox(height: 12),
        StroykaSurface(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildDescription(),
              buildJobInfoSection(
                mobileStrings(context).responsibilities,
                activeJob.responsibilities,
              ),
              buildJobInfoSection(
                mobileStrings(context).candidateRequirements,
                activeJob.candidateRequirements,
              ),
              buildJobInfoSection(
                mobileStrings(context).requiredDocuments,
                activeJob.requiredDocuments,
              ),
              buildJobInfoSection(
                mobileStrings(context).additionalInformation,
                activeJob.additionalInformation,
              ),
            ],
          ),
        ),
        buildEmployerStats(),
      ],
    );
  }

  Widget metaPill(String label, {IconData? icon, Color? color}) {
    return AppChip(
      icon: icon,
      label: label,
      color: color ?? AppColors.greenDark,
    );
  }

  Widget buildPhotosTab() {
    if (activeJob.photos.isEmpty) {
      return Center(child: Text(mobileStrings(context).noPhotos));
    }

    return AppPhotoGridGallery(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      imageUrls: activeJob.photos,
      shrinkWrap: false,
      physics: const AlwaysScrollableScrollPhysics(),
    );
  }

  Widget buildCompanyTab() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: buildEmbeddedCompanyProfile(),
    );
  }

  Widget buildEmbeddedCompanyProfile() {
    final ownerId = activeJob.ownerId;
    if (ownerId.isEmpty || ownerId == "unknown") {
      return StroykaSurface(
        padding: const EdgeInsets.all(18),
        child: Text(mobileStrings(context).companyDetailsUnavailable),
      );
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: SafeProfileService().profile(ownerId).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.data!.exists) {
          return StroykaSurface(
            padding: const EdgeInsets.all(18),
            child: Text(mobileStrings(context).companyNotFound),
          );
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;
        final name = data["companyName"] ?? data["name"] ?? "Company";
        final description = data["bio"] ?? "";
        final address = data["location"] ?? "";
        final phone = data["phone"] ?? "";
        final contactPerson = data["contactPerson"] ?? "";
        final extraPhones = List<String>.from(data["phones"] ?? []);
        final website = data["website"] ?? "";
        final email = data["email"] ?? "";
        final companyGoals = data["companyGoals"]?.toString() ?? "";
        final companyAdvantages = data["companyAdvantages"]?.toString() ?? "";
        final companyClients = data["companyClients"]?.toString() ?? "";
        final companyWhoWeAre = data["companyWhoWeAre"]?.toString() ?? "";
        final companyHistory = data["companyHistory"]?.toString() ?? "";
        final contacts = (data["contacts"] as List<dynamic>? ?? [])
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final logo = data["photo"] ?? data["companyLogo"] ?? data["avatarUrl"];
        final headerImage =
            (data["profileHeaderImage"] ?? data["headerImage"])?.toString();
        final photos = List<String>.from(data["companyPhotos"] ?? []);
        final canViewAllCompanyJobs = userId == ownerId || role == "admin";

        Future<void> refreshCompanyProfile() async {
          setState(() => companyProfileRefreshTick++);
        }

        Widget refreshable(Widget child) {
          return RefreshIndicator(
            onRefresh: refreshCompanyProfile,
            child: child,
          );
        }

        return DefaultTabController(
          length: 4,
          child: Column(
            children: [
              StroykaProfileHeader(
                title: name.toString(),
                avatarUrl: logo is String ? logo : null,
                headerImageUrl: headerImage,
                fallbackIcon: Icons.business,
                margin: const EdgeInsets.only(bottom: 10),
              ),
              StroykaTabBar(
                labels: [
                  mobileStrings(context).info,
                  mobileStrings(context).contacts,
                  mobileStrings(context).vacancies,
                  mobileStrings(context).photos
                ],
                margin: EdgeInsets.zero,
              ),
              const SizedBox(height: 10),
              Expanded(
                child: TabBarView(
                  children: [
                    refreshable(
                      ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        children: [
                          CompanyInfoWidget(
                            description: description.toString(),
                            address: address.toString(),
                            companyGoals: companyGoals,
                            companyAdvantages: companyAdvantages,
                            companyClients: companyClients,
                            companyWhoWeAre: companyWhoWeAre,
                            companyHistory: companyHistory,
                          ),
                        ],
                      ),
                    ),
                    refreshable(
                      ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        children: [
                          CompanyContactsWidget(
                            phone: phone.toString(),
                            contactPerson: contactPerson.toString(),
                            extraPhones: extraPhones,
                            email: email.toString(),
                            website: website.toString(),
                            contacts: contacts,
                          ),
                        ],
                      ),
                    ),
                    FutureBuilder<List<Job>>(
                      key: ValueKey("company-jobs-$companyProfileRefreshTick"),
                      future: loadCompanyJobs(
                        ownerId: ownerId,
                        companyName: name.toString(),
                        canViewAllCompanyJobs: canViewAllCompanyJobs,
                      ),
                      builder: (context, jobsSnapshot) {
                        if (jobsSnapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        if (jobsSnapshot.hasError) {
                          return refreshable(
                            ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.zero,
                              children: [
                                StroykaSurface(
                                  padding: const EdgeInsets.all(18),
                                  child: Text(mobileStrings(context)
                                      .companyJobsLoadError),
                                ),
                              ],
                            ),
                          );
                        }

                        final jobs = jobsSnapshot.data ?? const <Job>[];

                        if (jobs.isEmpty) {
                          return refreshable(
                            ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.zero,
                              children: [
                                StroykaSurface(
                                  padding: const EdgeInsets.all(18),
                                  child: Text(mobileStrings(context)
                                      .noActiveCompanyJobs),
                                ),
                              ],
                            ),
                          );
                        }

                        return refreshable(
                          ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            itemCount: jobs.length + 1,
                            itemBuilder: (context, index) {
                              if (index == 0) {
                                return StroykaSurface(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(14),
                                  child: Text(
                                    "${jobs.where((job) => job.isOpenForHiring).length} active ${jobs.where((job) => job.isOpenForHiring).length == 1 ? "vacancy" : "vacancies"}",
                                    style: const TextStyle(
                                      color: AppColors.ink,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                );
                              }

                              final job = jobs[index - 1];
                              return JobCard(
                                job: job,
                                margin: const EdgeInsets.only(bottom: 10),
                                statusText: canViewAllCompanyJobs
                                    ? _companyJobStatusLabel(job)
                                    : null,
                                statusColor: canViewAllCompanyJobs
                                    ? _companyJobStatusColor(job)
                                    : null,
                              );
                            },
                          ),
                        );
                      },
                    ),
                    refreshable(
                      ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        children: [
                          if (photos.isEmpty)
                            StroykaSurface(
                              padding: const EdgeInsets.all(18),
                              child:
                                  Text(mobileStrings(context).noCompanyPhotos),
                            )
                          else
                            StroykaSurface(
                              padding: const EdgeInsets.all(18),
                              child: AppPhotoGridGallery(imageUrls: photos),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<List<Job>> loadCompanyJobs({
    required String ownerId,
    required String companyName,
    required bool canViewAllCompanyJobs,
  }) async {
    final jobsById = <String, Job>{};
    final normalizedOwnerId = ownerId.trim();
    final normalizedCompanyName = companyName.trim();
    final fields = ["ownerId", "employerId", "createdBy", "userId"];

    if (!canViewAllCompanyJobs) {
      try {
        final snapshot = await FirebaseFirestore.instance
            .collection("jobs")
            .where("moderationStatus", isEqualTo: "approved")
            .where("status", whereIn: ["active", "published", "open"]).get();
        for (final doc in snapshot.docs) {
          final data = doc.data();
          if (_jobDataBelongsToCompany(
            data,
            ownerId: normalizedOwnerId,
            companyName: normalizedCompanyName,
          )) {
            jobsById[doc.id] = Job.fromFirestore(doc.id, data);
          }
        }
      } catch (error) {
        debugPrint("Public company jobs query failed: $error");
      }

      return _sortCompanyJobs(jobsById.values);
    }

    for (final field in fields) {
      if (normalizedOwnerId.isEmpty) continue;
      try {
        final snapshot = await FirebaseFirestore.instance
            .collection("jobs")
            .where(field, isEqualTo: normalizedOwnerId)
            .get();
        for (final doc in snapshot.docs) {
          jobsById[doc.id] = Job.fromFirestore(doc.id, doc.data());
        }
      } catch (error) {
        debugPrint("Company jobs query failed for $field=$ownerId: $error");
      }
    }

    if (normalizedCompanyName.isNotEmpty) {
      for (final field in ["companyName", "company"]) {
        try {
          final snapshot = await FirebaseFirestore.instance
              .collection("jobs")
              .where(field, isEqualTo: normalizedCompanyName)
              .get();
          for (final doc in snapshot.docs) {
            final data = doc.data();
            if (_jobDataBelongsToCompany(
              data,
              ownerId: normalizedOwnerId,
              companyName: normalizedCompanyName,
            )) {
              jobsById[doc.id] = Job.fromFirestore(doc.id, data);
            }
          }
        } catch (error) {
          debugPrint(
            "Company jobs query failed for $field=$normalizedCompanyName: $error",
          );
        }
      }
    }

    if (jobsById.isEmpty) {
      try {
        final snapshot =
            await FirebaseFirestore.instance.collection("jobs").get();
        for (final doc in snapshot.docs) {
          final data = doc.data();
          if (_jobDataBelongsToCompany(
            data,
            ownerId: normalizedOwnerId,
            companyName: normalizedCompanyName,
          )) {
            jobsById[doc.id] = Job.fromFirestore(doc.id, data);
          }
        }
      } catch (error) {
        debugPrint("Company jobs fallback scan failed: $error");
      }
    }

    return _sortCompanyJobs(jobsById.values);
  }

  List<Job> _sortCompanyJobs(Iterable<Job> source) {
    final jobs = source
        .where(
          (job) => _isCompanyProfileVisibleJob(
            job,
            canViewAllCompanyJobs: true,
          ),
        )
        .toList();

    jobs.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });

    return jobs;
  }

  bool _jobDataBelongsToCompany(
    Map<String, dynamic> data, {
    required String ownerId,
    required String companyName,
  }) {
    final normalizedOwnerId = ownerId.trim();
    if (normalizedOwnerId.isNotEmpty) {
      for (final field in ["ownerId", "employerId", "createdBy", "userId"]) {
        final value = data[field]?.toString().trim();
        if (value == normalizedOwnerId) return true;
      }
    }

    final normalizedCompanyName = companyName.trim().toLowerCase();
    if (normalizedCompanyName.isEmpty) return false;
    for (final field in ["companyName", "company"]) {
      final value = data[field]?.toString().trim().toLowerCase();
      if (value == normalizedCompanyName) return true;
    }

    return false;
  }

  bool _isCompanyProfileVisibleJob(
    Job job, {
    required bool canViewAllCompanyJobs,
  }) {
    final status = job.status.trim().toLowerCase();
    if (status == "deleted") return false;
    if (canViewAllCompanyJobs) return true;

    final activeStatus = status.isEmpty ||
        status == "active" ||
        status == "published" ||
        status == "open";

    if (!activeStatus || job.isClosed) return false;
    return job.isOpenForHiring;
  }

  String _companyJobStatusLabel(Job job) {
    final strings = mobileStrings(context);
    if (job.moderationStatus == "pending_review") {
      return strings.pending.toUpperCase();
    }
    if (job.moderationStatus == "rejected") {
      return strings.rejected.toUpperCase();
    }
    if (job.isFullyFilled) return strings.filled.toUpperCase();
    return (job.isClosed ? strings.inactive : strings.active).toUpperCase();
  }

  Color _companyJobStatusColor(Job job) {
    if (job.moderationStatus == "pending_review") {
      return AppColors.blueprintLine;
    }
    if (job.moderationStatus == "rejected") return AppColors.danger;
    return job.isClosed || job.isFullyFilled
        ? AppColors.warning
        : AppColors.success;
  }

  @override
  Widget build(BuildContext context) {
    final applicationId = widget.applicationId;

    if (applicationId == null) {
      return buildScaffold(hasOffer: false);
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection("applications")
          .doc(applicationId)
          .snapshots(),
      builder: (context, snapshot) {
        final appData = snapshot.data?.data() as Map<String, dynamic>?;
        final offer = appData?["offer"];
        final status = appData?["status"]?.toString() ?? "";
        final hasOffer = offer is Map<String, dynamic> &&
            (status == "offer" ||
                status == "offer_sent" ||
                status == "accepted" ||
                status == "offer_accepted");

        return buildScaffold(
          hasOffer: hasOffer,
          appData: appData,
        );
      },
    );
  }

  Widget buildScaffold({
    required bool hasOffer,
    Map<String, dynamic>? appData,
  }) {
    return DefaultTabController(
      length: hasOffer ? 4 : 3,
      child: StroykaBackground(
        asset: AppAssets.backgroundForkliftSite,
        child: Scaffold(
          appBar: AppBar(
            title: Text(mobileStrings(context).job),
            actions: [
              if (role == "admin")
                IconButton(
                  tooltip: ModerationHoldService.isJobHeld(liveJobData())
                      ? mobileStrings(context).restoreVacancy
                      : mobileStrings(context).holdVacancy,
                  icon: Icon(ModerationHoldService.isJobHeld(liveJobData())
                      ? Icons.restore_outlined
                      : Icons.pause_circle_outline),
                  onPressed: ModerationHoldService.isJobHeld(liveJobData())
                      ? restoreVacancy
                      : holdVacancy,
                ),
              IconButton(
                tooltip: mobileStrings(context).reportJob,
                icon: const Icon(Icons.flag_outlined),
                onPressed: () => ReportService.showReportDialog(
                  context,
                  type: "job",
                  againstUserId: activeJob.ownerId,
                  jobId: activeJob.id,
                  applicationId: widget.applicationId,
                ),
              ),
            ],
          ),
          body: StroykaScreenBody(
            child: Column(
              children: [
                StroykaTabBar(
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                  labels: [
                    if (hasOffer) mobileStrings(context).offer,
                    mobileStrings(context).info,
                    mobileStrings(context).photos,
                    mobileStrings(context).aboutCompany,
                  ],
                ),
                buildWorkerJobActionHeader(),
                Expanded(
                  child: TabBarView(
                    children: [
                      if (hasOffer && appData != null)
                        buildYourOfferTab(appData),
                      buildInfoTab(),
                      buildPhotosTab(),
                      buildCompanyTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: userId == activeJob.ownerId
              ? SafeArea(
                  child: buildActionPanel(),
                )
              : null,
        ),
      ),
    );
  }
}
