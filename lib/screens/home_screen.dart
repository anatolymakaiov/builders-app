import '../l10n/mobile_strings.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/service_provider.dart';
import 'worker_profile_screen.dart';
import 'job_list_screen.dart';
import 'map_screen.dart';
import 'employer_dashboard_screen.dart';
import 'my_applications_screen.dart';
import 'my_chats_screen.dart';
import 'notifications_screen.dart';
import 'worker_opportunities_screen.dart';
import 'employer_applications_screen.dart';
import 'post_job_screen.dart';
import 'employer_profile_screen.dart';
import 'admin_dashboard_screen.dart';
import '../services/app_navigation.dart';
import '../services/application_activity_service.dart';
import '../services/chat_access_query.dart';
import '../services/notification_service.dart';
import '../services/web_chat_data_service.dart';
import '../services/web_home_badge_service.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';
import '../widgets/legal_documents.dart';
import '../widgets/profile_hamburger_menu.dart';
import '../widgets/service_provider_unavailable.dart';
import '../widgets/worker_availability_editor.dart';

class HomeScreen extends StatefulWidget {
  final int initialIndex;
  final int employerProfileInitialTab;

  const HomeScreen({
    super.key,
    this.initialIndex = 0,
    this.employerProfileInitialTab = 0,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class SingleFlightNavigationGate {
  bool _active = false;

  bool get active => _active;

  Future<void> run(Future<void> Function() navigate) async {
    if (_active) return;
    _active = true;
    try {
      await navigate();
    } finally {
      _active = false;
    }
  }
}

class _HomeScreenState extends State<HomeScreen> {
  late int currentIndex;

  String role = "worker";
  String? userId;
  bool loading = true;
  bool legalPromptShown = false;
  bool _showOnboardingTour = false;
  bool _savingTourCompletion = false;
  Map<String, dynamic>? _workerAvailabilityProfile;
  bool _requiresLegalAcceptance = false;
  int _tourStepIndex = 0;
  int _lastNotificationCount = 0;
  int _lastChatCount = 0;
  int _lastApplicationCount = 0;
  int employerJobsRefreshTick = 0;
  final _postJobNavigation = SingleFlightNavigationGate();
  late int employerProfileInitialTab;
  Stream<int>? _unreadNotificationsStream;
  Stream<int>? _unreadChatsStream;
  Stream<int>? _unreadApplicationsStream;
  Stream<int>? _unreadProfileNoticesStream;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
    employerProfileInitialTab = widget.employerProfileInitialTab;
    shellNavigationCommand.addListener(handleShellNavigationCommand);
    initUser();
  }

  @override
  void dispose() {
    shellNavigationCommand.removeListener(handleShellNavigationCommand);
    super.dispose();
  }

  void selectBottomTab(int index) {
    if (index == currentIndex) return;
    setState(() {
      if (role == "employer" && index == 4 && currentIndex != 4) {
        employerProfileInitialTab = 0;
      }
      currentIndex = index;
    });
  }

  void handleBodySwipe(DragEndDetails details, int itemCount) {
    if (_showOnboardingTour) return;
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 700) return;

    final nextIndex = velocity < 0 ? currentIndex + 1 : currentIndex - 1;
    if (nextIndex < 0 || nextIndex >= itemCount) return;
    selectBottomTab(nextIndex);
  }

  void handleShellNavigationCommand() {
    final command = shellNavigationCommand.value;
    if (command == null || !mounted) return;
    if (command.role != null && command.role != role) {
      return;
    }

    setState(() {
      currentIndex = command.tabIndex;
      if (command.employerProfileInitialTab != null) {
        employerProfileInitialTab = command.employerProfileInitialTab!;
      }
    });
    shellNavigationCommand.value = null;
  }

  Future<void> initUser() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() => loading = false);
      return;
    }

    userId = user.uid;

    try {
      final doc = await FirebaseFirestore.instance
          .collection("users")
          .doc(userId)
          .get();

      if (!doc.exists) {
        await FirebaseFirestore.instance.collection("users").doc(userId).set({
          "role": "worker",
          "createdAt": FieldValue.serverTimestamp(),
        });

        role = "worker";
      } else {
        final data = doc.data();
        final rawRole = data?["role"]?.toString();
        if (rawRole == serviceProviderRole) {
          if (mounted) {
            setState(() {
              role = serviceProviderRole;
              loading = false;
            });
          }
          return;
        }
        role =
            rawRole == "admin" || rawRole == "employer" ? rawRole! : "worker";
        _showOnboardingTour = role != "admin" &&
            data?["onboardingTourPending"] == true &&
            data?["onboardingTourCompleted"] != true;
        final hasProfile = data?["profileComplete"] == true ||
            data?["onboardingComplete"] == true ||
            data?["profileCreated"] == true ||
            (role == "worker" &&
                (data?["name"]?.toString().trim() ?? "").isNotEmpty) ||
            (role == "employer" &&
                (data?["companyName"]?.toString().trim() ?? "").isNotEmpty);

        if (role == 'worker' && hasProfile && data != null) {
          _workerAvailabilityProfile = data;
        }

        if (hasProfile &&
            role != "admin" &&
            !LegalDocuments.hasAcceptedCurrentVersion(data, role)) {
          _requiresLegalAcceptance = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            promptForUpdatedLegalDocuments();
          });
        }
      }
    } catch (e) {
      debugPrint("INIT USER ERROR: $e");
      if (mounted) {
        setState(() {
          role = '';
          loading = false;
        });
      }
      return;
    }

    if (!mounted) return;
    unawaited(NotificationService().saveToken(user.uid));

    handleShellNavigationCommand();
    if (_showOnboardingTour) {
      final steps = _tourSteps();
      final firstTourStep = steps.isEmpty ? null : steps.first;
      if (firstTourStep != null &&
          firstTourStep.tabIndex < getScreens().length) {
        currentIndex = firstTourStep.tabIndex;
      }
    }

    _unreadNotificationsStream = getUnreadNotifications();
    _unreadChatsStream = getUnreadChats();
    _unreadApplicationsStream = getUnreadApplications();
    _unreadProfileNoticesStream = getUnreadProfileNotices();

    setState(() {
      loading = false;
    });
    _scheduleAvailabilityCheckIn();
  }

  void _scheduleAvailabilityCheckIn() {
    final uid = userId;
    final profile = _workerAvailabilityProfile;
    if (role != 'worker' ||
        uid == null ||
        profile == null ||
        _showOnboardingTour ||
        _requiresLegalAcceptance) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 600), () {
        if (mounted && FirebaseAuth.instance.currentUser?.uid == uid) {
          WorkerAvailabilityCheckIn.maybePrompt(
            context,
            workerId: uid,
            profile: profile,
          );
        }
      });
    });
  }

  Future<void> promptForUpdatedLegalDocuments() async {
    if (!mounted || legalPromptShown || userId == null || role == "admin") {
      return;
    }
    legalPromptShown = true;

    final result = await Navigator.push<LegalAcceptanceResult>(
      context,
      MaterialPageRoute(
        builder: (_) => LegalAcceptanceScreen(role: role),
      ),
    );

    if (result == null) {
      legalPromptShown = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mobileStrings(context).acceptLegalContinue),
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        promptForUpdatedLegalDocuments();
      });
      return;
    }

    try {
      await LegalDocuments.saveAcceptances(
        userId: userId!,
        role: role,
        language: result.language,
      );
      _requiresLegalAcceptance = false;
      _scheduleAvailabilityCheckIn();
    } catch (e) {
      debugPrint("LEGAL PROMPT SAVE ERROR: $e");
      legalPromptShown = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mobileStrings(context).couldNotSaveConsent),
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        promptForUpdatedLegalDocuments();
      });
    }
  }

  /// 🔔 NOTIFICATIONS
  Stream<int> getUnreadNotifications() {
    if (userId == null) return const Stream.empty();

    return FirebaseFirestore.instance
        .collection("users")
        .doc(userId!)
        .collection("notifications")
        .where("read", isEqualTo: false)
        .snapshots()
        .map((snap) {
      unawaited(NotificationService().syncUnreadBadgeCount(userId!));
      return snap.docs.length;
    });
  }

  /// 💬 REAL UNREAD MESSAGES
  Stream<int> getUnreadChats() {
    if (userId == null) return const Stream.empty();

    if (kIsWeb) {
      return WebChatDataService().unreadChats(userId!);
    }

    final uid = userId!;
    final db = FirebaseFirestore.instance;
    int employment = 0, services = 0;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? jobs, clients;
    late final StreamController<int> combined;
    void emit() {
      if (!combined.isClosed) combined.add(employment + services);
      if (FirebaseAuth.instance.currentUser?.uid == uid) {
        unawaited(NotificationService().syncUnreadBadgeCount(uid).onError((_, __) => 0));
      }
    }
    combined = StreamController<int>.broadcast(onListen: () {
      jobs = chatsForParticipant(db, uid).snapshots().listen((snapshot) {
        employment = snapshot.docs.where((doc) => chatIsUnread(doc.data(), uid)).length;
        emit();
      }, onError: combined.addError);
      clients = db.collection('service_conversation_inbox').doc(uid).collection('threads')
          .where('unread', isGreaterThan: 0).snapshots(includeMetadataChanges: true).listen((snapshot) {
        services = snapshot.metadata.isFromCache ? 0 : snapshot.size;
        emit();
      }, onError: (Object _) { services = 0; emit(); });
    }, onCancel: () {
      unawaited(jobs?.cancel());
      unawaited(clients?.cancel());
    });
    return combined.stream;
  }

  Stream<int> getUnreadApplications() {
    if (userId == null) return const Stream.empty();

    if (role == "employer") {
      return getUnviewedEmployerApplications(userId!);
    }

    return getUnreadWorkerApplications(userId!);
  }

  Stream<int> getUnreadWorkerApplications(String workerId) {
    if (kIsWeb) {
      return WebHomeBadgeService().unreadWorkerApplications(workerId);
    }

    final controller = StreamController<int>();
    final applicationsRef =
        FirebaseFirestore.instance.collection("applications");

    List<QueryDocumentSnapshot<Map<String, dynamic>>>? workerDocs;
    final teamDocsByTeam =
        <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
    late final StreamSubscription workerSub;
    late final StreamSubscription teamsSub;
    final teamApplicationSubs =
        <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    var hasTeamSnapshot = false;

    List<String> idsFromList(dynamic value) {
      if (value is! List) return [];
      return value
          .map((item) {
            if (item is String) return item;
            if (item is Map) {
              return (item["userId"] ?? item["uid"] ?? item["id"])?.toString();
            }
            return null;
          })
          .whereType<String>()
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
    }

    bool activeStatus(dynamic value) {
      final status = value?.toString().trim().toLowerCase() ?? "";
      return ![
        "removed",
        "deleted",
        "inactive",
        "left",
        "rejected",
      ].contains(status);
    }

    bool mapHasActiveMember(dynamic value) {
      if (value is! Map || !value.containsKey(workerId)) return false;
      return activeStatus(value[workerId]);
    }

    bool isWorkerTeam(Map<String, dynamic> data) {
      return data["ownerId"] == workerId ||
          data["createdBy"] == workerId ||
          data["leaderId"] == workerId ||
          idsFromList(data["memberIds"]).contains(workerId) ||
          idsFromList(data["members"]).contains(workerId) ||
          mapHasActiveMember(data["memberStatuses"]) ||
          mapHasActiveMember(data["membersStatus"]);
    }

    bool isRelevantTeamApplication(
      Map<String, dynamic> data,
      String teamId,
    ) {
      final type = data["type"]?.toString().trim().toLowerCase();
      final applicationType =
          data["applicationType"]?.toString().trim().toLowerCase();
      final status = data["status"]?.toString().toLowerCase().trim();
      return data["teamId"]?.toString() == teamId &&
          (type == "team" || applicationType == "team") &&
          status != "withdrawn" &&
          status != "cancelled" &&
          status != "deleted";
    }

    var cancelled = false;
    var teamGeneration = 0;

    Future<void> clearTeamApplicationSubscriptions() async {
      final subscriptions =
          List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>.from(
              teamApplicationSubs);
      teamApplicationSubs.clear();
      teamDocsByTeam.clear();
      await Future.wait(subscriptions.map((sub) => sub.cancel()));
    }

    void emit() {
      final byWorker = workerDocs;
      if (byWorker == null || !hasTeamSnapshot || controller.isClosed) return;

      final seen = <String>{};
      var count = 0;
      final teamDocs = teamDocsByTeam.values.expand((docs) => docs);
      for (final doc in [...byWorker, ...teamDocs]) {
        if (!seen.add(doc.id)) continue;
        if (ApplicationActivityService.isUnreadFor(doc.data(), workerId)) {
          count++;
        }
      }

      controller.add(count);
    }

    workerSub = applicationsRef
        .where("workerId", isEqualTo: workerId)
        .snapshots()
        .listen((snapshot) {
      workerDocs = snapshot.docs;
      emit();
    }, onError: controller.addError);

    teamsSub = FirebaseFirestore.instance
        .collection("teams")
        .snapshots()
        .listen((snapshot) async {
      final generation = ++teamGeneration;
      final teamIds = snapshot.docs
          .where((doc) => isWorkerTeam(doc.data()))
          .map((doc) => doc.id)
          .toSet()
          .toList();

      await clearTeamApplicationSubscriptions();
      if (cancelled || controller.isClosed || generation != teamGeneration) {
        return;
      }

      if (teamIds.isEmpty) {
        hasTeamSnapshot = true;
        emit();
        return;
      }

      hasTeamSnapshot = false;
      var received = 0;

      for (final teamId in teamIds) {
        final sub = applicationsRef
            .where("teamId", isEqualTo: teamId)
            .snapshots()
            .listen((snapshot) {
          if (cancelled || generation != teamGeneration) return;
          received++;
          teamDocsByTeam[teamId] = snapshot.docs
              .where((doc) => isRelevantTeamApplication(doc.data(), teamId))
              .toList();
          hasTeamSnapshot = received >= teamIds.length;
          emit();
        }, onError: controller.addError);
        teamApplicationSubs.add(sub);
      }
    }, onError: controller.addError);

    controller.onCancel = () async {
      cancelled = true;
      teamGeneration++;
      await workerSub.cancel();
      await teamsSub.cancel();
      await clearTeamApplicationSubscriptions();
    };

    return controller.stream;
  }

  Stream<int> getUnreadProfileNotices() {
    if (userId == null || role == "admin") return const Stream.empty();
    if (kIsWeb) {
      return WebHomeBadgeService().unreadProfileNotices(
        userId: userId!,
        role: role,
      );
    }

    final controller = StreamController<int>();
    var adminInboxCount = 0;
    var policyNoticeCount = 0;

    void emit() {
      if (!controller.isClosed) {
        controller.add(adminInboxCount + policyNoticeCount);
      }
    }

    final adminSub =
        ProfileHamburgerMenu.unreadAdminInboxCountStream(userId!).listen(
      (unreadCount) {
        adminInboxCount = unreadCount;
        emit();
      },
      onError: (_) {
        adminInboxCount = 0;
        emit();
      },
    );

    final policySub = FirebaseFirestore.instance
        .collection("users")
        .doc(userId!)
        .collection("notifications")
        .where("read", isEqualTo: false)
        .where("category", isEqualTo: "policy")
        .snapshots()
        .listen(
      (snapshot) {
        policyNoticeCount = snapshot.docs.length;
        emit();
      },
      onError: (_) {
        policyNoticeCount = 0;
        emit();
      },
    );

    controller.onCancel = () async {
      await adminSub.cancel();
      await policySub.cancel();
    };

    return controller.stream;
  }

  Future<void> openPostJobOrBilling() async {
    if (userId == null || !mounted) return;
    await _postJobNavigation.run(() async {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PostJobScreen(
            onJobCreated: (_) {
              if (!mounted) return;
              setState(() {
                currentIndex = 0;
                employerJobsRefreshTick++;
              });
            },
          ),
        ),
      );
    });
  }

  Stream<int> getUnviewedEmployerApplications(String employerId) {
    final controller = StreamController<int>();
    final applicationsRef =
        FirebaseFirestore.instance.collection("applications");

    List<QueryDocumentSnapshot<Map<String, dynamic>>>? employerDocs;
    List<QueryDocumentSnapshot<Map<String, dynamic>>>? ownerDocs;
    late final StreamSubscription employerSub;
    late final StreamSubscription ownerSub;

    void emit() {
      final byEmployer = employerDocs;
      final byOwner = ownerDocs;
      if (byEmployer == null || byOwner == null || controller.isClosed) return;

      final seen = <String>{};
      var count = 0;
      for (final doc in [...byEmployer, ...byOwner]) {
        if (!seen.add(doc.id)) continue;
        final data = doc.data();
        if (data["viewedByEmployer"] != true) count++;
      }

      controller.add(count);
    }

    employerSub = applicationsRef
        .where("employerId", isEqualTo: employerId)
        .snapshots()
        .listen((snapshot) {
      employerDocs = snapshot.docs;
      emit();
    }, onError: controller.addError);

    ownerSub = applicationsRef
        .where("ownerId", isEqualTo: employerId)
        .snapshots()
        .listen((snapshot) {
      ownerDocs = snapshot.docs;
      emit();
    }, onError: (error) {
      debugPrint("OWNER APPLICATION BADGE STREAM SKIPPED: $error");
      ownerDocs = const [];
      emit();
    });

    controller.onCancel = () async {
      await employerSub.cancel();
      await ownerSub.cancel();
    };

    return controller.stream;
  }

  /// 📱 SCREENS
  List<Widget> getScreens() {
    if (role == "admin") {
      return const [
        AdminDashboardScreen(),
      ];
    }

    if (role == "employer") {
      return [
        EmployerDashboardScreen(
          key: ValueKey("employer-jobs-$employerJobsRefreshTick"),
        ),
        const MapScreen(),
        const EmployerApplicationsScreen(),
        const MyChatsScreen(),
        EmployerProfileScreen(
          key: ValueKey("employer-profile-$employerProfileInitialTab"),
          userId: userId!,
          initialTab: employerProfileInitialTab,
        ),
      ];
    }

    return [
      JobListScreen(
        onOpenOpportunities: openOpportunities,
        notificationAction: workerNotificationAction(),
      ),
      MapScreen(
        onOpenOpportunities: openOpportunities,
        notificationAction: workerNotificationAction(),
      ),
      MyApplicationsScreen(
        onOpenOpportunities: openOpportunities,
        notificationAction: workerNotificationAction(),
      ),
      MyChatsScreen(
        onOpenOpportunities: openOpportunities,
        notificationAction: workerNotificationAction(),
      ),
      WorkerProfileScreen(
        userId: userId!,
      ),
    ];
  }

  List<_GuidedTourStep> _tourSteps() {
    final s = mobileStrings(context);
    if (role == "employer") {
      return [
        _GuidedTourStep(
          tabIndex: 0,
          title: s.jobs,
          description: s.tourEmployerJobs,
        ),
        _GuidedTourStep(
          tabIndex: 1,
          title: s.map,
          description: s.tourMap,
        ),
        _GuidedTourStep(
          tabIndex: 2,
          title: s.applications,
          description: s.tourEmployerApplications,
        ),
        _GuidedTourStep(
          tabIndex: 3,
          title: s.chat,
          description: s.tourEmployerChat,
        ),
        _GuidedTourStep(
          tabIndex: 4,
          title: s.profileMyAccount,
          description: s.tourEmployerProfile,
        ),
      ];
    }

    return [
      _GuidedTourStep(
        tabIndex: 0,
        title: s.jobs,
        description: s.tourWorkerJobs,
      ),
      _GuidedTourStep(
        tabIndex: 1,
        title: s.map,
        description: s.tourMap,
      ),
      _GuidedTourStep(
        tabIndex: 2,
        title: s.applications,
        description: s.tourWorkerApplications,
      ),
      _GuidedTourStep(
        tabIndex: 3,
        title: s.chat,
        description: s.tourWorkerChat,
      ),
      _GuidedTourStep(
        tabIndex: 4,
        title: s.profileMyAccount,
        description: s.tourWorkerProfile,
      ),
    ];
  }

  Future<void> _completeOnboardingTour() async {
    final uid = userId;
    if (uid == null || _savingTourCompletion) return;

    setState(() => _savingTourCompletion = true);

    try {
      await FirebaseFirestore.instance.collection("users").doc(uid).set({
        "onboardingTourCompleted": true,
        "onboardingTourCompletedAt": FieldValue.serverTimestamp(),
        "onboardingTourPending": false,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint("ONBOARDING TOUR SAVE ERROR: $e");
    }

    if (!mounted) return;
    setState(() {
      _savingTourCompletion = false;
      _showOnboardingTour = false;
    });
    _scheduleAvailabilityCheckIn();
  }

  void _goToNextTourStep() {
    final steps = _tourSteps();
    if (_tourStepIndex >= steps.length - 1) {
      unawaited(_completeOnboardingTour());
      return;
    }

    final nextIndex = _tourStepIndex + 1;
    setState(() {
      _tourStepIndex = nextIndex;
      currentIndex = steps[nextIndex].tabIndex;
      if (role == "employer" && currentIndex == 4) {
        employerProfileInitialTab = 0;
      }
    });
  }

  Widget _buildTourOverlay(int navItemCount) {
    final steps = _tourSteps();
    if (steps.isEmpty) return const SizedBox.shrink();

    final step = steps[_tourStepIndex.clamp(0, steps.length - 1)];
    final media = MediaQuery.of(context);
    final width = media.size.width;
    const navHorizontalPadding = 12.0;
    const navHeight = 58.0;
    final navBottom = media.padding.bottom + 6.0;
    final itemWidth = (width - navHorizontalPadding * 2) / navItemCount;
    final highlightWidth = math.min(92.0, itemWidth - 4.0);
    final highlightLeft = navHorizontalPadding +
        itemWidth * step.tabIndex +
        (itemWidth - highlightWidth) / 2;
    final isLast = _tourStepIndex >= steps.length - 1;

    return Positioned.fill(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            Container(color: Colors.black.withValues(alpha: 0.58)),
            Positioned(
              left: highlightLeft,
              bottom: navBottom + 9,
              width: highlightWidth,
              height: navHeight,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.blueprintLine,
                      width: 2,
                    ),
                    color: AppColors.blueprintLine.withValues(alpha: 0.10),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.blueprintLine.withValues(alpha: 0.35),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: navBottom + navHeight + 18,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.98),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.blueprintLine.withValues(alpha: 0.55),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.26),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.title,
                      style: const TextStyle(
                        color: AppColors.deep,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      step.description,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text(
                          "${_tourStepIndex + 1}/${steps.length}",
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: _savingTourCompletion
                              ? null
                              : () => unawaited(_completeOnboardingTour()),
                          child: Text(mobileStrings(context).skip),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed:
                              _savingTourCompletion ? null : _goToNextTourStep,
                          child: Text(isLast
                              ? mobileStrings(context).finish
                              : mobileStrings(context).next),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 🔴 BADGE UI
  Widget buildBadgeIcon(IconData icon, int count) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon),
        if (count > 0)
          Positioned(
            right: -6,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: const BoxDecoration(
                color: AppColors.danger,
                borderRadius: BorderRadius.all(Radius.circular(999)),
              ),
              constraints: const BoxConstraints(
                minWidth: 16,
                minHeight: 16,
              ),
              child: Text(
                count > 9 ? '9+' : count.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> openNotifications() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
  }

  Widget buildTopNotificationBell(int notifCount) {
    return Positioned(
      left: role == 'worker' && currentIndex == 0 ? null : 8,
      right: role == 'worker' && currentIndex == 0 ? 8 : null,
      top: 0,
      child: SafeArea(
        child: SizedBox(
          width: kToolbarHeight,
          height: kToolbarHeight,
          child: Center(
            child: IconButton(
              tooltip: mobileStrings(context).notifications,
              iconSize: 24,
              onPressed: openNotifications,
              icon: IconTheme(
                data: const IconThemeData(
                  color: Colors.white,
                  size: 24,
                ),
                child: buildBadgeIcon(Icons.notifications_outlined, notifCount),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void openOpportunities() {
    final uid = userId;
    if (uid == null) return;
    Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WorkerOpportunitiesScreen(workerId: uid),
        ));
  }

  Widget workerNotificationAction() => IconButton(
        tooltip: mobileStrings(context).notifications,
        onPressed: openNotifications,
        icon: buildBadgeIcon(
            Icons.notifications_outlined, _lastNotificationCount),
      );

  /// 📌 MENU
  List<BottomNavigationBarItem> getMenuItems(
    int chatCount,
    int applicationCount,
    int profileCount,
  ) {
    if (role == "admin") {
      return [
        BottomNavigationBarItem(
          icon: const Icon(Icons.admin_panel_settings),
          label: mobileStrings(context).admin,
        ),
      ];
    }

    if (role == "employer") {
      return [
        BottomNavigationBarItem(
          icon: const Icon(Icons.work),
          label: mobileStrings(context).jobs,
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.map),
          label: mobileStrings(context).map,
        ),
        BottomNavigationBarItem(
          icon: buildBadgeIcon(Icons.assignment, applicationCount),
          label: mobileStrings(context).applications,
        ),
        BottomNavigationBarItem(
          icon: buildBadgeIcon(Icons.chat, chatCount),
          label: mobileStrings(context).chat,
        ),
        BottomNavigationBarItem(
          icon: buildBadgeIcon(Icons.person, profileCount),
          label: mobileStrings(context).profile,
        ),
      ];
    }

    return [
      BottomNavigationBarItem(
        icon: const Icon(Icons.work),
        label: mobileStrings(context).jobs,
      ),
      BottomNavigationBarItem(
        icon: const Icon(Icons.map),
        label: mobileStrings(context).map,
      ),
      BottomNavigationBarItem(
        icon: buildBadgeIcon(Icons.assignment, applicationCount),
        label: mobileStrings(context).applications,
      ),
      BottomNavigationBarItem(
        icon: buildBadgeIcon(Icons.chat, chatCount),
        label: mobileStrings(context).chat,
      ),
      BottomNavigationBarItem(
        icon: buildBadgeIcon(Icons.person, profileCount),
        label: mobileStrings(context).profile,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (role == serviceProviderRole) {
      return ServiceProviderUnavailable(
          onSignOut: FirebaseAuth.instance.signOut);
    }
    if (role == '') {
      return Scaffold(
          body: Center(
              child: TextButton.icon(
        onPressed: () {
          setState(() => loading = true);
          initUser();
        },
        icon: const Icon(Icons.refresh),
        label: Text(mobileStrings(context).accountLoadError),
      )));
    }
    if (role == "admin") {
      return Scaffold(
        body: StroykaBackground(
          asset: AppAssets.darkBackgrounds.first,
          child: const AdminDashboardScreen(),
        ),
      );
    }

    return StreamBuilder<int>(
      stream: _unreadNotificationsStream,
      builder: (context, notifSnap) {
        if (notifSnap.hasData) _lastNotificationCount = notifSnap.data ?? 0;
        final notifCount = _lastNotificationCount;

        return StreamBuilder<int>(
          stream: _unreadChatsStream,
          builder: (context, chatSnap) {
            if (chatSnap.hasData) _lastChatCount = chatSnap.data ?? 0;
            final chatCount = _lastChatCount;

            return StreamBuilder<int>(
              stream: _unreadApplicationsStream,
              builder: (context, appSnap) {
                if (appSnap.hasData) _lastApplicationCount = appSnap.data ?? 0;
                final applicationCount = _lastApplicationCount;

                return StreamBuilder<int>(
                  stream: _unreadProfileNoticesStream,
                  builder: (context, profileSnap) {
                    final profileCount = profileSnap.data ?? 0;

                    final screens = getScreens();
                    final items = getMenuItems(
                      chatCount,
                      applicationCount,
                      profileCount,
                    );

                    if (currentIndex >= screens.length) {
                      currentIndex = 0;
                    }

                    return Stack(
                      children: [
                        Scaffold(
                          body: GestureDetector(
                            behavior: HitTestBehavior.deferToChild,
                            onHorizontalDragEnd: (details) =>
                                handleBodySwipe(details, items.length),
                            child: StroykaBackground(
                              asset: AppAssets.darkBackgrounds[currentIndex %
                                  AppAssets.darkBackgrounds.length],
                              child: IndexedStack(
                                index: currentIndex,
                                children: screens,
                              ),
                            ),
                          ),
                          floatingActionButton:
                              role == "employer" && currentIndex == 0
                                  ? FloatingActionButton(
                                      onPressed: openPostJobOrBilling,
                                      child: const Icon(Icons.add),
                                    )
                                  : null,
                          bottomNavigationBar: SafeArea(
                            top: false,
                            minimum: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppColors.deep.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppColors.blueprintLine
                                      .withValues(alpha: 0.25),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.34),
                                    blurRadius: 24,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: BottomNavigationBar(
                                currentIndex: currentIndex,
                                items: items,
                                type: BottomNavigationBarType.fixed,
                                backgroundColor: Colors.transparent,
                                selectedItemColor: AppColors.blueprintLine,
                                unselectedItemColor:
                                    Colors.white.withValues(alpha: 0.82),
                                showUnselectedLabels: true,
                                onTap: selectBottomTab,
                              ),
                            ),
                          ),
                        ),
                        if (!_showOnboardingTour &&
                            role != 'worker' &&
                            currentIndex != 4)
                          buildTopNotificationBell(notifCount),
                        if (_showOnboardingTour)
                          _buildTourOverlay(items.length),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _GuidedTourStep {
  final int tabIndex;
  final String title;
  final String description;

  const _GuidedTourStep({
    required this.tabIndex,
    required this.title,
    required this.description,
  });
}
