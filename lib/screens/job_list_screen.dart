import '../l10n/mobile_strings.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:test_app/services/job_alert_service.dart';
import 'package:test_app/services/job_repository.dart';
import 'package:test_app/services/worker_job_application_status.dart';
import '../models/job.dart';
import '../services/geocoding_service.dart';
import '../services/job_taxonomy_service.dart';
import '../services/job_matching_service.dart';
import '../services/ask_stroyka_service.dart';
import 'filter_sheet.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';
import '../widgets/job_card.dart';
import '../widgets/job_pagination.dart';
import '../widgets/ask_stroyka_voice_sheet.dart';
import '../widgets/smart_job_search.dart';

enum SortType {
  nearest,
  highestPay,
  newest,
}

class JobListScreen extends StatefulWidget {
  const JobListScreen({
    super.key,
    this.jobsStream,
    this.savedJobsStream,
    this.appliedJobsStream,
    this.refreshAction,
    this.userIdProvider,
    this.lookupLocation = true,
    this.onOpenOpportunities,
    this.notificationAction,
  });

  final Stream<List<Job>>? jobsStream;
  final Stream<Set<String>>? savedJobsStream;
  final Stream<Set<String>>? appliedJobsStream;
  final Future<void> Function()? refreshAction;
  final String? Function()? userIdProvider;
  final bool lookupLocation;
  final VoidCallback? onOpenOpportunities;
  final Widget? notificationAction;

  @override
  State<JobListScreen> createState() => _JobListScreenState();
}

class _JobListScreenState extends State<JobListScreen> {
  static const int _jobsPerPage = 10;

  late final jobRepository = JobRepository();
  late final jobAlertService = JobAlertService();
  final geocodingService = GeocodingService();

  double? userLat;
  double? userLng;

  SortType sortType = SortType.nearest;

  FilterResult filters = FilterResult(
    trade: "All",
    jobType: "All",
    distance: 50,
    postcode: "",
  );

  String searchQuery = "";
  List<ConstructionRole> selectedRoles = [];
  JobSearchFilters searchFilters = const JobSearchFilters();
  AiFindJobIntent? aiSearch;
  String? aiOwnerId;
  String? filtersOwnerId;
  int currentPage = 1;
  late Stream<List<Job>> jobsStream;
  Stream<Set<String>>? savedJobsStream;
  String? savedJobsUid;
  bool showSavedOnly = false;
  Stream<Set<String>>? appliedJobsStream;
  String? appliedJobsUid;

  Stream<Set<String>> appliedJobsStreamFor(String uid) {
    if (appliedJobsUid != uid || appliedJobsStream == null) {
      appliedJobsUid = uid;
      appliedJobsStream = WorkerJobApplicationStatus.watch(uid);
    }
    return appliedJobsStream!;
  }

  @override
  void initState() {
    super.initState();
    jobsStream = widget.jobsStream ?? jobRepository.getJobs();
    if (widget.lookupLocation) getUserLocation();
  }

  Stream<Set<String>> savedJobsStreamFor(String uid) {
    if (savedJobsUid != uid || savedJobsStream == null) {
      savedJobsUid = uid;
      savedJobsStream = jobRepository.getSavedJobsStream(uid);
    }
    return savedJobsStream!;
  }

  Future<void> getUserLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) return;

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) return;
      setState(() {
        userLat = position.latitude;
        userLng = position.longitude;
      });
    } catch (_) {
      // Location is optional; a permission or device failure cannot hide Jobs.
    }
  }

  Future<void> _openAskStroyka() async {
    final ownerId = FirebaseAuth.instance.currentUser?.uid;
    if (ownerId == null) return;
    final intent = await showAskStroykaVoice(context);
    if (!mounted ||
        intent == null ||
        FirebaseAuth.instance.currentUser?.uid != ownerId) {
      return;
    }
    setState(() {
      aiOwnerId = ownerId;
      aiSearch = intent;
      selectedRoles = [intent.trade];
      searchQuery = intent.keywords;
      searchFilters = JobSearchFilters(
        city: intent.location,
        distance: intent.radiusMiles ?? 50,
        minPay: intent.rateMin ?? 0,
        maxPay: intent.rateMin != null && intent.rateMin! > 50
            ? (intent.rateMin! > 200 ? intent.rateMin! : 200)
            : 50,
        employmentTypes:
            intent.paymentType == null ? const {} : {intent.paymentType!},
        availableFrom: intent.availableFrom,
      );
      showSavedOnly = false;
      sortType = SortType.newest;
      currentPage = 1;
    });
  }

  double calculateDistance(double lat, double lng) {
    if (userLat == null || userLng == null) {
      return double.infinity;
    }

    final meters = Geolocator.distanceBetween(
      userLat!,
      userLng!,
      lat,
      lng,
    );

    return meters / 1609.34;
  }

  Future<void> saveJobAlert() async {
    final alertFilters = await showModalBottomSheet<FilterResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FilterSheet(
        current: filters,
        title: mobileStrings(context).jobSubscription,
        actionLabel: "Subscribe",
        showDistance: true,
      ),
    );

    if (alertFilters == null) return;
    if (!mounted) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).pleaseLogIn)),
      );
      return;
    }

    final postcode = alertFilters.postcode.trim();
    if (postcode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mobileStrings(context).jobAlertPostcode),
        ),
      );
      return;
    }

    final center = await geocodingService.lookupUKPostcode(postcode);
    if (center == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mobileStrings(context).postcodeNotFound),
        ),
      );
      return;
    }

    await jobAlertService.saveWorkerAlert(
      userId: user.uid,
      trade: alertFilters.trade,
      jobType: alertFilters.jobType,
      distance: alertFilters.distance,
      postcode: center.postcode,
      lat: center.lat,
      lng: center.lng,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mobileStrings(context).jobAlertSaved)),
    );
  }

  String sortLabel() {
    switch (sortType) {
      case SortType.nearest:
        return mobileStrings(context).nearest;
      case SortType.highestPay:
        return mobileStrings(context).highestPay;
      case SortType.newest:
        return mobileStrings(context).newest;
    }
  }

  Future<void> toggleSavedJob(Job job, bool isSaved) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await jobRepository.toggleSaveJob(user.uid, job.id, isSaved);
  }

  Future<void> refreshJobs() async {
    try {
      await (widget.refreshAction?.call() ?? jobRepository.refreshPublicJobs());
      if (widget.lookupLocation) getUserLocation();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(mobileStrings(context).jobsRefreshError),
        action: SnackBarAction(
            label: mobileStrings(context).retry, onPressed: refreshJobs),
      ));
    }
  }

  Widget buildJobCard(Job job, bool isSaved, bool isApplied,
      {String? matchLabel}) {
    final distance = calculateDistance(job.lat, job.lng);
    return JobCard(
      job: job,
      compactWorkerLayout: true,
      workerApplied: isApplied,
      statusText: matchLabel,
      detailText: distance == double.infinity
          ? null
          : "${distance.toStringAsFixed(1)} miles away",
      trailingAction: IconButton(
        tooltip: isSaved
            ? mobileStrings(context).removeSaved
            : mobileStrings(context).saveJob,
        icon: Icon(
          isSaved ? Icons.favorite : Icons.favorite_border,
          color: isSaved ? Colors.red : AppColors.action,
        ),
        onPressed: () => toggleSavedJob(job, isSaved),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userId = widget.userIdProvider?.call() ??
        (widget.userIdProvider == null
            ? FirebaseAuth.instance.currentUser?.uid
            : null);
    if (filtersOwnerId != userId) {
      filtersOwnerId = userId;
      aiOwnerId = null;
      aiSearch = null;
      selectedRoles = [];
      searchQuery = '';
      searchFilters = const JobSearchFilters();
      filters = FilterResult(trade: 'All', jobType: 'All', distance: 50);
      showSavedOnly = false;
      currentPage = 1;
    }

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        titleSpacing: 4,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(mobileStrings(context).jobs),
        ),
        leadingWidth: widget.onOpenOpportunities == null
            ? null
            : (AskStroykaFeature.enabled ? 96 : 48),
        leading: widget.onOpenOpportunities == null
            ? (AskStroykaFeature.enabled
                ? IconButton(
                    key: const Key('ask-stroyka-mobile'),
                    tooltip: mobileStrings(context).askStroyka,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    onPressed: _openAskStroyka,
                  )
                : null)
            : Row(children: [
                IconButton(
                  tooltip: mobileStrings(context).opportunities,
                  icon: const Icon(Icons.local_offer_outlined),
                  onPressed: widget.onOpenOpportunities,
                ),
                if (AskStroykaFeature.enabled)
                  IconButton(
                    key: const Key('ask-stroyka-mobile'),
                    tooltip: mobileStrings(context).askStroyka,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    onPressed: _openAskStroyka,
                  ),
              ]),
        actions: [
          IconButton(
            tooltip: mobileStrings(context).subscribeJobs,
            icon: const Icon(Icons.business_center_outlined),
            onPressed: saveJobAlert,
          ),
          IconButton(
            tooltip: showSavedOnly
                ? mobileStrings(context).showAllJobs
                : mobileStrings(context).showSaved,
            icon: Icon(
              showSavedOnly ? Icons.favorite : Icons.favorite_border,
              color: showSavedOnly ? Colors.red : null,
            ),
            onPressed: () {
              setState(() {
                showSavedOnly = !showSavedOnly;
                currentPage = 1;
              });
            },
          ),
          if (widget.notificationAction != null) widget.notificationAction!,
        ],
      ),
      body: StroykaScreenBody(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<Set<String>>(
                key: ValueKey('saved-$userId'),
                stream: userId == null
                    ? (widget.savedJobsStream ?? Stream.value(<String>{}))
                    : (widget.savedJobsStream ?? savedJobsStreamFor(userId)),
                builder: (context, savedSnapshot) {
                  final savedJobIds = savedSnapshot.data ?? <String>{};

                  return StreamBuilder<List<Job>>(
                    stream: jobsStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                            child: TextButton(
                          onPressed: () => setState(() => jobsStream =
                              widget.jobsStream ?? jobRepository.getJobs()),
                          child: Text(mobileStrings(context).jobsLoadError),
                        ));
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return StreamBuilder<Set<String>>(
                        key: ValueKey('applied-$userId'),
                        stream: userId == null
                            ? (widget.appliedJobsStream ??
                                Stream.value(<String>{}))
                            : (widget.appliedJobsStream ??
                                appliedJobsStreamFor(userId)),
                        builder: (context, appliedSnapshot) {
                          if (appliedSnapshot.hasError) {
                            return Center(
                              child: TextButton(
                                onPressed: () => setState(() {
                                  appliedJobsStream = null;
                                }),
                                child: Text(mobileStrings(context)
                                    .applicationsLoadError),
                              ),
                            );
                          }
                          if (!appliedSnapshot.hasData) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }
                          final appliedJobIds = appliedSnapshot.data!;
                          final jobs = snapshot.data!;
                          final sourceJobs = showSavedOnly
                              ? jobs
                                  .where((job) => savedJobIds.contains(job.id))
                                  .toList()
                              : jobs;

                          final searchField = SmartJobSearchField(
                            compactHeight: 48,
                            hintText: mobileStrings(context).searchRoleCompany,
                            selectedRoles: selectedRoles,
                            query: searchQuery,
                            filters: searchFilters,
                            jobs: sourceJobs,
                            onChanged: (value) {
                              setState(() {
                                selectedRoles = value.roles;
                                searchQuery = value.query;
                                searchFilters = value.filters;
                                aiSearch = null;
                                currentPage = 1;
                              });
                            },
                          );

                          final effectiveAi =
                              aiOwnerId == userId ? aiSearch : null;
                          final eligibleJobs = sourceJobs.where((job) {
                            if (filters.trade != "All" &&
                                !JobTaxonomyService.matchesTradeFilter(
                                  job,
                                  filters.trade,
                                )) {
                              return false;
                            }

                            if (filters.jobType != "All" &&
                                job.jobType.toLowerCase() !=
                                    filters.jobType.toLowerCase()) {
                              return false;
                            }

                            return true;
                          }).toList();
                          final matches = JobMatchingService.rank(
                            eligibleJobs,
                            JobMatchCriteria(
                              roles: selectedRoles,
                              query: searchQuery,
                              locations: searchFilters.city,
                              radiusMiles: searchFilters.distance,
                              minPay: searchFilters.minPay,
                              maxPay: searchFilters.maxPay,
                              employmentTypes: searchFilters.employmentTypes,
                              availableFrom: searchFilters.availableFrom,
                            ),
                            withinCategory: (a, b) => switch (sortType) {
                              SortType.nearest =>
                                calculateDistance(a.lat, a.lng)
                                    .compareTo(calculateDistance(b.lat, b.lng)),
                              SortType.highestPay => b.rate.compareTo(a.rate),
                              SortType.newest => (b.createdAt ?? DateTime(1970))
                                  .compareTo(a.createdAt ?? DateTime(1970)),
                            },
                          );
                          final filteredJobs = matches.entries
                              .map((entry) => entry.job)
                              .toList();
                          final labels = {
                            for (final entry in matches.entries)
                              entry.job.id: JobMatchingService.labelFor(entry),
                          };

                          final totalPages =
                              (filteredJobs.length / _jobsPerPage).ceil();
                          final safePage = totalPages == 0
                              ? 1
                              : currentPage.clamp(1, totalPages).toInt();
                          final pageStart = (safePage - 1) * _jobsPerPage;
                          final pageJobs = filteredJobs
                              .skip(pageStart)
                              .take(_jobsPerPage)
                              .toList();

                          return Column(
                            children: [
                              searchField,
                              if (matches.hasSimilarButNoBest)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  child: Text(
                                      mobileStrings(context)
                                          .similarJobs(filteredJobs.length),
                                      style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface)),
                                ),
                              if (effectiveAi != null)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  child: Wrap(
                                      spacing: 6,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        InputChip(
                                            label: Text(mobileStrings(context)
                                                .labelValue(
                                                    mobileStrings(context)
                                                        .location,
                                                    searchFilters.city)),
                                            onDeleted: () => setState(() {
                                                  searchFilters = searchFilters
                                                      .copyWith(city: '');
                                                  aiSearch = null;
                                                })),
                                        if (searchFilters.availableFrom != null)
                                          InputChip(
                                              label: Text(mobileStrings(context)
                                                  .labelValue(
                                                      mobileStrings(context)
                                                          .availableFrom,
                                                      '${searchFilters.availableFrom!.day}/${searchFilters.availableFrom!.month}')),
                                              onDeleted: () => setState(() {
                                                    searchFilters =
                                                        searchFilters.copyWith(
                                                            clearAvailableFrom:
                                                                true);
                                                    aiSearch = null;
                                                  })),
                                        Text(mobileStrings(context)
                                            .matchingJobs(filteredJobs.length)),
                                      ]),
                                ),
                              if (effectiveAi != null && filteredJobs.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  child: Wrap(spacing: 8, children: [
                                    Text(mobileStrings(context).noMatchingJobs),
                                    TextButton(
                                        onPressed: () => setState(() {
                                              searchFilters = searchFilters
                                                  .copyWith(city: '');
                                              aiSearch = null;
                                              currentPage = 1;
                                            }),
                                        child: Text(mobileStrings(context)
                                            .expandLocation)),
                                    TextButton(
                                        onPressed: _openAskStroyka,
                                        child: Text(mobileStrings(context)
                                            .changeTrade)),
                                    if (effectiveAi.availableFrom != null)
                                      TextButton(
                                          onPressed: () =>
                                              setState(() => aiSearch = null),
                                          child: Text(mobileStrings(context)
                                              .removeDatePreference)),
                                  ]),
                                ),
                              Expanded(
                                child: RefreshIndicator(
                                  onRefresh: refreshJobs,
                                  child: pageJobs.isEmpty
                                      ? ListView(
                                          physics:
                                              const AlwaysScrollableScrollPhysics(),
                                          children: [
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 24,
                                                  ),
                                              child: StroykaSurface(
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(showSavedOnly
                                                        ? mobileStrings(context)
                                                            .noSavedJobs
                                                        : mobileStrings(context)
                                                            .noJobs),
                                                    if (!showSavedOnly)
                                                      TextButton(
                                                        onPressed: () =>
                                                            setState(() {
                                                          selectedRoles = [];
                                                          searchQuery = '';
                                                          searchFilters =
                                                              const JobSearchFilters();
                                                          aiSearch = null;
                                                          currentPage = 1;
                                                        }),
                                                        child: Text(mobileStrings(
                                                                context)
                                                            .clearSearchFilters),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        )
                                      : ListView.builder(
                                          physics:
                                              const AlwaysScrollableScrollPhysics(),
                                          itemCount: pageJobs.length,
                                          itemBuilder: (context, index) {
                                            final job = pageJobs[index];

                                            return buildJobCard(
                                              job,
                                              savedJobIds.contains(job.id),
                                              appliedJobIds.contains(job.id),
                                              matchLabel: searchFilters
                                                              .availableFrom !=
                                                          null ||
                                                      matches
                                                          .hasSimilarButNoBest
                                                  ? labels[job.id]
                                                  : null,
                                            );
                                          },
                                        ),
                                ),
                              ),
                              JobPagination(
                                currentPage: safePage,
                                totalItems: filteredJobs.length,
                                itemsPerPage: _jobsPerPage,
                                onPageChanged: (page) {
                                  setState(() => currentPage = page);
                                },
                              ),
                            ],
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
