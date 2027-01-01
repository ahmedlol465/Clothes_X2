import 'package:flutter/widgets.dart';

/// Colour tokens extracted directly from the Figma design.
abstract final class AppColors {
  /// Page / scaffold background - warm off white.
  static const Color background = Color(0x00000000);

  /// Card and sheet surface.
  static const Color surface = Color(0xFF0E1422);

  /// Brand purple - primary actions, active states.
  static const Color primary = Color(0xFFE9C58F);

  /// Mid purple used in charts and gradients.
  static const Color primaryMid = Color(0xFFF0D3A5);

  /// Light purple used for the lightest chart segments.
  static const Color primaryLight = Color(0xFFF6E3C0);

  /// Warm neutral grey used for the "Sporty" data segment.
  static const Color neutral = Color(0xFF9AA6BA);

  /// Headline and title copy.
  static const Color textPrimary = Color(0xFFF7F3EC);

  /// Supporting copy, labels, subtitles.
  static const Color textSecondary = Color(0xFFAAB4C6);

  /// Faint copy: placeholders, captions, disabled labels.
  static const Color textTertiary = Color(0xFF7C879B);

  /// Hairline borders around cards and fields.
  static const Color border = Color(0xFF212C44);

  /// Tinted purple panel used for hints and "why recommended" blocks.
  static const Color tint = Color(0xFF161E30);

  /// Pressed / hover state for primary surfaces.
  static const Color primaryPressed = Color(0xFFD8B279);

  /// Soft purple wash behind small icons.
  static const Color iconTint = Color(0xFF161E30);

  /// Warm accent used by the weather pill on Home.
  static const Color sun = Color(0xFFF6E3C0);

  /// Warm accent used by the travel forecast banner.
  static const Color travelTint = Color(0xFF2A2A2E);

  /// Destructive / warning surface.
  static const Color dangerSurface = Color(0xFF3A1620);

  /// Destructive / warning border.
  static const Color dangerBorder = Color(0xFF7A2E3A);

  /// Destructive / warning text.
  static const Color danger = Color(0xFFFF6B7A);

  /// Muted green used by "packed" checkmarks.
  static const Color success = Color(0xFF5BD68C);

  /// Translucent white used for scrims over imagery.
  static const Color scrim = Color(0x99140616);

  /// Solid page base behind the aurora glow.
  static const Color base = Color(0xFF070A12);

  /// Text colour used on top of the pink/orange gradient.
  static const Color onPrimary = Color(0xFF21190C);

  /// Brand gradient (buttons, active tab, highlights).
  static const LinearGradient brand = LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: [Color(0xFFE9C58F), Color(0xFFF6E3C0)],
  );
}
