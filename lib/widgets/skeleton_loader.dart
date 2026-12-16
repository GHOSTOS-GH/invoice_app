// lib/widgets/skeleton_loader.dart
// Squelettes de chargement aux couleurs du thème (clair et sombre).

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'motion/motion.dart';

class SkeletonLoader extends StatelessWidget {
  final double width;
  final double height;
  final double radius;
  const SkeletonLoader({
    super.key,
    this.width = double.infinity,
    this.height = 20,
    this.radius = 8,
  });

  @override
  Widget build(BuildContext context) =>
      ShimmerBox(width: width, height: height, radius: radius);
}

class SkeletonList extends StatelessWidget {
  final int itemCount;
  const SkeletonList({super.key, this.itemCount = 5});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (_, __) => const _SkeletonCard(),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.of(context).border),
      ),
      child: const Row(
        children: [
          SkeletonLoader(width: 48, height: 48, radius: 24),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLoader(width: 120, height: 16, radius: 8),
                SizedBox(height: AppSpacing.sm),
                SkeletonLoader(width: 80, height: 12, radius: 8),
                SizedBox(height: AppSpacing.sm),
                SkeletonLoader(width: 100, height: 12, radius: 8),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SkeletonLoader(width: 72, height: 18, radius: 8),
              SizedBox(height: AppSpacing.sm),
              SkeletonLoader(width: 56, height: 12, radius: 8),
            ],
          ),
        ],
      ),
    );
  }
}
