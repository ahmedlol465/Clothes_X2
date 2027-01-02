import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

import '../../core/format/app_format.dart';
import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import 'orders_screen.dart';

/// What the person sees the second an order exists.
///
/// The order number is the thing they read out loud - to the courier, to the
/// store, to whoever asks - so it is the largest thing on the screen instead
/// of a caption under a toast. Everything else answers "what did I order, what
/// does it cost, how do I pay, what happens now".
class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order, this.note});

  final Map<String, dynamic> order;

  /// Set when an online payment step needs a word of its own (the provider
  /// page opened, or it could not). Null for a plain cash-on-delivery order.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final number = '${order['orderNumber'] ?? order['id'] ?? ''}';
    final currency = '${order['currency'] ?? ''}'.trim();
    final items = (order['items'] as List?) ?? const [];
    final isCod = '${order['paymentMethod'] ?? 'cod'}'.toLowerCase() == 'cod';
    return SwScreen(
      scroll: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwAppBar(
            title: AppLocalizations.of(context).orderConfirmedTitle,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(height: Insets.lg),
          Center(
            child: Column(
              children: [
                const SwIconBadge(icon: SwIcon.check, size: 56, iconSize: 26),
                const SizedBox(height: Insets.md),
                Text('Order placed', style: AppText.h3),
                const SizedBox(height: Insets.xs),
                Text(
                  AppLocalizations.of(context).keepOrderNumber,
                  style: AppText.caption,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: Insets.lg),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: Insets.md,
              vertical: Insets.md,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: Radii.cardRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Text('ORDER NUMBER', style: AppText.overline),
                const SizedBox(height: Insets.xs),
                SelectableText(
                  number.isEmpty ? '-' : number,
                  textAlign: TextAlign.center,
                  style: AppText.h2.copyWith(
                    letterSpacing: 1.2,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Insets.lg),
          Text('WHAT YOU ORDERED', style: AppText.overline),
          const SizedBox(height: Insets.sm),
          for (final item in items)
            if (item is Map)
              Padding(
                padding: const EdgeInsets.only(bottom: Insets.sm),
                child: Row(
                  children: [
                    SwProductImage(
                      image: '${item['imageUrl'] ?? ''}',
                      height: 44,
                      width: 44,
                      radius: Radii.sm,
                    ),
                    const SizedBox(width: Insets.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${item['name'] ?? ''}',
                              style: AppText.bodyStrong),
                          Text(
                            [
                              AppLocalizations.of(context).qtyLabel('${item['qty'] ?? 1}'),
                              if ('${item['size'] ?? ''}'.trim().isNotEmpty)
                                AppLocalizations.of(context).sizeShort('${item['size']}'),
                            ].join(' • '),
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      AppFormat.money(
                        item['price'],
                        currency: '${item['currency'] ?? currency}',
                      ),
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
          const Divider(height: Insets.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total', style: AppText.h4),
              Text(
                AppFormat.money(order['total'], currency: currency),
                style: AppText.h4,
              ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(Insets.md),
            decoration: BoxDecoration(
              color: AppColors.tint,
              borderRadius: Radii.cardRadius,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SwIconView(SwIcon.bag, size: 18),
                    const SizedBox(width: Insets.xs),
                    Text(
                      isCod
                          ? AppLocalizations.of(context).cashOnDelivery
                          : AppLocalizations.of(context).paidOnline,
                      style: AppText.bodyStrong,
                    ),
                  ],
                ),
                const SizedBox(height: Insets.xs),
                Text(
                  isCod
                      ? AppLocalizations.of(context).codNoteLong
                      : AppLocalizations.of(context).paidNote,
                  style: AppText.caption,
                ),
                const SizedBox(height: Insets.sm),
                Text(
                  AppLocalizations.of(context).storeWillCall,
                  style: AppText.caption,
                ),
                if (note != null) ...[
                  const SizedBox(height: Insets.xs),
                  Text(note!, style: AppText.caption),
                ],
              ],
            ),
          ),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const OrdersScreen()),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Sizes.buttonHeight),
              textStyle: AppText.button,
              shape: const RoundedRectangleBorder(
                borderRadius: Radii.pillRadius,
              ),
            ),
            child: Text(AppLocalizations.of(context).viewMyOrders),
          ),
          const SizedBox(height: Insets.sm),
          OutlinedButton(
            onPressed: () => Navigator.of(context).maybePop(),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(Sizes.buttonHeight),
              textStyle: AppText.button,
              shape: const RoundedRectangleBorder(
                borderRadius: Radii.pillRadius,
              ),
            ),
            child: Text(AppLocalizations.of(context).done),
          ),
          const SizedBox(height: Insets.xxl),
        ],
      ),
    );
  }
}
