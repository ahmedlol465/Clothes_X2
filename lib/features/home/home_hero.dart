import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/api/api_config.dart';
import '../../core/api/smartwardrobe_api.dart';
import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../stylist/outfit_fan.dart';

/// Home header + glass panel with today's 5-piece look (matches the Aurora mockup).
class HomeRise extends StatelessWidget {
  const HomeRise({required this.delay, required this.child});

  final int delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 600 + delay),
      curve: Interval(delay / (600 + delay), 1, curve: Curves.easeOutCubic),
      builder: (context, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 26 * (1 - t)), child: c),
      ),
      child: child,
    );
  }
}

/// Bottom sheet that renders today's look on a person via the backend's
/// AI try-on (`GET /tryon/daily`). The server itself falls back to the
/// flat-lay collage when the AI path is not configured, so bytes always
/// come back; a null result means the request itself failed.
class ModelRenderSheet extends StatefulWidget {
  const ModelRenderSheet({super.key, required this.api});

  final SmartWardrobeApi api;

  @override
  State<ModelRenderSheet> createState() => _ModelRenderSheetState();
}

class _ModelRenderSheetState extends State<ModelRenderSheet> {
  late Future<Uint8List?> _future = _load();

  /// Never leaves the sheet on a spinner: the request has its own timeout, and
  /// anything that still has not answered by then becomes a real message.
  Future<Uint8List?> _load() => widget.api
      .dailyTryOnBytes()
      .timeout(
        ApiConfig.tryOnTimeout + const Duration(seconds: 5),
        onTimeout: () => null,
      )
      .catchError((_) => null);

  void _retry() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x38FFFFFF)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                SwIconView(SwIcon.sparkle, size: 18, color: AppColors.primaryLight),
                const SizedBox(width: 8),
                Expanded(child: Text('Your look on a model', style: AppText.h4)),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.close, size: 20, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.62,
              ),
              child: FutureBuilder<Uint8List?>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return SizedBox(
                      height: 280,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: 14),
                            Text(
                              'Dressing the model. A new render takes up to a '
                              'minute; a look that was already rendered comes '
                              'back at once.',
                              textAlign: TextAlign.center,
                              style: AppText.caption,
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final bytes = snap.data;
                  if (bytes == null) {
                    return SizedBox(
                      height: 220,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('The model render did not come back.',
                                style: AppText.bodyStrong),
                            const SizedBox(height: 6),
                            Text(
                              'The server may be busy or the image model may be '
                              'rate limited. The flat-lay look on Home is '
                              'unaffected.',
                              textAlign: TextAlign.center,
                              style: AppText.caption,
                            ),
                            const SizedBox(height: 14),
                            GestureDetector(
                              onTap: _retry,
                              child: Container(
                                height: 40,
                                padding: const EdgeInsets.symmetric(horizontal: 22),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  gradient: AppColors.brand,
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: Text('Try again',
                                    style: AppText.button.copyWith(color: AppColors.onPrimary)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.memory(bytes, fit: BoxFit.contain),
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

class HomeHero extends StatelessWidget {
  const HomeHero({
    required this.name,
    required this.look,
    required this.weatherLine,
    this.onRetryWeather,
    required this.onAvatar,
    required this.onWear,
    required this.onMore,
    required this.onModel,
    this.onNotifications,
    this.unreadUpdates = 0,
  });

  final String name;
  final FanLook look;
  /// Live conditions line. Null means the weather call failed, and the hero
  /// says so instead of inventing a temperature.
  final String? weatherLine;

  /// Tap target for the failed-weather line; null disables the tap.
  final VoidCallback? onRetryWeather;
  final VoidCallback onAvatar;
  final VoidCallback onWear;
  final VoidCallback onMore;
  final VoidCallback onModel;

  /// Opens the order-updates list. Null hides the control entirely.
  final VoidCallback? onNotifications;

  /// How many order updates the person has not opened yet.
  final int unreadUpdates;

  static String _greet() {
    final h = DateTime.now().hour;
    if (h < 5) return 'GOOD NIGHT';
    if (h < 12) return 'GOOD MORNING';
    if (h < 18) return 'GOOD AFTERNOON';
    return 'GOOD EVENING';
  }

  @override
  Widget build(BuildContext context) {
    final first = name.trim().isEmpty ? 'THERE' : name.trim().split(' ').first.toUpperCase();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HomeRise(
            delay: 0,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text('${_greet()}, $first',
                      style: AppText.overline.copyWith(color: AppColors.textSecondary, letterSpacing: 2.4)),
                ),
                if (onNotifications != null) ...[
                  GestureDetector(
                    onTap: onNotifications,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0x1FFFFFFF),
                          ),
                          child: const SwIconView(SwIcon.box, size: 19),
                        ),
                        if (unreadUpdates > 0)
                          PositionedDirectional(
                            top: -2,
                            end: -2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              constraints: const BoxConstraints(minWidth: 16),
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                unreadUpdates > 9 ? '9+' : '$unreadUpdates',
                                style: AppText.caption.copyWith(
                                  fontSize: 10,
                                  height: 1.1,
                                  color: AppColors.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                GestureDetector(
                  onTap: onAvatar,
                  child: Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [Color(0xFFF6E3C0), Color(0xFFF0D3A5)]),
                    ),
                    child: Text(first.isEmpty ? 'K' : first[0],
                        style: AppText.button.copyWith(color: AppColors.onPrimary)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          HomeRise(
            delay: 80,
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Your look\ntonight '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: SwIconView(SwIcon.sparkle, size: 30, color: AppColors.primaryLight),
                ),
              ]),
              style: AppText.h1.copyWith(fontSize: 44, height: 1.0, letterSpacing: -1.6),
            ),
          ),
          const SizedBox(height: 18),
          HomeRise(
            delay: 160,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(36),
                color: const Color(0x17FFFFFF),
                border: Border.all(color: const Color(0x38FFFFFF)),
                boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 34, offset: Offset(0, 18))],
              ),
              child: Stack(
                children: [
                  SizedBox(
                    height: 300,
                    child: OutfitMosaic(pieces: look.pieces, radius: 24, gap: 8),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: onModel,
                      child: Container(
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          color: const Color(0xB30E1422),
                          border: Border.all(color: const Color(0x38FFFFFF)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SwIconView(SwIcon.sparkle, size: 15, color: AppColors.primaryLight),
                            const SizedBox(width: 6),
                            Text('On a model',
                                style: AppText.labelStrong.copyWith(color: AppColors.primaryLight)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          HomeRise(
            delay: 240,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                color: const Color(0x17FFFFFF),
                border: Border.all(color: const Color(0x38FFFFFF)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // An empty wardrobe has no look to score: saying
                        // "0% match" next to a blank frame reads like the app
                        // failed, so the card says what is actually missing.
                        Text(
                          look.pieces.isEmpty
                              ? 'No look yet - add a piece'
                              : '${look.match}% match',
                          style: AppText.bodyStrong,
                        ),
                        GestureDetector(
                          onTap: weatherLine == null ? onRetryWeather : null,
                          child: Text(
                            weatherLine ?? 'Weather unavailable - tap to retry',
                            style: AppText.caption.copyWith(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: onMore,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 12),
                      child: Text('More', style: AppText.labelStrong.copyWith(color: AppColors.primaryLight)),
                    ),
                  ),
                  GestureDetector(
                    // Nothing to wear yet: the button would open an empty
                    // Perfect Match screen.
                    onTap: look.pieces.isEmpty ? null : onWear,
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: look.pieces.isEmpty ? null : AppColors.brand,
                        color: look.pieces.isEmpty ? const Color(0x1FFFFFFF) : null,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Text(
                        'Wear this',
                        style: AppText.button.copyWith(
                          color: look.pieces.isEmpty ? AppColors.textTertiary : AppColors.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
