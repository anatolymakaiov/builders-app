import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'app_blueprint.dart';
import 'app_cards.dart';
import 'app_colors.dart';
import 'app_typography.dart';
import '../widgets/app_cached_image.dart';

class StroykaAvatar extends StatelessWidget {
  final String? imageUrl;
  final IconData fallbackIcon;
  final double size;
  final Color backgroundColor;

  const StroykaAvatar({
    super.key,
    this.imageUrl,
    required this.fallbackIcon,
    this.size = 88,
    this.backgroundColor = AppColors.surfaceAlt,
  });

  @override
  Widget build(BuildContext context) {
    return AppCachedCircleAvatar(
      imageUrl: imageUrl,
      fallbackIcon: fallbackIcon,
      radius: size / 2,
      backgroundColor: backgroundColor,
      iconSize: size * 0.44,
    );
  }
}

class StroykaProfileHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? avatarUrl;
  final String? headerImageUrl;
  final ImageProvider? privateAvatar;
  final ImageProvider? privateCover;
  final IconData fallbackIcon;
  final Widget? headerControls;
  final Widget? leadingHeaderAction;
  final Widget? leftBottomAction;
  final Widget? rightBottomAction;
  final EdgeInsetsGeometry margin;
  final double avatarSize;
  final VoidCallback? onAvatarPressed;
  final VoidCallback? onCoverPressed;
  final String? avatarActionLabel;
  final String? coverActionLabel;

  const StroykaProfileHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.avatarUrl,
    this.headerImageUrl,
    this.privateAvatar,
    this.privateCover,
    required this.fallbackIcon,
    this.headerControls,
    this.leadingHeaderAction,
    this.leftBottomAction,
    this.rightBottomAction,
    this.margin = const EdgeInsets.fromLTRB(12, 12, 12, 10),
    this.avatarSize = 88,
    this.onAvatarPressed,
    this.onCoverPressed,
    this.avatarActionLabel,
    this.coverActionLabel,
  });

  @override
  Widget build(BuildContext context) {
    final headerImage = headerImageUrl?.trim();
    final hasHeaderImage = headerImage != null && headerImage.isNotEmpty;
    final hasControls = headerControls != null;
    final hasSubtitle = subtitle != null && subtitle!.trim().isNotEmpty;
    final headerHeight = hasControls ? 220.0 : (hasSubtitle ? 210.0 : 188.0);

    final avatar = privateAvatar != null
        ? CircleAvatar(radius: avatarSize / 2, backgroundImage: privateAvatar)
        : StroykaAvatar(
            imageUrl: avatarUrl,
            fallbackIcon: fallbackIcon,
            size: avatarSize,
          );
    final cover = ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: headerHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (privateCover != null)
              Image(image: privateCover!, fit: BoxFit.cover)
            else if (hasHeaderImage)
              if (kIsWeb)
                AppCachedImage(
                  imageUrl: headerImage,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: headerHeight,
                )
              else
                DecoratedBox(
                  decoration: BoxDecoration(
                    image: DecorationImage(
                      image: appCachedImageProvider(headerImage),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.08),
                    Colors.black.withValues(alpha: 0.16),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.92),
                    width: 1,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (hasControls)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        child: headerControls!,
                      ),
                    if (leadingHeaderAction != null)
                      Positioned(left: 0, top: 0, child: leadingHeaderAction!),
                    Center(
                      child: Padding(
                        padding: EdgeInsets.only(top: hasControls ? 8 : 0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (onAvatarPressed == null)
                              avatar
                            else
                              Tooltip(
                                message: avatarActionLabel ?? '',
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: onAvatarPressed,
                                  child: avatar,
                                ),
                              ),
                            const SizedBox(height: 8),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: AppColors.ink,
                              ),
                            ),
                            if (hasSubtitle) ...[
                              const SizedBox(height: 3),
                              Text(
                                subtitle!.trim(),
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
                    ),
                    if (onCoverPressed != null)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton.filledTonal(
                          tooltip: coverActionLabel,
                          onPressed: onCoverPressed,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                        ),
                      ),
                    if (leftBottomAction != null)
                      Positioned(left: 0, bottom: 0, child: leftBottomAction!),
                    if (rightBottomAction != null)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: rightBottomAction!,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return AppCard(
      margin: margin,
      padding: EdgeInsets.zero,
      child: onCoverPressed == null
          ? cover
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: onCoverPressed,
              child: cover,
            ),
    );
  }
}

class StroykaTabBar extends StatelessWidget {
  final List<String> labels;
  final EdgeInsetsGeometry margin;
  final ValueChanged<int>? onTap;

  const StroykaTabBar({
    super.key,
    required this.labels,
    this.margin = const EdgeInsets.symmetric(horizontal: 12),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      child: CustomPaint(
        painter: BlueprintDecorationPainter(
          fillColor: AppColors.surface.withValues(alpha: 0.92),
          lineColor: AppColors.blueprintLine,
          gridColor: AppColors.blueprintLine,
          radius: 999,
          subtle: true,
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: TabBar(
            onTap: onTap,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            indicator: const BoxDecoration(
              color: AppColors.green,
              borderRadius: BorderRadius.all(Radius.circular(999)),
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            labelColor: Colors.white,
            unselectedLabelColor: AppColors.ink,
            labelPadding: const EdgeInsets.symmetric(horizontal: 20),
            labelStyle: AppTypography.tab,
            unselectedLabelStyle: AppTypography.tabUnselected,
            tabs: [
              for (final label in labels)
                Tab(
                  height: 48,
                  child: Center(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      softWrap: false,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
