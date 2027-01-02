import 'package:flutter/material.dart';

import '../../../models/job.dart';
import '../../../services/job_start_date.dart';
import '../../theme/web_theme.dart';
import '../../widgets/web_design_components.dart';
import '../../widgets/web_remote_image.dart';
import 'web_job_display.dart';
import 'web_vacancy_lifecycle_status.dart';
import 'web_worker_job_application_status.dart';

class WebWorkerVacancyCard extends StatelessWidget {
  const WebWorkerVacancyCard({
    super.key,
    required this.job,
    this.matchLabel,
    this.titleOverride,
    required this.selected,
    required this.saved,
    required this.onTap,
    this.compact = false,
    this.applicationStatus,
    this.applicationStatusResolved = true,
    this.showApplicationStatus = true,
    this.showVacancyLifecycleStatus = false,
    this.distanceMiles,
    this.onToggleSaved,
    this.onViewVacancy,
  });

  final Job job;
  final String? matchLabel;
  final String? titleOverride;
  final bool selected;
  final bool saved;
  final VoidCallback onTap;
  final bool compact;
  final WebWorkerJobApplicationStatus? applicationStatus;
  final bool applicationStatusResolved;
  final bool showApplicationStatus;
  final bool showVacancyLifecycleStatus;
  final double? distanceMiles;
  final VoidCallback? onToggleSaved;
  final VoidCallback? onViewVacancy;

  @override
  Widget build(BuildContext context) {
    final rate = webJobRate(job);
    final posted = webJobPostedLabel(job);
    return InkWell(
      borderRadius: BorderRadius.circular(WebRadii.card),
      onTap: onTap,
      child: Container(
        padding:
            EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 7 : 10),
        decoration: BoxDecoration(
          color: selected ? WebTheme.accentSoft : WebTheme.surface,
          borderRadius: BorderRadius.circular(WebRadii.card),
          border: Border.all(
            color: selected ? WebTheme.accent : WebTheme.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    titleOverride ?? job.displayTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: WebTypography.cardTitle,
                  ),
                ),
                if (rate != null) ...[
                  const SizedBox(width: WebSpacing.xs),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 128),
                    child: Text(
                      rate,
                      textAlign: TextAlign.end,
                      style: WebTypography.cardTitle.copyWith(
                        color: WebTheme.accent,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: WebSpacing.xs),
            Row(
              children: [
                WebCircleImage(
                  url: job.companyLogo,
                  size: 44,
                  fallbackIcon: Icons.business_outlined,
                ),
                const SizedBox(width: WebSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (job.companyName.trim().isNotEmpty)
                        Text(
                          job.companyName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: WebTheme.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (job.fullAddress.trim().isNotEmpty)
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 15,
                              color: WebTheme.accent,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                job.fullAddress,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: WebTheme.muted),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (onToggleSaved != null)
                  IconButton(
                    tooltip: saved ? 'Remove from saved' : 'Save job',
                    onPressed: onToggleSaved,
                    icon: Icon(
                      saved ? Icons.favorite : Icons.favorite_border,
                      color: WebTheme.accent,
                      size: 20,
                    ),
                  ),
              ],
            ),
            if (posted != null ||
                onViewVacancy != null ||
                showVacancyLifecycleStatus ||
                (showApplicationStatus && applicationStatusResolved))
              Padding(
                padding: const EdgeInsets.only(top: WebSpacing.xxs),
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: WebSpacing.xs,
                        runSpacing: WebSpacing.xxs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (showVacancyLifecycleStatus)
                            webVacancyLifecycleBadge(job),
                          if (showApplicationStatus &&
                              applicationStatusResolved)
                            _ApplicationStatusBadge(status: applicationStatus),
                          if (posted != null)
                            Text(posted, style: WebTypography.caption),
                        ],
                      ),
                    ),
                    if (onViewVacancy != null)
                      IconButton(
                        tooltip: 'View vacancy',
                        onPressed: onViewVacancy,
                        icon: const Icon(Icons.visibility_outlined, size: 19),
                      ),
                  ],
                ),
              ),
            SizedBox(height: compact ? 3 : 5),
            Wrap(
              spacing: 8,
              runSpacing: compact ? 3 : 5,
              children: [
                if (matchLabel != null) _FactChip(label: matchLabel!),
                _FactChip(label: webJobWorkFormat(job)),
                if (job.duration.trim().isNotEmpty)
                  _FactChip(label: job.duration),
                _FactChip(
                  label: 'Start: ${formatJobStartDate(job.startDate)}',
                ),
                if (distanceMiles != null)
                  _FactChip(
                    label: '${distanceMiles!.toStringAsFixed(1)} miles away',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ApplicationStatusBadge extends StatelessWidget {
  const _ApplicationStatusBadge({required this.status});

  final WebWorkerJobApplicationStatus? status;

  @override
  Widget build(BuildContext context) {
    final resolved = status;
    final label = resolved?.label ?? 'Not Applied';
    final tone = resolved?.tone ?? WebStatusTone.neutral;
    final colors = switch (tone) {
      WebStatusTone.success => (WebTheme.accent, WebTheme.accentSoft),
      WebStatusTone.info => (WebTheme.info, WebTheme.infoSoft),
      WebStatusTone.danger => (WebTheme.danger, WebTheme.dangerSoft),
      WebStatusTone.warning => (WebTheme.warning, WebTheme.warningSoft),
      WebStatusTone.neutral => (WebTheme.muted, WebTheme.surfaceAlt),
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 116),
      child: Tooltip(
        message: label,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: colors.$2,
            borderRadius: BorderRadius.circular(WebRadii.tag),
            border: Border.all(color: colors.$1.withValues(alpha: 0.28)),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.$1,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _FactChip extends StatelessWidget {
  const _FactChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: WebTheme.surface,
        borderRadius: BorderRadius.circular(WebRadii.tag),
        border: Border.all(color: WebTheme.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: WebTheme.ink,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
