import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Soft aurora glow (pink, violet, amber) painted once behind every screen.
class AuroraBackdrop extends StatelessWidget {
  const AuroraBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: AppColors.base),
        const _Glow(alignment: Alignment(-1.1, -1.1), color: Color(0xFFE9C58F), radius: 0.95, alpha: 0.38),
        const _Glow(alignment: Alignment(1.2, -0.1), color: Color(0xFF4E6AA8), radius: 0.9, alpha: 0.38),
        const _Glow(alignment: Alignment(-1.1, 1.15), color: Color(0xFFF6E3C0), radius: 0.9, alpha: 0.28),
        child,
      ],
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.alignment, required this.color, required this.radius, required this.alpha});

  final Alignment alignment;
  final Color color;
  final double radius;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: alignment,
            radius: radius,
            colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
          ),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
