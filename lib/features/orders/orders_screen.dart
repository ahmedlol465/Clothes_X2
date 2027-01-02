import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/format/app_format.dart';
import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../data/app_state.dart';
import '../../l10n/app_localizations.dart';

/// The customer's own orders, newest first.
///
/// The API has returned `GET /shop/orders` since checkout shipped, but nothing
/// in the app ever read it, so a person who paid cash on delivery had no way
/// to find the order again. This is that screen: what was ordered, when, for
/// how much, and where it stands.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<Map<String, dynamic>>? _orders;
  /// True when the last load failed. The sentence shown for it is built at
  /// render time so it follows the app's language.
  bool _failed = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final res = await AppState.instance.api.shopOrders();
      final rows = (res['orders'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _orders = [
          for (final row in rows)
            if (row is Map) Map<String, dynamic>.from(row),
        ];
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    return SwScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwAppBar(
            title: AppLocalizations.of(context).ordersTitle,
            onBack: () => Navigator.of(context).maybePop(),
            trailing: IconButton(
              onPressed: _loading ? null : _load,
              icon: const SwIconView(SwIcon.refresh, size: 20),
              tooltip: AppLocalizations.of(context).refresh,
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: AppColors.primary,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Insets.gutter,
                  Insets.md,
                  Insets.gutter,
                  Insets.xxl,
                ),
                children: [
                  if (_failed)
                    _ErrorRow(
                      message: AppLocalizations.of(context).ordersLoadFailed,
                      onRetry: _load,
                    ),
                  if (orders == null && !_failed)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: Insets.xxl),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (orders != null && orders.isEmpty)
                    const _EmptyOrders(),
                  for (final order in orders ?? const <Map<String, dynamic>>[])
                    Padding(
                      padding: const EdgeInsets.only(bottom: Insets.md),
                      child: _OrderCard(order: order),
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

class _EmptyOrders extends StatelessWidget {
  const _EmptyOrders();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Insets.xxl),
      child: Column(
        children: [
          const SwIconView(SwIcon.box, size: 44, color: AppColors.textTertiary),
          const SizedBox(height: Insets.md),
          Text('No orders yet', style: AppText.h4),
          const SizedBox(height: Insets.xs),
          Text(
            AppLocalizations.of(context).ordersEmpty,
            style: AppText.caption,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ErrorRow extends StatelessWidget {
  const _ErrorRow({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Row(
        children: [
          Expanded(child: Text(message, style: AppText.caption)),
          TextButton(
              onPressed: onRetry,
              child: Text(AppLocalizations.of(context).tryAgain)),
        ],
      ),
    );
  }
}

/// One order, collapsed to the facts a person needs at a glance, opening to
/// the pieces that were in it.
class _OrderCard extends StatefulWidget {
  const _OrderCard({required this.order});

  final Map<String, dynamic> order;

  @override
  State<_OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<_OrderCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final number = '${order['orderNumber'] ?? order['id'] ?? ''}';
    final currency = '${order['currency'] ?? ''}'.trim();
    final items = (order['items'] as List?) ?? const [];
    final status = '${order['status'] ?? 'new'}';
    final placed = DateTime.tryParse('${order['createdAt'] ?? ''}');
    final locale = Localizations.localeOf(context).toString();
    final date = placed == null
        ? ''
        : DateFormat.yMMMd(locale).add_jm().format(placed.toLocal());
    return GestureDetector(
      onTap: () => setState(() => _open = !_open),
      child: Container(
        padding: const EdgeInsets.all(Insets.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: Radii.cardRadius,
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    number.isEmpty
                        ? AppLocalizations.of(context).orderFallback
                        : number,
                    style: AppText.bodyStrong,
                  ),
                ),
                _StatusPill(status: status),
                const SizedBox(width: Insets.xs),
                SwIconView(
                  _open ? SwIcon.chevronDown : SwIcon.chevronRight,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
              ],
            ),
            const SizedBox(height: Insets.xs),
            Text(
              [
                if (date.isNotEmpty) date,
                '${items.length} ${items.length == 1 ? 'item' : 'items'}',
                AppFormat.money(order['total'], currency: currency),
              ].join(' • '),
              style: AppText.caption,
            ),
            if (_open) ...[
              const SizedBox(height: Insets.md),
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
                                  AppLocalizations.of(context)
                                        .qtyLabel('${item['qty'] ?? 1}'),
                                  if ('${item['size'] ?? ''}'.trim().isNotEmpty)
                                    AppLocalizations.of(context)
                                        .sizeShort('${item['size']}'),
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
                  Text('Total', style: AppText.bodyStrong),
                  Text(
                    AppFormat.money(order['total'], currency: currency),
                    style: AppText.bodyStrong,
                  ),
                ],
              ),
              const SizedBox(height: Insets.xs),
              Text(
                '${order['paymentMethod'] ?? 'cod'}'.toLowerCase() == 'cod'
                    ? AppLocalizations.of(context).cashOnDelivery
                    : AppLocalizations.of(context).paidOnline,
                style: AppText.caption,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final key = status.toLowerCase();
    final color = switch (key) {
      'delivered' => const Color(0xFF2E7D4F),
      'cancelled' => AppColors.textTertiary,
      'shipped' => const Color(0xFF8A6D1F),
      'confirmed' => AppColors.primary,
      _ => AppColors.primary,
    };
    final l10n = AppLocalizations.of(context);
    final label = switch (key) {
      'new' => l10n.statusNew,
      'confirmed' => l10n.statusConfirmed,
      'shipped' => l10n.statusShipped,
      'delivered' => l10n.statusDelivered,
      'cancelled' => l10n.statusCancelled,
      _ => key.isEmpty
          ? l10n.statusNew
          : '${key[0].toUpperCase()}${key.substring(1)}',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: Radii.pillRadius,
      ),
      child: Text(
        label,
        style: AppText.caption.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
