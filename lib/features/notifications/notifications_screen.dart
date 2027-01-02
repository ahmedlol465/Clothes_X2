import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'package:intl/intl.dart';

import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../data/app_state.dart';
import '../orders/orders_screen.dart';

/// Order status updates for the customer.
///
/// The app has no push channel, so this is the honest in-app version: it
/// compares the statuses the server reports with the last ones the person
/// looked at, and lists the ones that moved. Opening the screen marks them
/// read, which is also what clears the badge on Home.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final controller = AppState.instance.notificationsController;
      await controller.refresh();
      if (!mounted) return;
      await controller.markSeen();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppState.instance.notificationsController;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final updates = controller.updates;
        final locale = Localizations.localeOf(context).toString();
        return SwScreen(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwAppBar(
                title: AppLocalizations.of(context).updatesTitle,
                onBack: () => Navigator.of(context).maybePop(),
                trailing: IconButton(
                  onPressed: controller.loading ? null : controller.refresh,
                  icon: const SwIconView(SwIcon.refresh, size: 20),
                  tooltip: AppLocalizations.of(context).refresh,
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Insets.gutter,
                    Insets.md,
                    Insets.gutter,
                    Insets.xxl,
                  ),
                  children: [
                    if (controller.loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: Insets.xxl),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (updates.isEmpty) ...[
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(vertical: Insets.xxl),
                        child: Column(
                          children: [
                            const SwIconView(
                              SwIcon.circleInfo,
                              size: 44,
                              color: AppColors.textTertiary,
                            ),
                            const SizedBox(height: Insets.md),
                            Text(AppLocalizations.of(context).nothingNew,
                            style: const TextStyle(fontSize: 16)),
                          ],
                        ),
                      ),
                      Text(
                        AppLocalizations.of(context).updatesEmptyBody,
                        style: AppText.caption,
                        textAlign: TextAlign.center,
                      ),
                    ] else
                      for (final update in updates)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Insets.sm),
                          child: GestureDetector(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const OrdersScreen(),
                              ),
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(Insets.md),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: Radii.cardRadius,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: SwIconView(SwIcon.box, size: 18),
                                  ),
                                  const SizedBox(width: Insets.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(update.title,
                                            style: AppText.bodyStrong),
                                        const SizedBox(height: 2),
                                        Text(update.body,
                                            style: AppText.caption),
                                        if (update.at != null) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            DateFormat.yMMMd(locale)
                                                .add_jm()
                                                .format(update.at!.toLocal()),
                                            style: AppText.caption.copyWith(
                                              color: AppColors.textTertiary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SwIconView(
                                    SwIcon.chevronRight,
                                    size: 18,
                                    color: AppColors.textTertiary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
