import '../l10n/mobile_strings.dart';
import '../l10n/mobile_labels.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'chat_screen.dart';
import 'job_details_screen.dart';
import 'job_list_screen.dart';
import 'worker_profile_screen.dart';
import '../models/job.dart';
import '../services/application_activity_service.dart';
import '../services/mobile_offer_snapshot.dart';
import '../services/application_status_utils.dart';
import '../services/calendar_service.dart';
import '../services/chat_service.dart';
import '../services/notification_service.dart';
import '../services/offer_acceptance_service.dart';
import '../services/mobile_offer_service.dart';
import '../services/profile_communication_service.dart';
import '../services/safe_profile_service.dart';
import '../services/stroyka_action_feedback.dart';
import '../widgets/app_cached_image.dart';
import '../widgets/mobile_offer_flow.dart';
import '../widgets/app_photo_grid_gallery.dart';
import '../widgets/phone_link.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';

class ApplicationDetailsScreen extends StatefulWidget {
  final String applicationId;
  final Map<String, dynamic> data;
  final bool initialOfferTab;

  const ApplicationDetailsScreen({
    super.key,
    required this.applicationId,
    required this.data,
    this.initialOfferTab = false,
  });

  @override
  State<ApplicationDetailsScreen> createState() =>
      _ApplicationDetailsScreenState();
}

class _ApplicationDetailsScreenState extends State<ApplicationDetailsScreen> {
  final Set<String> selectedMembers = <String>{};
  bool _inactiveApplicationSnackShown = false;

  String get applicationId => widget.applicationId;
  Map<String, dynamic> get data => widget.data;

  String canonicalStatus(dynamic value) {
    return ApplicationStatusUtils.normalizeStatus(value);
  }

  Future<void> openChat(
    BuildContext context,
    Map<String, dynamic> source,
  ) async {
    final chatId = await chatIdForApplication(source);
    if (chatId == null || !context.mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(chatId: chatId),
      ),
    );
  }

  Future<void> openVacancyDetails(
    BuildContext context,
    Map<String, dynamic> source,
  ) async {
    final jobId = source["jobId"]?.toString().trim();
    if (jobId == null || jobId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).vacancyUnavailable)),
      );
      return;
    }

    final jobDoc =
        await FirebaseFirestore.instance.collection("jobs").doc(jobId).get();
    if (!context.mounted) return;

    final jobData = jobDoc.data();
    if (!jobDoc.exists || jobData == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).vacancyUnavailable)),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => JobDetailScreen(
          job: Job.fromFirestore(jobDoc.id, jobData),
          applicationId:
              FirebaseAuth.instance.currentUser?.uid == source["employerId"]
                  ? null
                  : applicationId,
        ),
      ),
    );
  }

  Future<void> updateWorkerActionStatus({
    required BuildContext context,
    required String status,
    required Map<String, dynamic> source,
  }) async {
    try {
      await ApplicationActivityService.updateStatus(
        applicationId: applicationId,
        status: status,
        unreadFor: ApplicationActivityService.employerRecipients(source),
      );

      if (status == "offer_rejected") {
        await NotificationService().notifyEmployerOfferDecision(
          applicationId: applicationId,
          applicationData: {
            ...source,
            "status": status,
          },
          status: status,
        );
      }
      if (context.mounted && status == "offer_rejected") {
        StroykaActionFeedback.showSuccess(
          context,
          semanticLabel: mobileStrings(context).offerRejected,
        );
      }
    } catch (e) {
      debugPrint("WORKER ACTION STATUS ERROR: $e");
      if (!context.mounted) return;
      StroykaActionFeedback.showError(
        context,
        message: status == "offer_rejected"
            ? mobileStrings(context).couldNotRejectOffer
            : mobileStrings(context).couldNotUpdateApplication,
        semanticLabel: mobileStrings(context).couldNotUpdateApplication,
      );
    }
  }

  Future<void> acceptOfferFromWorker(
    BuildContext context,
    Map<String, dynamic> source,
  ) async {
    final jobId = source["jobId"]?.toString();
    if (jobId == null || jobId.isEmpty) return;

    try {
      final currentUserId = FirebaseAuth.instance.currentUser?.uid;
      debugPrint(
        "OFFER_ACCEPT_HANDLER_START "
        "entryPoint=ApplicationDetailsScreen.acceptOfferFromWorker "
        "applicationId=$applicationId "
        "jobId=$jobId "
        "offerId=${source["offerId"] ?? ""} "
        "previousStatus=${source["status"] ?? ""} "
        "newStatus=offer_accepted",
      );
      final accepted = await OfferAcceptanceService.acceptOffer(
        applicationId: applicationId,
        currentUserId: currentUserId,
      );
      if (!accepted) return;

      if (currentUserId != null) {
        await ApplicationActivityService.markRead(applicationId, currentUserId);
        await NotificationService().markApplicationNotificationsRead(
          userId: currentUserId,
          applicationId: applicationId,
        );
      }

      final updatedApplication = await FirebaseFirestore.instance
          .collection("applications")
          .doc(applicationId)
          .get();
      final updatedData = updatedApplication.data();
      if (updatedData != null) {
        final offer = updatedData["offer"];
        try {
          await NotificationService().notifyEmployerOfferDecision(
            applicationId: applicationId,
            applicationData: updatedData,
            status: "offer_accepted",
          );
        } catch (e) {
          debugPrint("OFFER ACCEPTED NOTIFICATION ERROR: $e");
        }
        if (offer is Map<String, dynamic>) {
          try {
            await NotificationService().scheduleWorkerStartReminders(
              applicationId: applicationId,
              applicationData: updatedData,
              offer: offer,
            );
          } catch (e) {
            debugPrint("WORKER START REMINDER ERROR: $e");
          }
          try {
            if (!context.mounted) return;
            await addEmployerOfferToCalendar(context, updatedData);
          } catch (e) {
            debugPrint("OFFER CALENDAR ERROR: $e");
          }
        }
      }
      if (!context.mounted) return;
      StroykaActionFeedback.showSuccess(
        context,
        semanticLabel: mobileStrings(context).offerAccepted,
      );
    } catch (e) {
      debugPrint("ACCEPT OFFER ERROR: $e");
      if (!context.mounted) return;
      StroykaActionFeedback.showError(
        context,
        message: mobileStrings(context).couldNotAcceptOffer,
        semanticLabel: mobileStrings(context).couldNotAcceptOffer,
      );
    }
  }

  Future<void> addEmployerOfferToCalendar(
    BuildContext context,
    Map<String, dynamic> source,
  ) async {
    final offerRaw = source["offer"];
    if (offerRaw is! Map) return;

    final offer = Map<String, dynamic>.from(offerRaw);
    final jobTitle = source["jobTitle"]?.toString().trim().isNotEmpty == true
        ? source["jobTitle"].toString().trim()
        : "Construction job";
    final workerName =
        source["workerName"]?.toString().trim().isNotEmpty == true
            ? source["workerName"].toString().trim()
            : source["teamName"]?.toString().trim().isNotEmpty == true
                ? source["teamName"].toString().trim()
                : "Worker";
    final location = (source["jobAddress"] ??
            source["jobLocation"] ??
            source["siteAddress"] ??
            source["fullAddress"])
        ?.toString();
    final contactInfo = [
      source["workerPhone"]?.toString().trim() ?? "",
      source["workerEmail"]?.toString().trim() ?? "",
    ].where((value) => value.isNotEmpty).join(" / ");

    final added = await CalendarService.addOfferToCalendar(
      title: "$jobTitle - $workerName",
      offer: offer,
      fallbackLocation: location,
      workerName: workerName,
      contactInfo: contactInfo.isEmpty ? null : contactInfo,
    );

    if (!context.mounted) return;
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

  Future<void> withdrawWorkerApplication(BuildContext context) async {
    try {
      await FirebaseFirestore.instance
          .collection("applications")
          .doc(applicationId)
          .delete();

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).applicationWithdrawn)),
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const JobListScreen()),
        (_) => false,
      );
    } catch (e) {
      debugPrint("WITHDRAW APPLICATION DETAILS ERROR: $e");
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(mobileStrings(context).couldNotWithdrawApplication)),
      );
    }
  }

  Future<String?> chatIdForApplication(Map<String, dynamic> source) async {
    final isTeam = (source["type"] ?? "single") == "team";
    final employerId = source["employerId"]?.toString();
    final jobId = source["jobId"]?.toString();

    if (employerId == null ||
        employerId.isEmpty ||
        jobId == null ||
        jobId.isEmpty) {
      return null;
    }

    if (isTeam) {
      final teamId = source["teamId"]?.toString();
      final members = List<String>.from(source["members"] ?? [])
          .where((id) => id.trim().isNotEmpty)
          .toList();

      if (teamId == null || teamId.isEmpty || members.isEmpty) return null;

      return ChatService.getOrCreateTeamChat(
        teamId: teamId,
        employerId: employerId,
        jobId: jobId,
        members: members,
        applicationId: applicationId,
      );
    }

    final workerId = source["workerId"] ??
        source["userId"] ??
        (source["members"] != null && source["members"].isNotEmpty
            ? source["members"][0]
            : null);

    if (workerId == null) return null;

    return ChatService.getOrCreateChat(
      workerId: workerId.toString(),
      employerId: employerId,
      jobId: jobId,
      applicationId: applicationId,
    );
  }

  String composePhysicalAddress({
    required String street,
    String line2 = "",
    String line3 = "",
    required String city,
    String county = "",
    required String postcode,
    String country = "",
  }) {
    return [
      street.trim(),
      line2.trim(),
      line3.trim(),
      city.trim(),
      county.trim(),
      postcode.trim(),
      country.trim(),
    ].where((part) => part.isNotEmpty).join(", ");
  }

  Future<List<String>?> selectedWorkerNamesFor(
    BuildContext context,
    List<String> ids,
  ) async {
    final names = <String>[];
    for (final id in ids) {
      final doc = await SafeProfileService().profile(id).get();
      final data = doc.data();
      final isInactive = !doc.exists ||
          data?["deleted"] == true ||
          data?["accountDeleted"] == true ||
          data?["active"] == false ||
          data?["status"]?.toString() == "deleted";
      if (isInactive) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(mobileStrings(context).workersInactive),
            ),
          );
        }
        return null;
      }
      final name =
          (data?["name"] ?? data?["fullName"] ?? data?["displayName"] ?? "")
              .toString()
              .trim();
      names.add(name.isEmpty ? "Worker" : name);
    }
    return names;
  }

  Future<void> makeOfferForApplication(
    BuildContext context,
    Map<String, dynamic> source,
  ) async {
    if (!MobileOfferService.isTeam(source)) {
      await showMobileOfferReview(context,
          applicationId: applicationId, application: source);
      return;
    }

    final selectedIds = selectedMembers.toList();
    if (selectedIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).selectWorkers)),
      );
      return;
    }

    final names = await selectedWorkerNamesFor(context, selectedIds);
    if (names == null) return;
    if (!context.mounted) return;
    await showMobileOfferReview(
      context,
      applicationId: applicationId,
      application: source,
      selectedWorkerIds: selectedIds,
      selectedWorkerNames: names,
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

  Widget buildWorkerInfoSection(String title, dynamic value) {
    final text = value?.toString().trim() ?? "";
    if (text.isEmpty) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(text),
        ],
      ),
    );
  }

  Widget buildWorkerPhoneSection(dynamic value) {
    final phone = value?.toString().trim() ?? "";
    if (phone.isEmpty) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            mobileStrings(context).phone,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: PhoneLink(phone: phone, compact: true),
          ),
        ],
      ),
    );
  }

  String textFromListOrString(dynamic value) {
    if (value == null) return "";
    if (value is List) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .join("\n");
    }
    return value.toString();
  }

  String experienceDurationText(Map<String, dynamic> data) {
    final years = int.tryParse(data["experienceYears"]?.toString() ?? "") ?? 0;
    final months =
        int.tryParse(data["experienceMonths"]?.toString() ?? "") ?? 0;
    final parts = <String>[];

    if (years > 0) {
      parts.add("$years ${years == 1 ? "year" : "years"}");
    }
    if (months > 0) {
      parts.add("$months ${months == 1 ? "month" : "months"}");
    }

    return parts.join(" ");
  }

  List<Map<String, dynamic>> parseReferences(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) => item.values.any(
              (field) => field != null && field.toString().trim().isNotEmpty,
            ))
        .toList();
  }

  Widget buildReferencesSection(dynamic value) {
    final references = parseReferences(value);
    if (references.isEmpty) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            mobileStrings(context).references,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...references.map((reference) {
            final name = reference["name"]?.toString().trim() ?? "";
            final company = reference["company"]?.toString().trim() ?? "";
            final phone = reference["phone"]?.toString().trim() ?? "";
            final email = reference["email"]?.toString().trim() ?? "";

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (name.isNotEmpty)
                    Text(
                      name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  if (company.isNotEmpty) Text(company),
                  if (phone.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    PhoneLink(phone: phone),
                  ],
                  if (email.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(email),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<List<String>> loadPortfolioUrls(String userId) async {
    final urls = <String>[];

    final nestedSnapshot = await FirebaseFirestore.instance
        .collection("users")
        .doc(userId)
        .collection("portfolio")
        .get();

    for (final doc in nestedSnapshot.docs) {
      final data = doc.data();
      final url = data["imageUrl"] ?? data["image"];
      if (url != null) urls.add(url.toString());
    }

    final flatSnapshot = await FirebaseFirestore.instance
        .collection("portfolio")
        .where("userId", isEqualTo: userId)
        .get();

    for (final doc in flatSnapshot.docs) {
      final data = doc.data();
      final url = data["imageUrl"] ?? data["image"];
      if (url != null && !urls.contains(url.toString())) {
        urls.add(url.toString());
      }
    }

    return urls;
  }

  Stream<List<String>> portfolioUrlsStream(String userId) {
    return FirebaseFirestore.instance
        .collection("users")
        .doc(userId)
        .collection("portfolio")
        .snapshots()
        .asyncMap((nestedSnapshot) async {
      final urls = <String>[];

      for (final doc in nestedSnapshot.docs) {
        final data = doc.data();
        final url = data["imageUrl"] ?? data["image"];
        if (url != null) urls.add(url.toString());
      }

      final flatSnapshot = await FirebaseFirestore.instance
          .collection("portfolio")
          .where("userId", isEqualTo: userId)
          .get();

      for (final doc in flatSnapshot.docs) {
        final data = doc.data();
        final url = data["imageUrl"] ?? data["image"];
        if (url != null && !urls.contains(url.toString())) {
          urls.add(url.toString());
        }
      }

      return urls;
    });
  }

  Widget buildPortfolioGallery(String userId) {
    return StreamBuilder<List<String>>(
      stream: portfolioUrlsStream(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mobileStrings(context).workGallery,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              const LinearProgressIndicator(),
            ],
          );
        }

        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mobileStrings(context).workGallery,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Text(mobileStrings(context).couldNotLoadPortfolio),
            ],
          );
        }

        final items = snapshot.data ?? [];
        if (items.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mobileStrings(context).workGallery,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Text(mobileStrings(context).noPortfolio),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              mobileStrings(context).workGallery,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            AppPhotoGridGallery(imageUrls: items),
            const SizedBox(height: 20),
          ],
        );
      },
    );
  }

  Widget buildWorkerTeamsTab(String userId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("teams")
          .where("members", arrayContains: userId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final teams = snapshot.data!.docs;
        if (teams.isEmpty) {
          return Center(child: Text(mobileStrings(context).noTeamsFound));
        }

        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: teams.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final data = teams[index].data() as Map<String, dynamic>;
            final name = data["name"]?.toString().trim() ?? "Team";
            final members = List<String>.from(data["members"] ?? []);
            return StroykaSurface(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const CircleAvatar(child: Icon(Icons.groups_outlined)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        Text(
                          "${members.length} members",
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget buildTeamProfile(
    BuildContext context,
    Set<String> selectedMembers,
    Map<String, dynamic> source,
    Widget headerControls,
    Widget navigationActions, {
    bool includeHeader = true,
    bool includeNavigation = true,
    bool includeDescription = true,
    bool includeMembers = true,
  }) {
    final teamId = source["teamId"];
    final memberIds = List<String>.from(source["members"] ?? []);

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection("teams")
          .doc(teamId ?? "__missing_team__")
          .snapshots(),
      builder: (context, snapshot) {
        final team = snapshot.data?.data() as Map<String, dynamic>?;
        final teamName = team?["name"] ?? source["teamName"] ?? "Team";
        final description =
            team?["description"] ?? team?["bio"] ?? source["teamDescription"];
        final avatar = team?["avatarUrl"] ?? team?["photo"] ?? team?["logo"];
        final allSelected =
            memberIds.isNotEmpty && memberIds.every(selectedMembers.contains);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (includeHeader) ...[
              applicationHeaderCard(
                headerControls: headerControls,
                avatar: AppCachedCircleAvatar(
                  imageUrl: avatar?.toString(),
                  fallbackIcon: Icons.groups,
                  radius: 44,
                  backgroundColor: Colors.grey.shade300,
                  iconSize: 38,
                ),
                title: teamName.toString(),
                subtitle: "${memberIds.length} members",
              ),
            ],
            if (includeNavigation) navigationActions,
            const SizedBox(height: 24),
            if (includeDescription &&
                description != null &&
                description.toString().trim().isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mobileStrings(context).teamDescription,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(description.toString()),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            if (includeMembers) ...[
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        mobileStrings(context).teamMembers,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: memberIds.isEmpty
                          ? null
                          : () {
                              setState(() {
                                if (allSelected) {
                                  selectedMembers.clear();
                                } else {
                                  selectedMembers
                                    ..clear()
                                    ..addAll(memberIds);
                                }
                              });
                            },
                      child: Text(allSelected
                          ? mobileStrings(context).deselectAll
                          : mobileStrings(context).selectAll),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ...memberIds.map((memberId) {
                return StreamBuilder<DocumentSnapshot>(
                  stream: SafeProfileService().profile(memberId).snapshots(),
                  builder: (context, snap) {
                    if (!snap.hasData || !snap.data!.exists) {
                      return const SizedBox();
                    }

                    final user = snap.data!.data() as Map<String, dynamic>;
                    final userStatus =
                        user["status"]?.toString().trim().toLowerCase() ?? "";
                    if (user["deleted"] == true ||
                        user["accountDeleted"] == true ||
                        user["active"] == false ||
                        userStatus == "deleted") {
                      return const SizedBox.shrink();
                    }
                    final photo = user["photo"] ?? user["avatarUrl"];
                    final isSelected = selectedMembers.contains(memberId);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ListTile(
                        leading: AppCachedCircleAvatar(
                          imageUrl: photo?.toString(),
                          fallbackIcon: Icons.person,
                          backgroundColor: Colors.grey.shade300,
                        ),
                        title: Text(user["name"] ?? "Worker"),
                        subtitle: Text(user["trade"] ?? ""),
                        trailing: Checkbox(
                          value: isSelected,
                          onChanged: (value) {
                            setState(() {
                              if (value == true) {
                                selectedMembers.add(memberId);
                              } else {
                                selectedMembers.remove(memberId);
                              }
                            });
                          },
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => WorkerProfileScreen(
                                userId: memberId,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                );
              }),
            ],
            const SizedBox(height: 20),
          ],
        );
      },
    );
  }

  List<String> _teamPhotoUrls(Map<String, dynamic> data) {
    final values = <String>{};
    for (final key in const [
      "gallery",
      "galleryUrls",
      "photoUrls",
      "photos",
      "portfolio",
      "portfolioUrls",
    ]) {
      final raw = data[key];
      if (raw is List) {
        values.addAll(
          raw
              .map((item) => item?.toString().trim() ?? "")
              .where((item) => item.isNotEmpty),
        );
      }
    }
    return values.toList();
  }

  Widget buildTeamPhotosTab(Map<String, dynamic> source) {
    final teamId = source["teamId"]?.toString().trim();
    if (teamId == null || teamId.isEmpty) {
      final sourcePhotos = _teamPhotoUrls(source);
      if (sourcePhotos.isEmpty) {
        return Center(child: Text(mobileStrings(context).noTeamPhotos));
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        children: [
          StroykaSurface(
            padding: const EdgeInsets.all(18),
            child: AppPhotoGridGallery(imageUrls: sourcePhotos),
          ),
        ],
      );
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection("teams")
          .doc(teamId)
          .snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() as Map<String, dynamic>?;
        final documentPhotos = _teamPhotoUrls(data ?? source);
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection("teams")
              .doc(teamId)
              .collection("portfolio")
              .orderBy("createdAt", descending: true)
              .snapshots(),
          builder: (context, portfolioSnapshot) {
            final portfolioPhotos = (portfolioSnapshot.data?.docs ??
                    const <QueryDocumentSnapshot>[])
                .map((doc) => doc.data() as Map<String, dynamic>)
                .map((data) =>
                    (data["imageUrl"] ?? data["image"])?.toString() ?? "")
                .where((url) => url.trim().isNotEmpty)
                .toList();
            final photos = <String>{
              ...documentPhotos,
              ...portfolioPhotos,
            }.toList();
            if (photos.isEmpty) {
              return Center(child: Text(mobileStrings(context).noTeamPhotos));
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              children: [
                StroykaSurface(
                  padding: const EdgeInsets.all(18),
                  child: AppPhotoGridGallery(imageUrls: photos),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget applicationHeaderCard({
    required Widget headerControls,
    required Widget avatar,
    required String title,
    String? subtitle,
  }) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 172),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: headerControls,
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                avatar,
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    return StroykaBackground(
      asset: AppAssets.backgroundHighriseSunset,
      child: Scaffold(
        appBar: AppBar(title: Text(mobileStrings(context).application)),
        body: StroykaScreenBody(
          child: StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection("applications")
                .doc(applicationId)
                .snapshots(),
            builder: (context, applicationSnapshot) {
              if (!applicationSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!applicationSnapshot.data!.exists ||
                  applicationSnapshot.data!.data() == null) {
                return Center(
                    child: Text(mobileStrings(context).applicationNotFound));
              }

              final liveData =
                  applicationSnapshot.data!.data() as Map<String, dynamic>;

              if (currentUserId != null) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  ApplicationActivityService.markRead(
                    applicationId,
                    currentUserId,
                  );
                  NotificationService().markApplicationNotificationsRead(
                    userId: currentUserId,
                    applicationId: applicationId,
                  );
                });
              }

              final isTeam = (liveData["type"] ?? "single") == "team";
              final workerId = liveData["workerId"] ??
                  liveData["userId"] ??
                  (liveData["members"] != null && liveData["members"].isNotEmpty
                      ? liveData["members"][0]
                      : null);
              final employerId = liveData["employerId"]?.toString();
              final isEmployerViewer =
                  currentUserId != null && currentUserId == employerId;
              if (isEmployerViewer && liveData["viewedByEmployer"] != true) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  ApplicationActivityService.markViewedByEmployer(
                      applicationId);
                });
              }
              final status = canonicalStatus(liveData["status"]);
              final inactive = liveData["active"] == false ||
                  status == "inactive" ||
                  liveData["inactiveReason"] != null;
              final inactiveReason = liveData["inactiveReason"]?.toString();
              final inactiveMessage = inactiveReason == "worker_deleted_profile"
                  ? "This applicant has deleted their profile."
                  : "This vacancy is no longer active. The employer has deleted their profile.";

              if (inactive && !_inactiveApplicationSnackShown) {
                _inactiveApplicationSnackShown = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(inactiveMessage)),
                  );
                });
              }

              Widget statusBadge({required bool forEmployer}) {
                Color color;
                switch (status) {
                  case "negotiation":
                    color = AppColors.purple;
                    break;
                  case "offer_sent":
                    color = AppColors.greenDark;
                    break;
                  case "offer_withdrawn":
                    color = AppColors.warning;
                    break;
                  case "offer_accepted":
                  case "accepted":
                    color = AppColors.success;
                    break;
                  case "offer_rejected":
                    color = AppColors.danger;
                    break;
                  case "rejected":
                    color = AppColors.danger;
                    break;
                  case "withdrawn":
                    color = AppColors.muted;
                    break;
                  default:
                    color = AppColors.greenDark;
                }

                final label = mobileApplicationStatus(
                  context,
                  status,
                  forEmployer ? "employer" : "worker",
                );
                return AppChip.status(label, color: color);
              }

              Future<void> setEmployerStatus(String nextStatus) async {
                await ApplicationActivityService.updateStatus(
                  applicationId: applicationId,
                  status: nextStatus,
                  unreadFor: ApplicationActivityService.workerRecipients(
                    liveData,
                  ),
                );

                await NotificationService().notifyApplicationStatus(
                  applicationId: applicationId,
                  applicationData: liveData,
                  status: nextStatus,
                );
              }

              Future<void> startNegotiationAndOpenChat() async {
                await setEmployerStatus("negotiation");
                if (!context.mounted) return;
                await openChat(context, liveData);
              }

              Future<void> reopenRejectedApplication() async {
                await ApplicationActivityService.updateStatus(
                  applicationId: applicationId,
                  status: "negotiation",
                  unreadFor: ApplicationActivityService.workerRecipients(
                    liveData,
                  ),
                );

                await NotificationService().notifyApplicationReopened(
                  applicationId: applicationId,
                  applicationData: liveData,
                );
              }

              List<
                  ({
                    bool danger,
                    IconData icon,
                    String label,
                    Future<void> Function() run
                  })> employerMenuActions() {
                if (inactive) return [];

                final canRestartNegotiation = status == "pending" ||
                    status == "offer_withdrawn" ||
                    status == "offer_rejected";

                if (status == "rejected") {
                  return [
                    (
                      danger: false,
                      icon: Icons.chat_bubble_outline,
                      label: mobileStrings(context).message,
                      run: () => openChat(context, liveData),
                    ),
                    (
                      danger: false,
                      icon: Icons.replay_outlined,
                      label: mobileStrings(context).reopenApplication,
                      run: reopenRejectedApplication,
                    ),
                  ];
                }

                if (canRestartNegotiation) {
                  return [
                    (
                      danger: false,
                      icon: Icons.forum_outlined,
                      label: mobileStrings(context).messageNegotiation,
                      run: startNegotiationAndOpenChat,
                    ),
                    (
                      danger: false,
                      icon: Icons.local_offer_outlined,
                      label: mobileStrings(context).makeOfferVariant,
                      run: () => makeOfferForApplication(context, liveData),
                    ),
                    (
                      danger: true,
                      icon: Icons.close,
                      label: mobileStrings(context).reject,
                      run: () => setEmployerStatus("rejected"),
                    ),
                  ];
                }

                if (status == "negotiation") {
                  return [
                    (
                      danger: false,
                      icon: Icons.chat_bubble_outline,
                      label: mobileStrings(context).message,
                      run: () => openChat(context, liveData),
                    ),
                    (
                      danger: false,
                      icon: Icons.local_offer_outlined,
                      label: mobileStrings(context).makeOfferVariant,
                      run: () => makeOfferForApplication(context, liveData),
                    ),
                    (
                      danger: true,
                      icon: Icons.close,
                      label: mobileStrings(context).reject,
                      run: () => setEmployerStatus("rejected"),
                    ),
                  ];
                }

                if (status == "offer_sent") {
                  return [
                    (
                      danger: false,
                      icon: Icons.chat_bubble_outline,
                      label: mobileStrings(context).message,
                      run: () => openChat(context, liveData),
                    ),
                    (
                      danger: true,
                      icon: Icons.undo,
                      label: mobileStrings(context).withdrawOffer,
                      run: () => setEmployerStatus("offer_withdrawn"),
                    ),
                  ];
                }

                if (status == "offer_accepted" || status == "accepted") {
                  return [
                    (
                      danger: false,
                      icon: Icons.chat_bubble_outline,
                      label: mobileStrings(context).message,
                      run: () => openChat(context, liveData),
                    ),
                    (
                      danger: false,
                      icon: Icons.calendar_month_outlined,
                      label: mobileStrings(context).addToCalendar,
                      run: () => addEmployerOfferToCalendar(context, liveData),
                    ),
                  ];
                }

                return [];
              }

              List<
                  ({
                    bool danger,
                    IconData icon,
                    String label,
                    Future<void> Function() run
                  })> workerMenuActions() {
                if (inactive) return [];

                bool canCurrentWorkerActOnOffer() {
                  final offerRaw = liveData["offer"];
                  final offer = offerRaw is Map
                      ? Map<String, dynamic>.from(offerRaw)
                      : <String, dynamic>{};
                  final selectedWorkerIds = offer["selectedWorkerIds"];
                  if (selectedWorkerIds is! List || selectedWorkerIds.isEmpty) {
                    return true;
                  }
                  if (currentUserId == null) return false;
                  return selectedWorkerIds
                      .map((id) => id.toString())
                      .contains(currentUserId);
                }

                if (status == "pending") {
                  return [
                    (
                      danger: false,
                      icon: Icons.undo,
                      label: mobileStrings(context).withdrawApplicationVariant,
                      run: () => withdrawWorkerApplication(context),
                    ),
                  ];
                }

                if (status == "negotiation") {
                  return [
                    (
                      danger: false,
                      icon: Icons.chat_bubble_outline,
                      label: mobileStrings(context).message,
                      run: () => openChat(context, liveData),
                    ),
                  ];
                }

                if (status == "offer_sent") {
                  if (!canCurrentWorkerActOnOffer()) {
                    return [
                      (
                        danger: false,
                        icon: Icons.chat_bubble_outline,
                        label: mobileStrings(context).message,
                        run: () => openChat(context, liveData),
                      ),
                    ];
                  }

                  return [
                    (
                      danger: false,
                      icon: Icons.check_circle_outline,
                      label: mobileStrings(context).acceptOfferVariant,
                      run: () => acceptOfferFromWorker(
                            context,
                            liveData,
                          ),
                    ),
                    (
                      danger: true,
                      icon: Icons.cancel_outlined,
                      label: mobileStrings(context).rejectOfferVariant,
                      run: () => updateWorkerActionStatus(
                            context: context,
                            status: "offer_rejected",
                            source: liveData,
                          ),
                    ),
                  ];
                }

                if (status == "offer_accepted" ||
                    status == "accepted" ||
                    status == "offer_rejected" ||
                    status == "offer_withdrawn" ||
                    status == "rejected" ||
                    status == "withdrawn") {
                  return [
                    (
                      danger: false,
                      icon: Icons.chat_bubble_outline,
                      label: mobileStrings(context).message,
                      run: () => openChat(context, liveData),
                    ),
                  ];
                }

                return [];
              }

              Widget headerControls({required bool forEmployer}) {
                final actions =
                    forEmployer ? employerMenuActions() : workerMenuActions();

                return Row(
                  children: [
                    statusBadge(forEmployer: forEmployer),
                    const Spacer(),
                    if (actions.isEmpty)
                      IconButton(
                        tooltip: mobileStrings(context).noActionsAvailable,
                        onPressed: null,
                        icon: const Icon(Icons.more_vert),
                        color: AppColors.ink,
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color:
                                AppColors.blueprintLine.withValues(alpha: 0.36),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.glow.withValues(alpha: 0.12),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: StroykaPopupMenuButton<int>(
                          tooltip: mobileStrings(context).actions,
                          actions: [
                            for (var i = 0; i < actions.length; i++)
                              StroykaMenuAction<int>(
                                value: i,
                                label: actions[i].label,
                                icon: actions[i].icon,
                                danger: actions[i].danger,
                              ),
                          ],
                          onSelected: (index) async {
                            await actions[index].run();
                          },
                        ),
                      ),
                  ],
                );
              }

              Widget applicationNavigationActions() {
                final jobId = liveData["jobId"]?.toString().trim() ?? "";
                if (jobId.isEmpty) {
                  return const SizedBox.shrink();
                }

                return Material(
                  color: Colors.white.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => openVacancyDetails(context, liveData),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.work_outline, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            mobileStrings(context).viewVacancyVariant,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              Widget profileBody(Map<String, dynamic> user) {
                final name = user["name"] ?? "Worker";
                final trade = user["trade"] ?? "";
                final bio = user["bio"] ?? "";
                final location = user["location"] ?? "";
                final photo = user["photo"];
                final phone = user["phone"];
                final experience = user["experience"];
                final experienceDuration = experienceDurationText(user);
                final permits = user["permits"];
                final qualifications = user["qualifications"];
                final certifications = textFromListOrString(
                  user["certificationsText"] ?? user["certifications"],
                );
                final education = user["education"];
                final previousWork = user["previousWork"];
                final references = user["references"];
                final offerRaw = liveData["offer"];
                final hasOfferDetails = offerRaw is Map && offerRaw.isNotEmpty;

                String firstText(List<dynamic> values) {
                  for (final value in values) {
                    final text = value?.toString().trim() ?? "";
                    if (text.isNotEmpty) return text;
                  }
                  return "";
                }

                Widget workerHeader() {
                  final headerImage = firstText([
                    user["profileHeaderImage"],
                    user["headerImageUrl"],
                    user["headerImage"],
                    user["backgroundUrl"],
                    user["backgroundImage"],
                  ]);

                  return StroykaProfileHeader(
                    margin: EdgeInsets.zero,
                    title: name.toString(),
                    subtitle: trade.toString(),
                    avatarUrl: photo is String ? photo : null,
                    headerImageUrl: headerImage,
                    fallbackIcon: Icons.person,
                    headerControls:
                        headerControls(forEmployer: isEmployerViewer),
                    leftBottomAction: isEmployerViewer && phone != null
                        ? ProfileCommunicationService.circleAction(
                            icon: Icons.phone,
                            tooltip: mobileStrings(context).callWorker,
                            onPressed: () =>
                                ProfileCommunicationService.callPhone(
                              context,
                              profileData: user,
                              phone: phone.toString(),
                            ),
                          )
                        : null,
                    rightBottomAction: isEmployerViewer && workerId != null
                        ? ProfileCommunicationService.circleAction(
                            icon: Icons.chat_bubble_outline,
                            tooltip: mobileStrings(context).messageWorker,
                            onPressed: () => ProfileCommunicationService
                                .openDirectProfileChat(
                              context: context,
                              targetUserId: workerId.toString(),
                              targetRole: "worker",
                            ),
                          )
                        : null,
                  );
                }

                Widget teamHeader() {
                  final memberIds =
                      List<String>.from(liveData["members"] ?? []);
                  final teamId = liveData["teamId"]?.toString().trim() ?? "";
                  return StreamBuilder<DocumentSnapshot>(
                    stream: teamId.isEmpty
                        ? null
                        : FirebaseFirestore.instance
                            .collection("teams")
                            .doc(teamId)
                            .snapshots(),
                    builder: (context, snapshot) {
                      final teamData =
                          snapshot.data?.data() as Map<String, dynamic>?;
                      final merged = {
                        ...liveData,
                        if (teamData != null) ...teamData,
                      };
                      final teamName = firstText([
                        merged["name"],
                        merged["teamName"],
                      ]);
                      final avatar = firstText([
                        merged["avatarUrl"],
                        merged["photo"],
                        merged["logo"],
                      ]);
                      final headerImage = firstText([
                        merged["profileHeaderImage"],
                        merged["headerImageUrl"],
                        merged["headerImage"],
                        merged["backgroundUrl"],
                        merged["backgroundImage"],
                      ]);
                      return StroykaProfileHeader(
                        margin: EdgeInsets.zero,
                        title: teamName.isEmpty
                            ? mobileStrings(context).team
                            : teamName,
                        subtitle: "${memberIds.length} members",
                        avatarUrl: avatar,
                        headerImageUrl: headerImage,
                        fallbackIcon: Icons.groups,
                        headerControls:
                            headerControls(forEmployer: isEmployerViewer),
                        leftBottomAction: isEmployerViewer
                            ? ProfileCommunicationService.circleAction(
                                icon: Icons.phone,
                                tooltip: mobileStrings(context).callTeam,
                                onPressed: () async {
                                  final phone =
                                      await ProfileCommunicationService
                                          .teamPhone(
                                    merged,
                                  );
                                  if (!context.mounted) return;
                                  await ProfileCommunicationService.callPhone(
                                    context,
                                    profileData: merged,
                                    phone: phone,
                                  );
                                },
                              )
                            : null,
                        rightBottomAction: isEmployerViewer && teamId.isNotEmpty
                            ? ProfileCommunicationService.circleAction(
                                icon: Icons.chat_bubble_outline,
                                tooltip: mobileStrings(context).messageTeam,
                                onPressed: () => ProfileCommunicationService
                                    .openTeamProfileChat(
                                  context: context,
                                  teamId: teamId,
                                  teamName:
                                      teamName.isEmpty ? "Team" : teamName,
                                  memberIds: memberIds,
                                ),
                              )
                            : null,
                      );
                    },
                  );
                }

                Widget offerTab() {
                  final offer = Map<String, dynamic>.from(offerRaw as Map);
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                    children: [
                      StroykaSurface(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            headerControls(forEmployer: true),
                            const SizedBox(height: 16),
                            Text(
                              mobileStrings(context).offerDetails,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ...buildOfferDetails(offer),
                            if (status == "offer_accepted" ||
                                status == "accepted") ...[
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: () => addEmployerOfferToCalendar(
                                    context, liveData),
                                icon: const Icon(Icons.calendar_month_outlined),
                                label:
                                    Text(mobileStrings(context).addToCalendar),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                mobileStrings(context).offerAcceptedVariant,
                                style: const TextStyle(
                                  color: AppColors.success,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                            if (status == "offer_rejected")
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  mobileStrings(context).offerRejectedVariant,
                                  style: const TextStyle(
                                    color: AppColors.danger,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                }

                Widget infoTab() {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                    children: [
                      StroykaSurface(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildWorkerInfoSection("Location", location),
                            buildWorkerInfoSection("About worker", bio),
                            buildWorkerInfoSection(
                                "Work experience", experienceDuration),
                            buildWorkerInfoSection(
                                "Experience details", experience),
                            buildWorkerInfoSection(
                                "Permits / licences", permits),
                            buildWorkerInfoSection(
                                "Qualifications", qualifications),
                            buildWorkerInfoSection(
                                "Certifications", certifications),
                            buildWorkerInfoSection(
                                "Education (optional)", education),
                            buildWorkerInfoSection(
                                "Previous work", previousWork),
                          ],
                        ),
                      ),
                    ],
                  );
                }

                Widget contactsTab() {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                    children: [
                      StroykaSurface(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildWorkerPhoneSection(phone),
                            buildReferencesSection(references),
                          ],
                        ),
                      ),
                    ],
                  );
                }

                Widget teamInfoTab() {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                    children: [
                      StroykaSurface(
                        padding: const EdgeInsets.all(18),
                        child: buildTeamProfile(
                          context,
                          selectedMembers,
                          liveData,
                          headerControls(forEmployer: isEmployerViewer),
                          applicationNavigationActions(),
                          includeHeader: false,
                          includeNavigation: false,
                          includeDescription: true,
                          includeMembers: false,
                        ),
                      ),
                    ],
                  );
                }

                Widget teamContactsTab() {
                  final teamId = liveData["teamId"]?.toString().trim() ?? "";
                  return StreamBuilder<DocumentSnapshot>(
                    stream: teamId.isEmpty
                        ? null
                        : FirebaseFirestore.instance
                            .collection("teams")
                            .doc(teamId)
                            .snapshots(),
                    builder: (context, teamSnapshot) {
                      final teamData =
                          teamSnapshot.data?.data() as Map<String, dynamic>?;
                      final merged = {
                        ...liveData,
                        if (teamData != null) ...teamData,
                      };
                      final leaderId = firstText([
                        merged["leaderId"],
                        merged["ownerId"],
                        merged["createdBy"],
                      ]);
                      if (leaderId.isEmpty) {
                        return Center(
                          child: Text(mobileStrings(context).noTeamContact),
                        );
                      }

                      return StreamBuilder<DocumentSnapshot>(
                        stream:
                            SafeProfileService().profile(leaderId).snapshots(),
                        builder: (context, leaderSnapshot) {
                          final leader = leaderSnapshot.data?.data()
                              as Map<String, dynamic>?;
                          final leaderStatus = leader?["status"]
                                  ?.toString()
                                  .trim()
                                  .toLowerCase() ??
                              "";
                          if (leader == null ||
                              leader["deleted"] == true ||
                              leader["accountDeleted"] == true ||
                              leader["active"] == false ||
                              leaderStatus == "deleted") {
                            return Center(
                              child: Text(mobileStrings(context).noTeamContact),
                            );
                          }
                          final phone = firstText([
                            merged["phone"],
                            merged["contactPhone"],
                            merged["teamPhone"],
                            leader["phone"],
                          ]);
                          final email = firstText([
                            merged["email"],
                            merged["contactEmail"],
                            merged["teamEmail"],
                            leader["email"],
                          ]);
                          return ListView(
                            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                            children: [
                              StroykaSurface(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      mobileStrings(context).teamLeaderContact,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      leader["name"]?.toString() ??
                                          "Team leader",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (phone.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      PhoneLink(phone: phone),
                                    ],
                                    if (email.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Text(email),
                                    ],
                                    if (phone.isEmpty && email.isEmpty) ...[
                                      const SizedBox(height: 10),
                                      Text(mobileStrings(context)
                                          .noContactDetails),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  );
                }

                Widget teamMembersTab() {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                    children: [
                      StroykaSurface(
                        padding: const EdgeInsets.all(18),
                        child: buildTeamProfile(
                          context,
                          selectedMembers,
                          liveData,
                          headerControls(forEmployer: isEmployerViewer),
                          applicationNavigationActions(),
                          includeHeader: false,
                          includeNavigation: false,
                          includeDescription: false,
                          includeMembers: true,
                        ),
                      ),
                    ],
                  );
                }

                if (isEmployerViewer) {
                  final labels = <String>[
                    if (hasOfferDetails) mobileStrings(context).offer,
                    mobileStrings(context).info,
                    mobileStrings(context).contacts,
                    mobileStrings(context).photos,
                    isTeam
                        ? mobileStrings(context).teamMembers
                        : mobileStrings(context).teams,
                  ];
                  final pages = <Widget>[
                    if (hasOfferDetails) offerTab(),
                    if (isTeam) teamInfoTab() else infoTab(),
                    if (isTeam) teamContactsTab() else contactsTab(),
                    if (isTeam)
                      buildTeamPhotosTab(liveData)
                    else
                      ListView(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                        children: [
                          StroykaSurface(
                            padding: const EdgeInsets.all(18),
                            child: buildPortfolioGallery(
                              workerId.toString(),
                            ),
                          ),
                        ],
                      ),
                    if (isTeam)
                      teamMembersTab()
                    else
                      buildWorkerTeamsTab(workerId.toString()),
                  ];

                  return DefaultTabController(
                    length: labels.length,
                    initialIndex: hasOfferDetails && widget.initialOfferTab
                        ? 0
                        : (hasOfferDetails ? 1 : 0),
                    child: Column(
                      children: [
                        StroykaTabBar(
                          margin: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                          labels: labels,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                          child: Column(
                            children: [
                              if (isTeam) teamHeader() else workerHeader(),
                              const SizedBox(height: 10),
                              applicationNavigationActions(),
                            ],
                          ),
                        ),
                        Expanded(
                          child: TabBarView(children: pages),
                        ),
                      ],
                    ),
                  );
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: StroykaSurface(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (inactive) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.warning.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color:
                                    AppColors.warning.withValues(alpha: 0.42),
                              ),
                            ),
                            child: Text(
                              inactiveMessage,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (!isTeam) ...[
                          workerHeader(),
                          applicationNavigationActions(),
                          const SizedBox(height: 30),
                          buildWorkerPhoneSection(phone),
                          buildWorkerInfoSection("Location", location),
                          buildWorkerInfoSection("About worker", bio),
                          buildWorkerInfoSection(
                              "Work experience", experienceDuration),
                          buildWorkerInfoSection(
                              "Experience details", experience),
                          buildWorkerInfoSection("Permits / licences", permits),
                          buildWorkerInfoSection(
                              "Qualifications", qualifications),
                          buildWorkerInfoSection(
                              "Certifications", certifications),
                          buildWorkerInfoSection(
                              "Education (optional)", education),
                          buildWorkerInfoSection("Previous work", previousWork),
                          buildReferencesSection(references),
                        ],
                        if (isTeam)
                          buildTeamProfile(
                            context,
                            selectedMembers,
                            liveData,
                            headerControls(forEmployer: isEmployerViewer),
                            applicationNavigationActions(),
                          )
                        else
                          buildPortfolioGallery(workerId.toString()),
                      ],
                    ),
                  ),
                );
              }

              if (workerId == null) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: StroykaSurface(
                    padding: const EdgeInsets.all(18),
                    child: headerControls(forEmployer: isEmployerViewer),
                  ),
                );
              }

              return StreamBuilder<DocumentSnapshot>(
                stream: SafeProfileService().profile(workerId).snapshots(),
                builder: (context, userSnapshot) {
                  if (!userSnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (!userSnapshot.data!.exists) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: StroykaSurface(
                        padding: const EdgeInsets.all(18),
                        child: headerControls(forEmployer: isEmployerViewer),
                      ),
                    );
                  }

                  final user =
                      userSnapshot.data!.data() as Map<String, dynamic>;
                  return profileBody(user);
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
