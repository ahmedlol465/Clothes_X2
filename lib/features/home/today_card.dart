import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../stylist/outfit_fan.dart';

/// Home hero: today's outfit with all pieces visible, one tap to wear it.
class TodayLookCard extends StatelessWidget {
  const TodayLookCard({
    super.key,
    required this.look,
    required this.weatherLine,
    required this.onWear,
    required this.onMore,
  });

  final FanLook look;
  final String weatherLine;
  final VoidCallback onWear;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 28 * (1 - t)), child: child),
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: const Color(0x17FFFFFF),
          border: Border.all(color: const Color(0x38FFFFFF)),
          boxShadow: const [
            BoxShadow(color: Color(0x59000000), blurRadius: 30, offset: Offset(0, 16)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('TODAY', style: AppText.overline.copyWith(color: AppColors.primaryLight)),
                const Spacer(),
                Text(weatherLine, style: AppText.caption),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(child: Text(look.name, style: AppText.h3)),
                Text('${look.match}%', style: AppText.h4.copyWith(color: AppColors.primaryLight)),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(height: 210, child: OutfitMosaic(pieces: look.pieces, radius: 16, gap: 7)),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: onWear,
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: AppColors.brand,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text('Wear it', style: AppText.button.copyWith(color: AppColors.onPrimary)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: onMore,
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: AppColors.primaryLight),
                    ),
                    child: Text('More looks', style: AppText.button.copyWith(color: AppColors.primaryLight)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
