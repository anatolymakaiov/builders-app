import '../l10n/mobile_strings.dart';
import '../l10n/mobile_labels.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'team_details_screen.dart';

import 'edit_profile_screen.dart';
import '../services/application_activity_service.dart';
import '../services/mobile_offer_snapshot.dart';
import '../services/calendar_service.dart';
import '../services/chat_service.dart';
import '../services/moderation_hold_service.dart';
import '../services/notification_service.dart';
import '../services/mobile_offer_service.dart';
import '../services/profile_communication_service.dart';
import '../services/safe_profile_service.dart';
import '../services/report_service.dart';
import '../services/stroyka_action_feedback.dart';
import '../services/support_request_service.dart';
import 'chat_screen.dart';
import '../widgets/mobile_offer_flow.dart';
import '../widgets/mobile_language_menu.dart';
import '../widgets/profile_circle_icon.dart';
import '../widgets/service_directory_page.dart';
import 'application_details_screen.dart';
import '../widgets/phone_link.dart';
import '../widgets/profile_hamburger_menu.dart';
import '../widgets/account_switcher.dart';
import '../services/multi_account_service.dart';
import '../services/worker_availability_service.dart';
import '../services/worker_assignment_service.dart';
import 'worker_calendar_screen.dart';
import '../widgets/worker_availability_editor.dart';
import '../services/job_taxonomy_service.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';
import '../widgets/app_photo_grid_gallery.dart';
import '../widgets/worker_review_workflow.dart';
import '../models/worker_review.dart';
import '../widgets/worker_rating_reviews.dart';

class WorkerProfileScreen extends StatefulWidget {
  final String userId;
  final String? jobId;
  final String? employerId;
  final String? openedFrom;
  final String? returnToTeamId;

  const WorkerProfileScreen({
    super.key,
    required this.userId,
    this.jobId,
    this.employerId,
    this.openedFrom,
    this.returnToTeamId,
  });

  @override
  State<WorkerProfileScreen> createState() => _WorkerProfileScreenState();
}

class _WorkerProfileScreenState extends State<WorkerProfileScreen> {
  String get userId => widget.userId;
  String? get jobId => widget.jobId;
  String? get employerId => widget.employerId;
  String? get openedFrom => widget.openedFrom;
  String? get returnToTeamId => widget.returnToTeamId;
  (String, String?, String?, String?)? _profileKey;
  Stream<Map<String, dynamic>>? _profileStream;

  Stream<Map<String, dynamic>> _watchProfile(
      String? viewerId, bool isMyProfile) {
    final key = (widget.userId, widget.jobId, widget.employerId, viewerId);
    if (key == _profileKey && _profileStream != null) return _profileStream!;
    _profileKey = key;
    final userId = this.userId;
    final jobId = this.jobId;
    final employerId = this.employerId;
    return _profileStream = SafeProfileService()
        .profile(userId)
        .snapshots()
        .asyncMap((userSnap) async {
      final userData = userSnap.data() ?? <String, dynamic>{};

      String? applicationId;

      if (jobId != null && employerId != null) {
        final workerQuery = await FirebaseFirestore.instance
            .collection("applications")
            .where("jobId", isEqualTo: jobId)
            .where("employerId", isEqualTo: employerId)
            .where("workerId", isEqualTo: userId)
            .get();

        final applicantQuery = await FirebaseFirestore.instance
            .collection("applications")
            .where("jobId", isEqualTo: jobId)
            .where("employerId", isEqualTo: employerId)
            .where("applicantId", isEqualTo: userId)
            .get();

        final appDocs = {
          for (final doc in [...workerQuery.docs, ...applicantQuery.docs])
            doc.id: doc,
        }.values.toList();

        appDocs.sort((a, b) {
          final aData = a.data();
          final bData = b.data();
          final aTime = ApplicationActivityService.activityDate(aData);
          final bTime = ApplicationActivityService.activityDate(bData);
          return bTime.compareTo(aTime);
        });

        if (appDocs.isNotEmpty) {
          final appDoc = appDocs.first;
          applicationId = appDoc.id;
        }
      }

      String? currentRole;
      if (viewerId != null && !isMyProfile) {
        final currentSnap = await FirebaseFirestore.instance
            .collection("users")
            .doc(viewerId)
            .get();
        currentRole = currentSnap.data()?["role"]?.toString().toLowerCase();
      }

      return {
        "user": userData,
        "applicationId": applicationId,
        "currentRole": currentRole,
      };
    });
  }

  bool get openedFromTeam =>
      openedFrom == "team" && (returnToTeamId?.trim().isNotEmpty ?? false);

  Widget _buildOwnAssignments(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StreamBuilder<List<WorkerAssignment>>(
            stream: WorkerAssignmentService().watchOwn(userId),
            builder: (context, snapshot) {
              final assignments = snapshot.data ?? const <WorkerAssignment>[];
              if (assignments.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: StroykaSurface(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(mobileStrings(context).currentNextWork,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      for (final assignment in assignments)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(assignment.siteName),
                          subtitle: Text([
                            assignment.employerName,
                            assignment.tradeName,
                            if (assignment.startDate != null)
                              'Starts ${assignment.startDate!.day}/${assignment.startDate!.month}',
                            if (assignment.expectedEndDate != null)
                              'Ends ${assignment.expectedEndDate!.day}/${assignment.expectedEndDate!.month}',
                          ].where((value) => value.isNotEmpty).join(' · ')),
                          trailing: Text(assignment.status),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      );

  Future<String?> askHoldMessage(BuildContext context) async {
    final controller = TextEditingController();
    String? errorText;
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(mobileStrings(context).holdWorker),
              content: TextField(
                controller: controller,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: mobileStrings(context).messageToWorker,
                  hintText: mobileStrings(context).holdProfileReason,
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
    await Future<void>.delayed(const Duration(milliseconds: 16));
    controller.dispose();
    return result;
  }

  Future<void> holdProfile(BuildContext context) async {
    ModerationHoldService.logHoldLifecycle(
      "HOLD PROFILE BUTTON PRESSED",
      context,
    );
    final messenger = ScaffoldMessenger.maybeOf(context);
    final route = ModalRoute.of(context);
    ModerationHoldService.logHoldLifecycle(
        "HOLD PROFILE CONFIRM OPEN", context);
    final message = await askHoldMessage(context);
    ModerationHoldService.logHoldLifecycleState(
      "HOLD PROFILE CONFIRM CLOSED",
      mounted: context.mounted,
      routeIsCurrent: route?.isCurrent,
    );
    if (message == null || message.trim().isEmpty) return;
    await Future<void>.delayed(const Duration(milliseconds: 16));
    if (!context.mounted) return;
    final service = ModerationHoldService();
    ModerationHoldService.logHoldLifecycleState(
      "HOLD PROFILE WRITE START",
      mounted: context.mounted,
      routeIsCurrent: route?.isCurrent,
    );
    await service.holdUser(
      targetUserId: userId,
      role: "worker",
      message: message,
    );
    ModerationHoldService.logHoldLifecycleState(
      "HOLD PROFILE WRITE SUCCESS",
      mounted: context.mounted,
      routeIsCurrent: route?.isCurrent,
    );
    if (!context.mounted) return;
    ModerationHoldService.logHoldLifecycleState(
      "HOLD PROFILE MESSAGE START",
      mounted: context.mounted,
      routeIsCurrent: route?.isCurrent,
    );
    await service.sendAdminHoldMessage(
      userId: userId,
      role: "worker",
      title: 'Profile temporarily suspended',
      message: message,
      relatedTargetType: "profile_hold",
      relatedTargetId: userId,
    );
    ModerationHoldService.logHoldLifecycleState(
      "HOLD PROFILE MESSAGE SUCCESS",
      mounted: context.mounted,
      routeIsCurrent: route?.isCurrent,
    );
    if (!context.mounted) return;
    ModerationHoldService.logHoldLifecycleState(
      "HOLD PROFILE UI UPDATE START",
      mounted: context.mounted,
      routeIsCurrent: route?.isCurrent,
    );
    ModerationHoldService.showCapturedSnackBar(
      messenger,
      "Profile temporarily suspended.",
    );
    ModerationHoldService.logHoldLifecycleState(
      "HOLD PROFILE UI UPDATE END",
      mounted: context.mounted,
      routeIsCurrent: route?.isCurrent,
    );
    ModerationHoldService.logHoldLifecycleState(
      "HOLD PROFILE NAVIGATION START",
      mounted: context.mounted,
      routeIsCurrent: route?.isCurrent,
    );
    ModerationHoldService.logHoldLifecycleState(
      "HOLD PROFILE NAVIGATION END",
      mounted: context.mounted,
      routeIsCurrent: route?.isCurrent,
    );
  }

  Future<void> restoreProfile(BuildContext context) async {
    await ModerationHoldService().restoreUser(userId);
    if (!context.mounted) return;
    ModerationHoldService.showSafeSnackBar(
      context,
      "Profile restored.",
    );
  }

  void openAdminInbox(BuildContext context) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminInboxScreen(
          userId: userId,
          role: "worker",
        ),
      ),
    );
  }

  Future<void> returnToTeam(BuildContext context) async {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
      return;
    }

    final teamId = returnToTeamId?.trim();
    if (teamId == null || teamId.isEmpty) return;

    try {
      final teamSnap = await FirebaseFirestore.instance
          .collection("teams")
          .doc(teamId)
          .get();
      if (!context.mounted) return;

      if (!teamSnap.exists) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).teamUnavailable)),
        );
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => TeamDetailsScreen(
            teamId: teamId,
            teamData: teamSnap.data() ?? <String, dynamic>{},
          ),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).teamUnavailable)),
      );
    }
  }

  Widget buildInfoSection(String title, dynamic value) {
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

  Widget buildPhoneSection(dynamic value) {
    final phone = value?.toString().trim() ?? "";
    if (phone.isEmpty) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Phone",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          PhoneLink(phone: phone),
        ],
      ),
    );
  }

  Widget buildWorkerContactsSection(Map<String, dynamic> data) {
    final rows = <Widget>[];

    void addTextRow(String label, IconData icon, dynamic value) {
      final text = value?.toString().trim() ?? "";
      if (text.isEmpty) return;

      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.greenDark, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      text,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final phone = data["phone"]?.toString().trim() ?? "";
    if (phone.isNotEmpty) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(left: 30, bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Phone",
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              PhoneLink(phone: phone),
            ],
          ),
        ),
      );
    }

    final extraPhones = List<String>.from(data["phones"] ?? [])
        .map((phone) => phone.trim())
        .where((phone) => phone.isNotEmpty)
        .toList();
    if (extraPhones.isNotEmpty) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(left: 30, bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Additional phones",
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              ...extraPhones.map(
                (phone) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: PhoneLink(phone: phone, compact: true),
                ),
              ),
            ],
          ),
        ),
      );
    }

    addTextRow("Email", Icons.email_outlined, data["email"]);
    addTextRow("Location", Icons.place_outlined, data["location"]);
    addTextRow("Contact name", Icons.person_outline, data["name"]);
    addTextRow("Contact person", Icons.badge_outlined, data["contactPerson"]);
    addTextRow(
      "Nickname",
      Icons.alternate_email,
      data["nickname"] ?? data["username"] ?? data["nickName"],
    );

    if (rows.isEmpty) {
      return const Text(
        "No contact details available",
        style: TextStyle(
          color: AppColors.muted,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows,
    );
  }

  List<Widget> buildOfferDetails(
      BuildContext context, Map<String, dynamic> offer) {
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

  Future<void> openExpandedOfferDialog(
    BuildContext context, {
    required String applicationId,
    required Map<String, dynamic> applicationData,
  }) async {
    if (MobileOfferService.isTeam(applicationData)) {
      await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => ApplicationDetailsScreen(
          applicationId: applicationId,
          data: applicationData,
        ),
      ));
      return;
    }
    await showMobileOfferReview(
      context,
      applicationId: applicationId,
      application: applicationData,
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

  List<String> teamMemberIds(dynamic value) {
    if (value is! List) return [];

    return value
        .map((item) {
          if (item is String) return item;
          if (item is Map) return item["userId"]?.toString();
          return null;
        })
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet()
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
          const Text(
            "References",
            style: TextStyle(fontWeight: FontWeight.bold),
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

  Future<List<String>> loadPortfolioUrls() async {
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

  Stream<List<String>> portfolioUrlsStream() {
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

  Widget buildPortfolioGallery() {
    return StreamBuilder<List<String>>(
      stream: portfolioUrlsStream(),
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
            const SizedBox(height: 30),
          ],
        );
      },
    );
  }

  Widget buildReviewsSection(bool ownProfile) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection("users")
          .doc(userId)
          .collection("reviews")
          .snapshots(),
      builder: (context, snapshot) {
        final reviews = (snapshot.data?.docs ?? const [])
            .map((doc) => WorkerReview.fromMap(doc.id, doc.data()))
            .toList(growable: false);

        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      mobileStrings(context).employerReviews,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              if (ownProfile) ...[
                const SizedBox(height: 8),
                const WorkerReviewRequestsPanel(),
              ],
              const SizedBox(height: 8),
              if (snapshot.hasError)
                Text(mobileStrings(context).couldNotLoadReviews)
              else if (!snapshot.hasData)
                const LinearProgressIndicator()
              else
                WorkerRatingSummary(
                  reviews: reviews,
                  onViewReviews: () =>
                      showWorkerReviewsViewer(context, reviews),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget buildWorkerTeamsSection(BuildContext context, bool isMyProfile) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection("teams").snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final status = data["status"]?.toString().trim().toLowerCase() ?? "";
          if (data["deleted"] == true ||
              data["active"] == false ||
              status == "deleted" ||
              status == "inactive") {
            return false;
          }
          return teamMemberIds(data["members"]).contains(userId) ||
              data["ownerId"] == userId;
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isMyProfile) ...[
              const SizedBox(height: 7),
              SizedBox(
                width: 210,
                height: 55,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await showCreateTeamDialog(context, userId);
                  },
                  icon: const Icon(Icons.group_add),
                  label: Text(
                    mobileStrings(context).createTeam,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 7),
            Text(
              mobileStrings(context).workerTeams,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 10),
            if (docs.isEmpty)
              Text(mobileStrings(context).noWorkerTeams)
            else
              ...docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final name = data["name"] ?? "Team";
                final members = teamMemberIds(data["members"]);
                final avatarUrl = data["avatarUrl"] ?? data["photo"];
                final description = data["description"]?.toString().trim();

                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TeamDetailsScreen(
                          teamId: doc.id,
                          teamData: data,
                          showInternalChat: isMyProfile,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        StroykaAvatar(
                          imageUrl: avatarUrl is String ? avatarUrl : null,
                          fallbackIcon: Icons.groups,
                          size: 58,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name.toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (description != null && description.isNotEmpty)
                                Text(
                                  description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        Text(
                            mobileStrings(context).memberCount(members.length)),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_ios, size: 14),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  Widget buildLiveApplicationActions({
    required BuildContext context,
    required String applicationId,
    required String employerId,
    required String jobId,
  }) {
    String canonicalStatus(dynamic value) {
      final status = value?.toString().toLowerCase().trim() ?? "pending";
      if (status == "review" || status == "in_review" || status == "applied") {
        return "pending";
      }
      return status.isEmpty ? "pending" : status;
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection("applications")
          .doc(applicationId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.data!.exists) {
          return Text(mobileStrings(context).applicationNotFound);
        }

        final applicationData =
            snapshot.data!.data() as Map<String, dynamic>? ?? {};
        final status = canonicalStatus(applicationData["status"]);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (status == "pending" ||
                      status == "offer_withdrawn" ||
                      status == "offer_rejected") {
                    await ApplicationActivityService.updateStatus(
                      applicationId: applicationId,
                      status: "negotiation",
                      unreadFor: ApplicationActivityService.workerRecipients(
                        applicationData,
                      ),
                    );
                  }
                  final chatId = await ChatService.getOrCreateChat(
                    workerId: userId,
                    employerId: employerId,
                    jobId: jobId,
                    applicationId: applicationId,
                  );

                  if (!context.mounted) return;

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(chatId: chatId),
                    ),
                  );
                },
                child: Text(mobileStrings(context).messageNegotiation),
              ),
            ),
            if (status == "offer_sent") ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mobileStrings(context).offer,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (applicationData["offer"] is Map<String, dynamic>)
                      ...buildOfferDetails(
                        context,
                        applicationData["offer"] as Map<String, dynamic>,
                      )
                    else
                      Text(mobileStrings(context).noOfferDetails),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (status == "offer_accepted") ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  mobileStrings(context).workerHired,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.greenDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                status.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.greenDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Row(
              children: [
                if (status != "offer_accepted")
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: Colors.red),
                      ),
                      onPressed: () async {
                        await ApplicationActivityService.updateStatus(
                          applicationId: applicationId,
                          status: "rejected",
                          unreadFor:
                              ApplicationActivityService.workerRecipients(
                            applicationData,
                          ),
                        );
                      },
                      child: Text(mobileStrings(context).reject),
                    ),
                  ),
                if (status != "offer_accepted") const SizedBox(width: 10),
                if (status == "pending" || status == "negotiation")
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.action,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => openExpandedOfferDialog(
                        context,
                        applicationId: applicationId,
                        applicationData: applicationData,
                      ),
                      child: Text(mobileStrings(context).makeOffer),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget buildLiveApplicationHeaderControls({
    required BuildContext context,
    required String applicationId,
    required String employerId,
    required String jobId,
  }) {
    String canonicalStatus(dynamic value) {
      final status = value?.toString().toLowerCase().trim() ?? "pending";
      if (status == "review" || status == "in_review" || status == "applied") {
        return "pending";
      }
      return status.isEmpty ? "pending" : status;
    }

    Widget statusBadge(String status) {
      switch (status) {
        case "negotiation":
          return AppChip.status("Negotiation", color: AppColors.purple);
        case "offer_sent":
          return AppChip.status("Offer Sent", color: AppColors.greenDark);
        case "offer_withdrawn":
          return AppChip.status("Offer Withdrawn", color: AppColors.warning);
        case "offer_accepted":
        case "accepted":
          return AppChip.status("Hired", color: AppColors.success);
        case "offer_rejected":
          return AppChip.status("Offer Rejected", color: AppColors.danger);
        case "rejected":
          return AppChip.status("Rejected", color: AppColors.danger);
        case "withdrawn":
          return AppChip.status("Withdrawn", color: AppColors.muted);
        default:
          return AppChip.status("Pending", color: AppColors.greenDark);
      }
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection("applications")
          .doc(applicationId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return Row(
            children: [
              AppChip.status("Pending", color: AppColors.greenDark),
              const Spacer(),
              const SizedBox(width: 42, height: 42),
            ],
          );
        }

        final applicationData =
            snapshot.data!.data() as Map<String, dynamic>? ?? {};
        final status = canonicalStatus(applicationData["status"]);

        Future<void> updateStatus(String nextStatus) async {
          await ApplicationActivityService.updateStatus(
            applicationId: applicationId,
            status: nextStatus,
            unreadFor: ApplicationActivityService.workerRecipients(
              applicationData,
            ),
          );
        }

        Future<void> openMessage({required bool startNegotiation}) async {
          if (startNegotiation) {
            await updateStatus("negotiation");
          }

          final chatId = await ChatService.getOrCreateChat(
            workerId: userId,
            employerId: employerId,
            jobId: jobId,
            applicationId: applicationId,
          );

          if (!context.mounted) return;

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatScreen(chatId: chatId),
            ),
          );
        }

        Future<void> reopenRejectedApplication() async {
          await updateStatus("negotiation");

          await NotificationService().notifyApplicationReopened(
            applicationId: applicationId,
            applicationData: applicationData,
          );
        }

        Future<void> addAcceptedOfferToCalendar() async {
          final offerRaw = applicationData["offer"];
          if (offerRaw is! Map) return;

          final offer = Map<String, dynamic>.from(offerRaw);
          final jobTitle =
              applicationData["jobTitle"]?.toString().trim().isNotEmpty == true
                  ? applicationData["jobTitle"].toString().trim()
                  : "Construction job";
          final workerName =
              applicationData["workerName"]?.toString().trim().isNotEmpty ==
                      true
                  ? applicationData["workerName"].toString().trim()
                  : applicationData["teamName"]?.toString().trim().isNotEmpty ==
                          true
                      ? applicationData["teamName"].toString().trim()
                      : "Worker";
          final location = (applicationData["jobAddress"] ??
                  applicationData["jobLocation"] ??
                  applicationData["siteAddress"] ??
                  applicationData["fullAddress"])
              ?.toString();
          final contactInfo = [
            applicationData["workerPhone"]?.toString().trim() ?? "",
            applicationData["workerEmail"]?.toString().trim() ?? "",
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

        List<
            ({
              bool danger,
              IconData icon,
              String label,
              Future<void> Function() run
            })> actions() {
          final canStartNegotiation = status == "pending" ||
              status == "offer_withdrawn" ||
              status == "offer_rejected";

          if (status == "rejected") {
            return [
              (
                danger: false,
                icon: Icons.chat_bubble_outline,
                label: mobileStrings(context).message,
                run: () => openMessage(startNegotiation: false),
              ),
              (
                danger: false,
                icon: Icons.replay_outlined,
                label: mobileStrings(context).reopenApplication,
                run: reopenRejectedApplication,
              ),
            ];
          }

          if (canStartNegotiation) {
            return [
              (
                danger: false,
                icon: Icons.forum_outlined,
                label: mobileStrings(context).messageNegotiation,
                run: () => openMessage(startNegotiation: true),
              ),
              (
                danger: false,
                icon: Icons.local_offer_outlined,
                label: mobileStrings(context).makeOfferVariant,
                run: () => openExpandedOfferDialog(
                      context,
                      applicationId: applicationId,
                      applicationData: applicationData,
                    ),
              ),
              (
                danger: true,
                icon: Icons.close,
                label: mobileStrings(context).reject,
                run: () => updateStatus("rejected"),
              ),
            ];
          }

          if (status == "negotiation") {
            return [
              (
                danger: false,
                icon: Icons.chat_bubble_outline,
                label: mobileStrings(context).message,
                run: () => openMessage(startNegotiation: false),
              ),
              (
                danger: false,
                icon: Icons.local_offer_outlined,
                label: mobileStrings(context).makeOfferVariant,
                run: () => openExpandedOfferDialog(
                      context,
                      applicationId: applicationId,
                      applicationData: applicationData,
                    ),
              ),
              (
                danger: true,
                icon: Icons.close,
                label: mobileStrings(context).reject,
                run: () => updateStatus("rejected"),
              ),
            ];
          }

          if (status == "offer_sent") {
            return [
              (
                danger: false,
                icon: Icons.chat_bubble_outline,
                label: mobileStrings(context).message,
                run: () => openMessage(startNegotiation: false),
              ),
              (
                danger: true,
                icon: Icons.undo,
                label: mobileStrings(context).withdrawOffer,
                run: () => updateStatus("offer_withdrawn"),
              ),
            ];
          }

          if (status == "offer_accepted" || status == "accepted") {
            return [
              (
                danger: false,
                icon: Icons.chat_bubble_outline,
                label: mobileStrings(context).message,
                run: () => openMessage(startNegotiation: false),
              ),
              (
                danger: false,
                icon: Icons.calendar_month_outlined,
                label: mobileStrings(context).addToCalendar,
                run: addAcceptedOfferToCalendar,
              ),
            ];
          }

          return [
            (
              danger: false,
              icon: Icons.chat_bubble_outline,
              label: mobileStrings(context).message,
              run: () => openMessage(startNegotiation: false),
            ),
          ];
        }

        final menuActions = actions();

        return Row(
          children: [
            statusBadge(status),
            const Spacer(),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AppColors.blueprintLine.withValues(alpha: 0.36),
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
                  for (var i = 0; i < menuActions.length; i++)
                    StroykaMenuAction<int>(
                      value: i,
                      label: menuActions[i].label,
                      icon: menuActions[i].icon,
                      danger: menuActions[i].danger,
                    ),
                ],
                onSelected: (index) async {
                  await menuActions[index].run();
                },
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final isMyProfile = isAuthenticatedOwnProfile(currentUser?.uid, userId);
    final useTeamReturn = openedFromTeam;
    final showOwnProfileControls = isMyProfile && !useTeamReturn;

    Widget frame(Widget body, {Widget? services}) => Scaffold(
      resizeToAvoidBottomInset: false,
      drawer: showOwnProfileControls
          ? const ProfileHamburgerMenu(role: "worker")
          : null,
      appBar: AppBar(
        leadingWidth: showOwnProfileControls ? 48 : null,
        centerTitle: !showOwnProfileControls,
        titleSpacing: showOwnProfileControls ? 0 : null,
        leading: useTeamReturn
            ? IconButton(
                tooltip: mobileStrings(context).backToTeam,
                icon: const Icon(Icons.arrow_back),
                onPressed: () => returnToTeam(context),
              )
            : isMyProfile
                ? Builder(
                    builder: (context) => const ProfileHamburgerButton(),
                  )
                : null,
        title: showOwnProfileControls
            ? CurrentAccountIdentityButton(
                fallbackName: 'Worker',
                isEmployer: false,
                onPressed: () => showAccountSwitcher(
                  context,
                  web: false,
                  onCreateNewAccount: () async {
                    await MultiAccountService().prepareCreateNewAccount();
                    await NotificationService.signOutWithServiceDeviceRelease();
                  },
                ),
              )
            : Text(mobileStrings(context).workerProfile),
        actions: [
          if (services != null) services,
          if (showOwnProfileControls) ...[
            IconButton(
              tooltip: mobileStrings(context).support,
              icon: const Icon(Icons.support_agent_outlined),
              onPressed: () => SupportRequestService.showSupportDialog(context),
            ),

            /// ✏️ EDIT
            IconButton(
              tooltip: mobileStrings(context).editProfile,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final saved = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ProfileScreen(),
                  ),
                );
                if (!context.mounted || saved != true) return;
                StroykaActionFeedback.showSuccess(
                  context,
                  semanticLabel: mobileStrings(context).profileSaved,
                );
              },
            ),

            /// 🚪 LOGOUT
            IconButton(
              tooltip: mobileStrings(context).logout,
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await NotificationService.signOutWithServiceDeviceRelease();
              },
            ),
          ] else ...[
            IconButton(
              tooltip: mobileStrings(context).reportWorker,
              icon: const Icon(Icons.flag_outlined),
              onPressed: () => ReportService.showReportDialog(
                context,
                type: "worker",
                againstUserId: userId,
                jobId: jobId,
              ),
            ),
          ],
        ],
      ),
      body: body,
    );

    return StreamBuilder<Map<String, dynamic>>(
        stream: _watchProfile(currentUser?.uid, isMyProfile),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return frame(StroykaNotice(mobileStrings(context).loadError));
          }
          if (!snapshot.hasData) {
            return frame(const Center(child: CircularProgressIndicator()));
          }

          final result = snapshot.data!;
          final data = result["user"] as Map<String, dynamic>;
          final String? applicationId = result["applicationId"];
          final String? currentRole = result["currentRole"];
          final name = data["name"] ?? "Worker";
          final bio = data["bio"] ?? "";
          final location = data["location"] ?? data["townCity"] ?? "";
          final photo = data["photo"];
          final headerImage =
              (data["profileHeaderImage"] ?? data["headerImage"])?.toString();
          final phone = data["phone"];
          final experience = data["experience"];
          final experienceDuration = experienceDurationText(data);
          final permits = data["permits"];
          final qualifications = data["qualifications"];
          final certifications = textFromListOrString(
              data["certificationsText"] ?? data["certifications"]);
          final education = data["education"];
          final previousWork = data["previousWork"];
          final references = data["references"];
          final canShowActions = !isMyProfile &&
              currentRole == "employer" &&
              applicationId != null &&
              employerId != null &&
              jobId != null;
          final profileHeld = ModerationHoldService.isProfileHeld(data) ||
              (!isMyProfile && data["active"] == false);
          final isAdminViewer = currentRole == "admin";
          if (profileHeld) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              FocusManager.instance.primaryFocus?.unfocus();
            });
          }

          if (profileHeld && !isMyProfile && !isAdminViewer) {
            return frame(StroykaScreenBody(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: StroykaSurface(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_clock_outlined, size: 42),
                        const SizedBox(height: 12),
                        Text(
                          mobileStrings(context).profileUnavailable,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ));
          }

          final tabs = DefaultTabController(
            length: isMyProfile ? 5 : 4,
            child: StroykaScreenBody(
              child: Column(
                children: [
                  if (profileHeld && isMyProfile)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                      child: StroykaSurface(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline,
                                color: Colors.orange),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    ModerationHoldService.suspensionTitle,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    ModerationHoldService.suspensionMessage,
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    onPressed: () => openAdminInbox(context),
                                    icon: const Icon(
                                        Icons.mark_email_unread_outlined),
                                    label: Text(mobileStrings(context)
                                        .viewAdminMessage),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  StroykaProfileHeader(
                    leadingHeaderAction:
                        isMyProfile ? const MobileLanguageMenu() : null,
                    title: name.toString(),
                    subtitle: mobileProfileAvailability(context, data),
                    avatarUrl: photo is String ? photo : null,
                    headerImageUrl: headerImage,
                    fallbackIcon: Icons.person,
                    leftBottomAction: !isMyProfile && currentRole == "employer"
                        ? ProfileCommunicationService.circleAction(
                            icon: Icons.phone,
                            tooltip: mobileStrings(context).callWorker,
                            onPressed: () =>
                                ProfileCommunicationService.callPhone(
                              context,
                              profileData: data,
                              phone: phone?.toString(),
                            ),
                          )
                        : null,
                    rightBottomAction: !isMyProfile && currentUser != null
                        ? ProfileCommunicationService.circleAction(
                            icon: Icons.chat_bubble_outline,
                            tooltip: mobileStrings(context).messageWorker,
                            onPressed: () => ProfileCommunicationService
                                .openDirectProfileChat(
                              context: context,
                              targetUserId: userId,
                              targetRole: "worker",
                            ),
                          )
                        : null,
                    headerControls: canShowActions
                        ? buildLiveApplicationHeaderControls(
                            context: context,
                            applicationId: applicationId,
                            employerId: employerId!,
                            jobId: jobId!,
                          )
                        : isAdminViewer
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  ElevatedButton.icon(
                                    onPressed: profileHeld
                                        ? () => restoreProfile(context)
                                        : () => holdProfile(context),
                                    icon: Icon(profileHeld
                                        ? Icons.restore_outlined
                                        : Icons.pause_circle_outline),
                                    label: Text(profileHeld
                                        ? mobileStrings(context).restoreProfile
                                        : mobileStrings(context).holdProfile),
                                  ),
                                ],
                              )
                            : isMyProfile
                                ? Align(
                                    alignment: Alignment.centerRight,
                                    child: IconButton(
                                      tooltip: mobileStrings(context)
                                          .editAvailability,
                                      onPressed: profileHeld
                                          ? null
                                          : () async {
                                              final selection =
                                                  await showWorkerAvailabilityEditor(
                                                context,
                                                profile: data,
                                              );
                                              if (selection == null) return;
                                              try {
                                                await WorkerAvailabilityService()
                                                    .updateOwnAvailability(
                                                  userId,
                                                  selection,
                                                );
                                              } catch (_) {
                                                if (!context.mounted) return;
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(SnackBar(
                                                  content: Text(mobileStrings(
                                                          context)
                                                      .couldNotUpdateAvailability),
                                                ));
                                              }
                                            },
                                      icon: ProfileCircleIcon(
                                        Icons.edit_outlined,
                                        enabled: !profileHeld,
                                      ),
                                    ),
                                  )
                                : null,
                  ),
                  StroykaTabBar(
                    labels: [
                      mobileStrings(context).info,
                      mobileStrings(context).contacts,
                      mobileStrings(context).photos,
                      if (isMyProfile) mobileStrings(context).calendar,
                      mobileStrings(context).teams,
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: TabBarView(
                      children: [
                        ListView(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
                          children: [
                            if (isMyProfile) _buildOwnAssignments(context),
                            StroykaSurface(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  buildPhoneSection(phone),
                                  buildInfoSection("Location", location),
                                  if (isMyProfile)
                                    buildInfoSection(
                                      "Vacancy invitations",
                                      WorkerAvailabilityService.allowsInvites(
                                              data)
                                          ? 'On'
                                          : 'Off',
                                    ),
                                  buildInfoSection(
                                    "Trades",
                                    JobTaxonomyService.workerTradeLabels(data)
                                        .join(' · '),
                                  ),
                                  buildInfoSection("About", bio),
                                  buildInfoSection(
                                      "Work experience", experienceDuration),
                                  buildInfoSection(
                                      "Experience details", experience),
                                  buildInfoSection(
                                      "Permits / licences", permits),
                                  buildInfoSection(
                                      "Qualifications", qualifications),
                                  buildInfoSection(
                                      "Certifications", certifications),
                                  buildInfoSection(
                                      "Education (optional)", education),
                                  buildInfoSection(
                                      "Previous work", previousWork),
                                  buildReferencesSection(references),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            StroykaSurface(
                              padding: const EdgeInsets.all(18),
                              child: buildReviewsSection(isMyProfile),
                            ),
                          ],
                        ),
                        ListView(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
                          children: [
                            StroykaSurface(
                              padding: const EdgeInsets.all(18),
                              child: buildWorkerContactsSection(data),
                            ),
                          ],
                        ),
                        ListView(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
                          children: [
                            StroykaSurface(
                              padding: const EdgeInsets.all(18),
                              child: buildPortfolioGallery(),
                            ),
                          ],
                        ),
                        if (isMyProfile)
                          WorkerCalendarScreen(
                            workerId: userId,
                            embedded: true,
                          ),
                        ListView(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
                          children: [
                            StroykaSurface(
                              padding: const EdgeInsets.all(18),
                              child:
                                  buildWorkerTeamsSection(context, isMyProfile),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
          return frame(
            tabs,
            services: isMyProfile && !profileHeld
                ? ServiceDirectoryEntry(
                    key: ValueKey('services:$userId'),
                    uid: userId,
                    iconOnly: true,
                    mobileCatalogue: true,
                    initialLocality:
                        (data['postcode'] ?? data['townCity'] ?? location)
                            .toString(),
                  )
                : null,
          );
        },
    );
  }
}

/// 🔥 CREATE TEAM DIALOG
Future<void> showCreateTeamDialog(
  BuildContext context,
  String userId,
) async {
  await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _CreateTeamDialog(userId: userId),
  );
}

class _CreateTeamDialog extends StatefulWidget {
  final String userId;

  const _CreateTeamDialog({required this.userId});

  @override
  State<_CreateTeamDialog> createState() => _CreateTeamDialogState();
}

class _CreateTeamDialogState extends State<_CreateTeamDialog> {
  final controller = TextEditingController();
  final descriptionController = TextEditingController();
  final picker = ImagePicker();
  XFile? pickedAvatar;
  XFile? pickedBackground;
  String? previewPath;
  String? backgroundPreviewPath;
  bool isSaving = false;
  bool createRequestInProgress = false;
  String? validationError;

  @override
  void dispose() {
    controller.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<bool> teamAlreadyExists(String name) async {
    final normalizedName = name.trim().toLowerCase();

    final snap = await FirebaseFirestore.instance
        .collection("teams")
        .where("ownerId", isEqualTo: widget.userId)
        .get();

    return snap.docs.any((doc) {
      final data = doc.data();
      final existingName =
          (data["nameLower"] ?? data["name"] ?? "").toString().toLowerCase();

      return existingName == normalizedName;
    });
  }

  Future<void> pickAvatar() async {
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (!mounted || picked == null) return;

    final cropped = await showDialog<File>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TeamAvatarCropDialog(imageFile: File(picked.path)),
    );
    if (!mounted || cropped == null) return;

    setState(() {
      pickedAvatar = XFile(cropped.path, name: cropped.uri.pathSegments.last);
      previewPath = cropped.path;
    });
  }

  Future<void> pickBackground() async {
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (!mounted || picked == null) return;

    setState(() {
      pickedBackground = picked;
      backgroundPreviewPath = picked.path;
    });
  }

  Future<void> createTeam() async {
    if (isSaving || createRequestInProgress) return;

    if (!await ModerationHoldService().ensureCurrentUserNotHeld(context)) {
      return;
    }

    final name = controller.text.trim();
    if (name.isEmpty) {
      setState(() => validationError = "Enter team name");
      return;
    }

    createRequestInProgress = true;
    setState(() {
      isSaving = true;
      validationError = null;
    });

    try {
      final duplicate = await teamAlreadyExists(name);
      if (!mounted) return;
      if (duplicate) {
        createRequestInProgress = false;
        setState(() {
          isSaving = false;
          validationError = "Team already exists";
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).teamAlreadyExists)),
        );
        return;
      }

      String? avatarUrl;
      final avatar = pickedAvatar;
      if (avatar != null) {
        final ref = FirebaseStorage.instance.ref().child(
              "team_avatars/${widget.userId}_${DateTime.now().millisecondsSinceEpoch}.png",
            );

        await ref.putFile(
          File(avatar.path),
          SettableMetadata(contentType: "image/png"),
        );
        avatarUrl = await ref.getDownloadURL();
        if (!mounted) return;
      }

      String? headerImageUrl;
      final background = pickedBackground;
      if (background != null) {
        final ref = FirebaseStorage.instance.ref().child(
              "team_avatars/${widget.userId}_header_${DateTime.now().millisecondsSinceEpoch}.png",
            );

        await ref.putFile(
          File(background.path),
          SettableMetadata(contentType: background.mimeType ?? "image/png"),
        );
        headerImageUrl = await ref.getDownloadURL();
        if (!mounted) return;
      }

      await FirebaseFirestore.instance.collection("teams").add({
        "name": name,
        "nameLower": name.toLowerCase(),
        "description": descriptionController.text.trim(),
        "ownerId": widget.userId,
        "createdBy": widget.userId,
        "members": [widget.userId],
        "memberKey": widget.userId,
        "memberStatuses": {widget.userId: "active"},
        if (avatarUrl != null) "avatarUrl": avatarUrl,
        if (avatarUrl != null) "photo": avatarUrl,
        if (headerImageUrl != null) "headerImageUrl": headerImageUrl,
        if (headerImageUrl != null) "profileHeaderImage": headerImageUrl,
        if (headerImageUrl != null) "headerImage": headerImageUrl,
        if (headerImageUrl != null) "backgroundUrl": headerImageUrl,
        if (headerImageUrl != null) "backgroundImage": headerImageUrl,
        "createdAt": FieldValue.serverTimestamp(),
        "updatedAt": FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      StroykaActionFeedback.showSuccess(
        context,
        semanticLabel: mobileStrings(context).teamCreated,
      );
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint("CREATE TEAM ERROR: $e");
      createRequestInProgress = false;
      if (!mounted) return;
      setState(() => isSaving = false);
      StroykaActionFeedback.showError(
        context,
        message: mobileStrings(context).couldNotCreateTeam,
        semanticLabel: mobileStrings(context).couldNotCreateTeam,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(mobileStrings(context).createTeam),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                GestureDetector(
                  onTap: isSaving ? null : pickBackground,
                  child: Container(
                    width: double.infinity,
                    height: 128,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(14),
                      image: backgroundPreviewPath == null
                          ? null
                          : DecorationImage(
                              image: FileImage(File(backgroundPreviewPath!)),
                              fit: BoxFit.cover,
                            ),
                      border: Border.all(
                        color: AppColors.blueprintLine.withValues(alpha: 0.35),
                      ),
                    ),
                    child: backgroundPreviewPath == null
                        ? const Center(
                            child: Icon(Icons.image_outlined, size: 30),
                          )
                        : null,
                  ),
                ),
                GestureDetector(
                  onTap: isSaving ? null : pickAvatar,
                  child: CircleAvatar(
                    radius: 42,
                    backgroundColor: Colors.grey.shade300,
                    backgroundImage: previewPath != null
                        ? FileImage(File(previewPath!))
                        : null,
                    child: previewPath == null
                        ? const Icon(Icons.add_a_photo, size: 28)
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isSaving ? null : pickBackground,
                    icon: const Icon(Icons.image_outlined),
                    label: Text(mobileStrings(context).chooseBackgroundVariant),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isSaving ? null : pickAvatar,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(mobileStrings(context).chooseAvatarVariant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              enabled: !isSaving,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: mobileStrings(context).teamName,
                errorText: validationError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descriptionController,
              enabled: !isSaving,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: mobileStrings(context).teamDescription,
                hintText: mobileStrings(context).skillsHint,
              ),
            ),
            if (isSaving) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: isSaving ? null : () => Navigator.pop(context, false),
          child: Text(mobileStrings(context).cancel),
        ),
        ElevatedButton(
          onPressed: isSaving ? null : createTeam,
          child: isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(mobileStrings(context).create),
        ),
      ],
    );
  }
}
