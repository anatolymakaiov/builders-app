import '../../widgets/service_directory_page.dart' show DirectoryWebHost;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../pages/account/web_account_page.dart';
import '../pages/account/web_notifications_page.dart';
import '../pages/account/web_saved_jobs_page.dart';
import '../pages/applications/web_applications_page.dart';
import '../pages/chats/web_chats_page.dart';
import '../pages/jobs/web_jobs_page.dart';
import '../pages/jobs/web_post_job_page.dart';
import '../pages/map/web_map_page.dart';
import '../pages/talent/web_talent_page.dart';
import '../pages/sites/web_sites_page.dart';
import '../pages/workforce/web_workforce_page.dart';
import '../services/workforce_talent_request.dart';
import '../pages/calendar/web_calendar_page.dart';
import '../pages/opportunities/web_opportunities_page.dart';
import '../../services/application_status_utils.dart';
import '../../services/multi_account_service.dart';
import '../../widgets/service_conversation_views.dart';
import '../services/web_account_data_service.dart';
import '../services/web_data_state.dart';
import '../pages/profile/web_profile_page.dart';
import '../pages/profile/web_admin_profile_page.dart';
import '../pages/profile/web_team_page.dart';
import '../theme/web_theme.dart';
import 'web_profile_menu.dart';
import 'web_profile_destination.dart';
import 'web_top_navigation.dart';

class WebShell extends StatefulWidget {
  const WebShell({
    super.key,
    required this.user,
    required this.role,
    required this.profile,
  });

  final User user;
  final String role;
  final Map<String, dynamic> profile;

  @override
  State<WebShell> createState() => _WebShellState();
}

class _WebShellState extends State<WebShell> {
  WebSection selected = WebSection.jobs;
  final visited = <WebSection>{WebSection.jobs};
  _WebProfileRoute? profileRoute;
  final profileHistory = <_WebProfileRoute>[];
  String? initialChatId;
  _ApplicationsRoute? applicationsRoute;
  String? initialJobId;
  bool? initialJobOwnerMode;
  String? initialMapJobId;
  int jobsNavigationRequestId = 0;
  int jobsRefreshRequestId = 0;
  int mapNavigationRequestId = 0;
  int applicationsNavigationRequestId = 0;
  int chatsNavigationRequestId = 0;
  _JobReturnTarget? jobReturnTarget;
  bool profileCoveredByJob = false;
  int mapSavedJobsRefreshToken = 0;
  bool postingJob = false;
  String? postJobSiteId;
  String? calendarSiteId;
  DateTime? calendarTargetDate;
  String? selectedSiteId;
  int siteRequestId = 0;
  int calendarRefresh = 0;
  String? workforceSiteId;
  int workforceRequestId = 0;
  WorkforceTalentRequest? workforceTalentRequest;
  int talentRequestId = 0;
  _SecondaryRoute? secondaryRoute;
  late Stream<WebDataState<WebShellBadges>> badgesStream;
  late Map<String, dynamic> liveProfile;

  @override
  void initState() {
    super.initState();
    liveProfile = Map<String, dynamic>.from(widget.profile);
    badgesStream = WebAccountDataService()
        .badges(uid: widget.user.uid, role: widget.role)
        .asBroadcastStream(
          onCancel: (subscription) {
            subscription.cancel();
          },
        );
  }

  @override
  void didUpdateWidget(covariant WebShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile) {
      liveProfile = Map<String, dynamic>.from(widget.profile);
    }
    if (oldWidget.user.uid != widget.user.uid ||
        oldWidget.role != widget.role) {
      selected = WebSection.jobs;
      visited
        ..clear()
        ..add(WebSection.jobs);
      final wasShowingOwnProfile = profileRoute?.userId == oldWidget.user.uid;
      profileHistory.clear();
      if (wasShowingOwnProfile) {
        profileRoute = _WebProfileRoute(
          userId: rebaseOwnProfileUidAfterAuthChange(
            previousAuthenticatedUid: oldWidget.user.uid,
            authenticatedUid: widget.user.uid,
            viewedProfileUid: profileRoute!.userId,
          ),
          role: widget.role,
        );
      }
      initialChatId = null;
      applicationsRoute = null;
      initialJobId = null;
      initialMapJobId = null;
      secondaryRoute = null;
      calendarSiteId = null;
      calendarTargetDate = null;
      selectedSiteId = null;
      siteRequestId = 0;
      calendarRefresh = 0;
      workforceSiteId = null;
      workforceRequestId = 0;
      workforceTalentRequest = null;
      talentRequestId = 0;
      badgesStream = WebAccountDataService()
          .badges(uid: widget.user.uid, role: widget.role)
          .asBroadcastStream(
            onCancel: (subscription) {
              subscription.cancel();
            },
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    visited.add(selected);
    final workspaces = <Widget>[
      visited.contains(WebSection.jobs)
          ? WebJobsPage(
              key: ValueKey('web-jobs:${widget.user.uid}:${widget.role}'),
              userId: widget.user.uid,
              role: widget.role,
              initialJobId: initialJobId,
              initialOwnerMode: initialJobOwnerMode,
              navigationRequestId: jobsNavigationRequestId,
              refreshRequestId: jobsRefreshRequestId,
              backLabel: jobReturnTarget?.label ?? 'Back',
              onBackToMap: jobReturnTarget == null ? null : _closeTargetedJob,
              onOpenProfile: _openProfile,
              onPostJob: widget.role == 'employer' ? _openPostJob : null,
              onOpenSubscriptions: widget.role == 'worker'
                  ? () => _openAccount(WebAccountDestination.subscriptions)
                  : null,
              onOpenChat: _openChat,
              onShowOnMap: _openJobOnMap,
              onViewApplications: _openApplications,
            )
          : const SizedBox.shrink(),
      visited.contains(WebSection.map)
          ? WebMapPage(
              key: ValueKey('web-map:${widget.user.uid}:${widget.role}'),
              userId: widget.user.uid,
              role: widget.role,
              initialJobId: initialMapJobId,
              navigationRequestId: mapNavigationRequestId,
              onOpenProfile: _openProfile,
              onOpenJob: _openJobFromMap,
              savedJobsRefreshToken: mapSavedJobsRefreshToken,
            )
          : const SizedBox.shrink(),
      visited.contains(WebSection.applications)
          ? WebApplicationsPage(
              key: ValueKey(
                'web-applications:${widget.user.uid}:${widget.role}',
              ),
              userId: widget.user.uid,
              role: widget.role,
              onOpenProfile: _openProfile,
              onOpenChat: _openChat,
              onOpenJob: _openJobFromApplications,
              initialJobId: applicationsRoute?.jobId,
              initialApplicationId: applicationsRoute?.applicationId,
              initialStatusFilter: applicationsRoute?.statusFilter,
              navigationRequestId: applicationsNavigationRequestId,
            )
          : const SizedBox.shrink(),
      visited.contains(WebSection.chats)
          ? WebChatsPage(
              key: ValueKey('web-chats:${widget.user.uid}:${widget.role}'),
              userId: widget.user.uid,
              role: widget.role,
              initialChatId: initialChatId,
              navigationRequestId: chatsNavigationRequestId,
              onOpenProfile: _openProfile,
              onOpenJob: _openJobFromChats,
            )
          : const SizedBox.shrink(),
      widget.role == 'employer' && visited.contains(WebSection.talent)
          ? WebTalentPage(
              key: ValueKey('web-talent:${widget.user.uid}'),
              employerId: widget.user.uid,
              onOpenBilling: () => _openAccount(WebAccountDestination.billing),
              workforceRequest: workforceTalentRequest,
              navigationRequestId: talentRequestId,
            )
          : const SizedBox.shrink(),
      widget.role == 'employer' && visited.contains(WebSection.sites)
          ? WebSitesPage(
              key: ValueKey('web-sites:${widget.user.uid}:$siteRequestId'),
              employerId: widget.user.uid,
              onOpenJob: _openJob,
              onAddVacancy: _openPostJobForSite,
              initialSiteId: selectedSiteId,
              onOpenCalendar: _openSiteCalendar,
              onOpenWorkforce: _openWorkforce,
              onFindWorkers: _openTalentFromWorkforce,
            )
          : const SizedBox.shrink(),
      widget.role == 'employer' && visited.contains(WebSection.workforce)
          ? WebWorkforcePage(
              key: ValueKey('web-workforce:${widget.user.uid}'),
              employerId: widget.user.uid,
              initialSiteId: workforceSiteId,
              navigationRequestId: workforceRequestId,
              onOpenSite: _openSite,
              onOpenCalendar: (id) => _openSiteCalendar(id ?? ''),
              onOpenJob: (id) => _openJob(
                id,
                ownerMode: true,
                returnTarget: _JobReturnTarget.workforce,
              ),
              onFindWorkers: _openTalentFromWorkforce,
            )
          : const SizedBox.shrink(),
      visited.contains(WebSection.calendar)
          ? WebCalendarPage(
              key: ValueKey('web-calendar:${widget.user.uid}:${widget.role}'),
              uid: widget.user.uid,
              employer: widget.role == 'employer',
              initialSiteId: calendarSiteId,
              initialDate: calendarTargetDate,
              refreshToken: calendarRefresh,
              onOpenJob: _openJob,
              onOpenSite: _openSite,
            )
          : const SizedBox.shrink(),
      widget.role == 'worker' && visited.contains(WebSection.opportunities)
          ? WebOpportunitiesPage(
              key: ValueKey('web-opportunities:${widget.user.uid}'),
              workerId: widget.user.uid,
              onOpenJob: _openJob,
            )
          : const SizedBox.shrink(),
    ];
    final profilePage = _profileStack();
    final postJobPage = postingJob
        ? WebPostJobPage(
            userId: widget.user.uid,
            initialSiteId: postJobSiteId,
            onCancel: () => setState(() => postingJob = false),
            onDone: (_) => setState(() {
              postingJob = false;
              selected = WebSection.jobs;
              jobsRefreshRequestId++;
            }),
            onOpenBilling: () => _openAccount(WebAccountDestination.billing),
          )
        : null;
    final secondaryPage = secondaryRoute == null
        ? null
        : _secondaryPage(secondaryRoute!);
    final profileVisible = profilePage != null && !profileCoveredByJob;

    final origin = ModalRoute.of(context);
    Widget navigation(BuildContext page) {
      void closeDirectory() {
        if (!mounted || origin == null || !origin.isActive || origin.isCurrent)
          return;
        Navigator.of(page)
            .popUntil((route) => route == origin || route.isFirst);
      }

      return StreamBuilder<WebDataState<WebShellBadges>>(
        stream: badgesStream,
        builder: (context, snapshot) {
          final badges = snapshot.data?.data ?? const WebShellBadges();
          return WebTopNavigation(
            selected: selected,
            role: widget.role,
            avatar: WebProfileAvatar(profile: liveProfile, role: widget.role),
            notificationCount: badges.notifications,
            chatCount: badges.chats,
            applicationCount: badges.applications,
            adminInboxCount: badges.adminInbox,
            onSelected: (value) {
              closeDirectory();
              _selectSection(value);
            },
            onPostJob: () {
              closeDirectory();
              _openPostJob();
            },
            onNotifications: () {
              closeDirectory();
              _openNotifications();
            },
            onAccountDestination: (value) {
              closeDirectory();
              _openAccountValue(value);
            },
            onProfile: () {
              closeDirectory();
              _openProfile(widget.user.uid, widget.role);
            },
            onSignOut: () {
              closeDirectory();
              FirebaseAuth.instance.signOut();
            },
          );
        },
      );
    }

    return DirectoryWebHost(
      header: navigation,
      child: Scaffold(
        backgroundColor: WebTheme.page,
        body: Column(
          children: [
            navigation(context),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Offstage(
                    offstage:
                        secondaryPage != null ||
                        postJobPage != null ||
                        profileVisible,
                    child: IndexedStack(
                      index: selected.index,
                      sizing: StackFit.expand,
                      children: workspaces,
                    ),
                  ),
                  if (profilePage != null)
                    Offstage(
                      offstage:
                          secondaryPage != null ||
                          postJobPage != null ||
                          !profileVisible,
                      child: profilePage,
                    ),
                  if (postJobPage != null)
                    Offstage(
                      offstage: secondaryPage != null,
                      child: postJobPage,
                    ),
                  if (secondaryPage != null) secondaryPage,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _profileStack() {
    final current = profileRoute;
    if (current == null) return null;
    final routes = [...profileHistory, current];
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final route in routes)
          Offstage(
            key: ObjectKey(route),
            offstage: !identical(route, current),
            child: _profilePage(route),
          ),
      ],
    );
  }

  Widget _profilePage(_WebProfileRoute route) {
    if (route.role == 'team') {
      return WebTeamPage(
        teamId: route.userId,
        role: widget.role,
        onBack: _closeProfile,
        onProfile: _openProfile,
        onChat: _openChat,
      );
    }
    final destination = resolveWebProfileDestination(
      viewerUid: widget.user.uid,
      viewerRole: widget.role,
      profileUid: route.userId,
      profileRole: route.role,
    );
    if (destination == WebProfileDestination.admin) {
      return WebAdminProfilePage(
        key: ValueKey('web-admin-profile:${widget.user.uid}'),
        uid: widget.user.uid,
        profile: liveProfile,
        onClose: _closeProfile,
        onOpenProfile: _openProfile,
      );
    }
    if (destination == WebProfileDestination.unavailable) {
      return const Center(child: Text('Profile unavailable.'));
    }
    return WebProfilePage(
      user: widget.user,
      role: widget.role,
      profile: liveProfile,
      viewedUserId: route.userId,
      viewedRole: route.role,
      onClose: _closeProfile,
      onOpenChat: _openChat,
      onOpenProfile: _openProfile,
      onOpenJob: _openJobFromProfile,
      onAdminInbox: () => _openAccount(WebAccountDestination.adminInbox),
      onOwnProfileChanged: route.userId == widget.user.uid
          ? _updateOwnProfile
          : null,
    );
  }

  void _openProfile(String userId, String role) {
    setState(() {
      if (profileRoute != null) profileHistory.add(profileRoute!);
      secondaryRoute = null;
      postingJob = false;
      jobReturnTarget = null;
      profileCoveredByJob = false;
      profileRoute = _WebProfileRoute(userId: userId, role: role);
    });
  }

  void _closeProfile() => setState(() {
    profileCoveredByJob = false;
    profileRoute = profileHistory.isEmpty ? null : profileHistory.removeLast();
  });

  void _openChat(String chatId) {
    setState(() {
      profileHistory.clear();
      selected = WebSection.chats;
      profileRoute = null;
      profileCoveredByJob = false;
      jobReturnTarget = null;
      secondaryRoute = null;
      postingJob = false;
      initialChatId = chatId;
      chatsNavigationRequestId++;
    });
  }

  void _openJob(
    String jobId, {
    bool? ownerMode,
    _JobReturnTarget? returnTarget,
    bool preserveProfile = false,
  }) {
    setState(() {
      selected = WebSection.jobs;
      initialJobId = jobId;
      initialJobOwnerMode = ownerMode;
      jobsNavigationRequestId++;
      jobReturnTarget = returnTarget;
      profileCoveredByJob = preserveProfile;
      secondaryRoute = null;
      postingJob = false;
      if (!preserveProfile) {
        profileHistory.clear();
        profileRoute = null;
      }
    });
  }

  void _openJobOnMap(String jobId) {
    setState(() {
      profileHistory.clear();
      selected = WebSection.map;
      initialMapJobId = jobId;
      mapNavigationRequestId++;
      jobReturnTarget = null;
      profileCoveredByJob = false;
      secondaryRoute = null;
      profileRoute = null;
      postingJob = false;
    });
  }

  void _openJobFromMap(String jobId) =>
      _openJob(jobId, ownerMode: false, returnTarget: _JobReturnTarget.map);

  void _openJobFromApplications(String jobId) =>
      _openJob(jobId, returnTarget: _JobReturnTarget.applications);

  void _openJobFromChats(String jobId) =>
      _openJob(jobId, returnTarget: _JobReturnTarget.chats);

  void _openJobFromProfile(String jobId, bool ownerView) => _openJob(
    jobId,
    ownerMode: ownerView,
    returnTarget: _JobReturnTarget.profile,
    preserveProfile: true,
  );

  void _closeTargetedJob() {
    final target = jobReturnTarget;
    if (target == null) return;
    setState(() {
      jobReturnTarget = null;
      if (target == _JobReturnTarget.profile) {
        profileCoveredByJob = false;
      } else {
        selected = target.section!;
      }
      if (target == _JobReturnTarget.map) mapSavedJobsRefreshToken++;
    });
  }

  void _openPostJob() {
    setState(() {
      postJobSiteId = null;
      selected = WebSection.jobs;
      profileRoute = null;
      profileHistory.clear();
      profileCoveredByJob = false;
      jobReturnTarget = null;
      secondaryRoute = null;
      postingJob = true;
    });
  }

  void _openPostJobForSite(String siteId) {
    _openPostJob();
    setState(() => postJobSiteId = siteId);
  }

  void _openApplications(
    String jobId, {
    String? applicationId,
    String? statusFilter,
  }) {
    setState(() {
      profileHistory.clear();
      selected = WebSection.applications;
      profileRoute = null;
      profileCoveredByJob = false;
      jobReturnTarget = null;
      secondaryRoute = null;
      postingJob = false;
      applicationsRoute = _ApplicationsRoute(
        jobId: jobId,
        applicationId: applicationId,
        statusFilter: statusFilter ?? ApplicationStatusUtils.allFilter,
      );
      applicationsNavigationRequestId++;
    });
  }

  void _selectSection(WebSection value) {
    setState(() {
      profileHistory.clear();
      selected = value;
      if (value == WebSection.workforce) {
        workforceSiteId = null;
        workforceRequestId++;
      }
      if (value == WebSection.talent) {
        workforceTalentRequest = null;
      }
      if (value == WebSection.calendar) {
        calendarTargetDate = null;
        calendarRefresh++;
      }
      profileRoute = null;
      profileCoveredByJob = false;
      jobReturnTarget = null;
      secondaryRoute = null;
      postingJob = false;
    });
  }

  void _openSiteCalendar(String siteId) => setState(() {
    calendarSiteId = siteId;
    calendarTargetDate = null;
    calendarRefresh++;
    selected = WebSection.calendar;
    visited.add(selected);
  });

  void _openSite(String siteId) => setState(() {
    selectedSiteId = siteId;
    siteRequestId++;
    selected = WebSection.sites;
    visited.add(selected);
  });

  void _openWorkforce(String siteId) => setState(() {
    workforceSiteId = siteId;
    workforceRequestId++;
    selected = WebSection.workforce;
    visited.add(selected);
  });

  void _openTalentFromWorkforce(WorkforceTalentRequest request) => setState(() {
    workforceTalentRequest = request;
    talentRequestId++;
    selected = WebSection.talent;
    visited.add(selected);
  });

  Widget _secondaryPage(_SecondaryRoute route) {
    return switch (route.kind) {
      _SecondaryKind.notifications => WebNotificationsPage(
        userId: widget.user.uid,
        role: widget.role,
        onClose: _closeSecondary,
        onRoute: _routeNotification,
      ),
      _SecondaryKind.savedJobs => WebSavedJobsPage(
        userId: widget.user.uid,
        onClose: _closeSecondary,
        onOpenProfile: _openProfile,
      ),
      _SecondaryKind.account => WebAccountPage(
        user: widget.user,
        role: widget.role,
        profile: liveProfile,
        initialDestination: route.destination ?? WebAccountDestination.account,
        onClose: _closeSecondary,
        onSignedOut: () => FirebaseAuth.instance.signOut(),
      ),
    };
  }

  void _closeSecondary() {
    setState(() => secondaryRoute = null);
  }

  void _updateOwnProfile(Map<String, dynamic> updates) {
    setState(() {
      liveProfile = {...liveProfile, ...updates};
      if (updates.containsKey('companyLogoUrl') ||
          updates.containsKey('profileHeaderImage')) {
        jobsRefreshRequestId++;
      }
    });
  }

  void _openNotifications() {
    setState(() {
      secondaryRoute = const _SecondaryRoute(_SecondaryKind.notifications);
    });
  }

  void _openAccountValue(String value) {
    if (value == 'savedJobs') {
      setState(() {
        secondaryRoute = const _SecondaryRoute(_SecondaryKind.savedJobs);
      });
      return;
    }
    final destination = WebAccountDestination.values.firstWhere(
      (item) => item.name == value,
      orElse: () => WebAccountDestination.account,
    );
    _openAccount(destination);
  }

  void _openAccount(WebAccountDestination destination) {
    setState(() {
      secondaryRoute = _SecondaryRoute(
        _SecondaryKind.account,
        destination: destination,
      );
    });
  }

  void _routeNotification(WebNotificationItem notification) {
    final data = notification.data;
    final targetType = _targetTypeFor(data);
    if (targetType == 'calendar') {
      final reminderSiteId = _cleanId(data['siteId']);
      final eventAt = data['eventAt'];
      if (reminderSiteId != null) {
        _openSiteCalendar(reminderSiteId);
      } else {
        _selectSection(WebSection.calendar);
      }
      if (eventAt is Timestamp) {
        setState(() {
          calendarTargetDate = eventAt.toDate();
          calendarRefresh++;
        });
      }
      return;
    }
    if (targetType == 'vacancy_invitation' && widget.role == 'worker') {
      _selectSection(WebSection.opportunities);
      return;
    }
    final targetId = _cleanId(data['targetId']);
    if (targetType == 'service_conversation' && targetId != null) {
      if (data['userId'] == widget.user.uid)
        openServiceConversation(context, widget.user.uid, targetId);
      return;
    }
    final chatId = _cleanId(data['chatId'] ?? targetId);
    final jobId = _cleanId(data['relatedJobId'] ?? data['jobId'] ?? targetId);
    final applicationId = _cleanId(
      data['relatedApplicationId'] ?? data['applicationId'] ?? targetId,
    );
    if (targetType == 'chat' && chatId != null) {
      _openChat(chatId);
      return;
    }
    if ((targetType == 'application' || targetType == 'offer') &&
        applicationId != null) {
      _openApplications(
        jobId ?? '',
        applicationId: applicationId,
        statusFilter: ApplicationStatusUtils.allFilter,
      );
      return;
    }
    if ((targetType == 'job' || targetType == 'inactive_job') &&
        jobId != null) {
      _openJob(jobId);
      return;
    }
    if (targetType == 'billing' || targetType == 'payment') {
      _openAccount(WebAccountDestination.billing);
      return;
    }
    if (targetType == 'admin_message' ||
        targetType == 'support_request' ||
        targetType == 'report') {
      _openAccount(WebAccountDestination.adminInbox);
      return;
    }
  }

  String _targetTypeFor(Map<String, dynamic> data) {
    final explicit = _cleanId(data['targetType']);
    if (explicit != null) return explicit;
    final type = (data['type'] ?? '').toString().trim().toLowerCase();
    if (type == 'message' || data['chatId'] != null) return 'chat';
    if (type == 'billing' || data['relatedPaymentRequestId'] != null) {
      return 'billing';
    }
    if (type == 'report' || data['relatedReportId'] != null) return 'report';
    if (type == 'support' || data['relatedSupportRequestId'] != null) {
      return 'support_request';
    }
    if (type == 'admin_message') return 'admin_message';
    if (type.contains('offer') || type.startsWith('work_start')) return 'offer';
    if (type == 'application' || type == 'application_status') {
      return 'application';
    }
    if (type == 'job_alert' ||
        type == 'job_status' ||
        type == 'package_approval') {
      return 'job';
    }
    return 'notification';
  }

  String? _cleanId(dynamic value) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty || text == 'null') return null;
    return text;
  }
}

class _WebProfileRoute {
  const _WebProfileRoute({required this.userId, required this.role});

  final String userId;
  final String role;
}

class _ApplicationsRoute {
  const _ApplicationsRoute({
    required this.jobId,
    required this.statusFilter,
    this.applicationId,
  });

  final String jobId;
  final String statusFilter;
  final String? applicationId;
}

enum _SecondaryKind { notifications, savedJobs, account }

enum _JobReturnTarget {
  map('Back to Jobs Map', WebSection.map),
  applications('Back to Applications', WebSection.applications),
  chats('Back to Chats', WebSection.chats),
  workforce('Back to Workforce', WebSection.workforce),
  profile('Back to profile', null);

  const _JobReturnTarget(this.label, this.section);

  final String label;
  final WebSection? section;
}

class _SecondaryRoute {
  const _SecondaryRoute(this.kind, {this.destination});

  final _SecondaryKind kind;
  final WebAccountDestination? destination;
}
