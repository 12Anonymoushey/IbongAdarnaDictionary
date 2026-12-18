import 'package:flutter/material.dart';

import '../app/themes/app_colors.dart';
import 'frosted_glass.dart';

class ChapterSectionHeaderDelegate extends SliverPersistentHeaderDelegate {
  const ChapterSectionHeaderDelegate({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  double get minExtent => 58;

  @override
  double get maxExtent => 90;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final subtitleVisibility = (1 - shrinkOffset / (maxExtent - minExtent))
        .clamp(0.0, 1.0);
    return FrostedGoldSurface(
      borderRadius: BorderRadius.zero,
      child: SizedBox.expand(
        child: Material(
          color: Colors.transparent,
          elevation: overlapsContent ? 2 : 0,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.sapphire,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                ClipRect(
                  child: Align(
                    alignment: Alignment.topLeft,
                    heightFactor: subtitleVisibility,
                    child: Opacity(
                      opacity: subtitleVisibility,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant ChapterSectionHeaderDelegate oldDelegate) =>
      title != oldDelegate.title || subtitle != oldDelegate.subtitle;
}
