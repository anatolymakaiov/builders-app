import '../l10n/mobile_strings.dart';
import '../l10n/mobile_labels.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/safe_profile_service.dart';
import 'package:flutter/material.dart';

import '../models/job.dart';
import '../services/job_start_date.dart';
import '../screens/job_details_screen.dart';
import '../theme/stroyka_background.dart';
import '../theme/app_theme.dart';

class JobCard extends StatelessWidget {
  final Job job;
  final VoidCallback? onTap;
  final Widget? trailingAction;
  final Widget? bottomAction;
  final String? statusText;
  final Color? statusColor;
  final String? detailText;
  final bool unread;
  final String? distanceText;
  final EdgeInsetsGeometry margin;
  final bool dense;
  final bool showPostedDate;
  final bool compactWorkerLayout;
  final bool? workerApplied;

  const JobCard({
    super.key,
    required this.job,
    this.onTap,
    this.trailingAction,
    this.bottomAction,
    this.statusText,
    this.statusColor,
    this.detailText,
    this.unread = false,
    this.distanceText,
    this.margin = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    this.dense = false,
    this.showPostedDate = true,
    this.compactWorkerLayout = false,
    this.workerApplied,
  });

  @override
  Widget build(BuildContext context) {
    return StroykaSurface(
      margin: margin,
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap ??
            () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => JobDetailScreen(job: job),
                ),
              );
            },
        child: Padding(
          padding: EdgeInsets.all(dense ? 12 : 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (unread) ...[
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(top: 8, right: 10),
                      decoration: const BoxDecoration(
                        color: AppColors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                  Expanded(
                    child: _CompanyHeader(
                      job: job,
                      detailText: detailText,
                      showPostedDate: showPostedDate,
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (compactWorkerLayout && trailingAction != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        trailingAction!,
                        Column(
                          children: [
                            _CompanyLogo(job: job),
                            if (workerApplied != null) ...[
                              const SizedBox(height: 2),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 3, vertical: 1),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceAlt,
                                  border: Border.all(
                                      color: AppColors.blueprintLine),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  workerApplied!
                                      ? mobileStrings(context).applied
                                      : mobileStrings(context).notApplied,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: AppColors.greenDark,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _CompanyLogo(job: job),
                        if (statusText != null && statusText!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          AppChip.status(
                            statusText!,
                            color: statusColor ?? AppColors.status(statusText!),
                          ),
                        ],
                        if (trailingAction != null) ...[
                          const SizedBox(height: 6),
                          trailingAction!,
                        ],
                      ],
                    ),
                ],
              ),
              SizedBox(height: compactWorkerLayout ? 4 : 10),
              Wrap(
                spacing: 8,
                runSpacing: compactWorkerLayout ? 6 : 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (job.workFormatText.trim().isNotEmpty)
                    AppChip(
                        icon: Icons.work_outline,
                        label: mobileWorkFormat(context, job.jobType)),
                  if (job.duration.trim().isNotEmpty)
                    AppChip(icon: Icons.schedule, label: job.duration.trim()),
                  AppChip(
                    icon: Icons.event_outlined,
                    label: mobileStrings(context).labelValue(
                      mobileStrings(context).start,
                      job.startDate == null
                          ? mobileStrings(context).notSpecified
                          : formatJobStartDate(job.startDate),
                    ),
                  ),
                  if (job.listRateText.isNotEmpty)
                    AppChip(
                      icon: Icons.payments_outlined,
                      label: job.listRateText,
                      color: AppColors.greenDark,
                    ),
                  if (distanceText != null && distanceText!.isNotEmpty)
                    AppChip(icon: Icons.place_outlined, label: distanceText!),
                ],
              ),
              if (bottomAction != null) ...[
                const SizedBox(height: 10),
                bottomAction!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CompanyHeader extends StatelessWidget {
  final Job job;
  final String? detailText;
  final bool showPostedDate;

  const _CompanyHeader({
    required this.job,
    this.detailText,
    required this.showPostedDate,
  });

  @override
  Widget build(BuildContext context) {
    if (job.ownerId.isEmpty || job.ownerId == "unknown") {
      return _TitleBlock(
        job: job,
        companyName: job.companyName,
        detailText: detailText,
        showPostedDate: showPostedDate,
      );
    }

    return FutureBuilder<DocumentSnapshot>(
      future: SafeProfileService().profile(job.ownerId).get(),
      builder: (context, snapshot) {
        String companyName = job.companyName.trim();
        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>;
          companyName = (data["companyName"] ?? data["name"] ?? companyName)
              .toString()
              .trim();
        }

        return _TitleBlock(
          job: job,
          companyName: companyName,
          detailText: detailText,
          showPostedDate: showPostedDate,
        );
      },
    );
  }
}

class _TitleBlock extends StatelessWidget {
  final Job job;
  final String companyName;
  final String? detailText;
  final bool showPostedDate;

  const _TitleBlock({
    required this.job,
    required this.companyName,
    this.detailText,
    required this.showPostedDate,
  });

  @override
  Widget build(BuildContext context) {
    final location = [
      job.city.trim(),
      job.postcode.trim(),
    ].where((item) => item.isNotEmpty).join(" ");
    final postedDate = showPostedDate ? job.postedAt : null;
    final postedText =
        postedDate == null ? "" : "Posted: ${_formatPostedDate(postedDate)}";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          job.displayTitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.cardTitle,
        ),
        if (companyName.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            companyName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ],
        if (location.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            location,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
        if (postedText.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            postedText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
        if (detailText != null && detailText!.trim().isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            detailText!.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  String _formatPostedDate(DateTime date) {
    const months = [
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec",
    ];
    final month = months[(date.month - 1).clamp(0, 11)];
    return "${date.day} $month ${date.year}";
  }
}

class _CompanyLogo extends StatelessWidget {
  final Job job;

  const _CompanyLogo({required this.job});

  @override
  Widget build(BuildContext context) {
    if (job.ownerId.isEmpty || job.ownerId == "unknown") {
      return _Logo(photo: job.companyLogo);
    }

    return FutureBuilder<DocumentSnapshot>(
      future: SafeProfileService().profile(job.ownerId).get(),
      builder: (context, snapshot) {
        String? photo = job.companyLogo;
        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>;
          photo = (data["photo"] ?? data["companyLogo"] ?? photo)?.toString();
        }

        return _Logo(photo: photo);
      },
    );
  }
}

class _Logo extends StatelessWidget {
  final String? photo;

  const _Logo({this.photo});

  @override
  Widget build(BuildContext context) {
    return StroykaAvatar(
      imageUrl: photo,
      fallbackIcon: Icons.business,
      size: 64,
    );
  }
}
