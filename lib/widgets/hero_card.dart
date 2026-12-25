import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'mini_trend_chart.dart';


class HeroCard extends StatelessWidget {
  final String headline;
  final String subtitle;
  final String tag;

  const HeroCard({
    super.key,
    required this.headline,
    this.subtitle = 'Sign in or create an account to get started.',
    this.tag = 'Student Career RoadMap',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.heroTop, AppColors.heroBottom],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(tag, style: AppText.label),
            ],
          ),
          const SizedBox(height: 16),
          Text(headline, style: AppText.headline),
          const SizedBox(height: 12),
          Text(subtitle, style: AppText.body),
          const SizedBox(height: 20),
          const MiniTrendChart(),
        ],
      ),
    );
  }
}
