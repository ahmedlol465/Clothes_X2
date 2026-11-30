import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../data/app_state.dart';

/// Admin only: every order, and which source store each product comes from.
///
/// Two tabs: "Orders" (filter by status, move an order forward) and
/// "Buy list" (open orders grouped by store: what to buy, store cost,
/// customer total, margin). All numbers come from `/admin/orders*`.
class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  static const _statuses = ['', 'new', 'confirmed', 'shipped', 'delivered', 'cancelled'];
  static const _next = {
    'new': ['confirmed', 'cancelled'],
    'confirmed': ['shipped', 'cancelled'],
    'shipped': ['delivered'],
  };

  final _api = AppState.instance.api;
  String _tab = 'orders'; // orders | buy | customers
  bool _loading = true;
  String? _error;
  String _status = '';
  Map<String, dynamic> _stats = {};
  List<dynamic> _orders = [];
  List<dynamic> _stores = [];
  List<dynamic> _customers = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stats = await _api.adminOrderStats();
      final orders = await _api.adminOrders(status: _status);
      final buy = await _api.adminBuyList();
      final crm = await _api.adminCustomers();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _orders = (orders['orders'] as List?) ?? [];
        _stores = (buy['stores'] as List?) ?? [];
        _customers = (crm['customers'] as List?) ?? [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load orders. Admin account and backend running?';
      });
    }
  }

  Future<void> _move(String id, String status) async {
    try {
      await _api.adminSetOrderStatus(id, status);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not change the status.')),
        );
      }
    }
    await _load();
  }

  String _money(dynamic v, [dynamic cur]) =>
      '${(v is num ? v : num.tryParse('$v') ?? 0).toStringAsFixed(2)} ${cur ?? ''}'.trim();

  @override
  Widget build(BuildContext context) {
    final byStatus = (_stats['byStatus'] as Map?) ?? {};
    return SwScreen(
      child: Column(
        children: [
          const SwAppBar(title: 'Orders'),
          if (!_loading && _error == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
              child: Row(
                children: [
                  _stat('Orders', '${_stats['orders'] ?? 0}'),
                  _stat('New', '${byStatus['new'] ?? 0}'),
                  _stat('Revenue', _money(_stats['revenue'])),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(Insets.lg),
            child: Row(
              children: [
                SwChip(label: 'Orders', selected: _tab == 'orders', onTap: () => setState(() => _tab = 'orders')),
                const SizedBox(width: Insets.sm),
                SwChip(label: 'Buy list', selected: _tab == 'buy', onTap: () => setState(() => _tab = 'buy')),
                const SizedBox(width: Insets.sm),
                SwChip(label: 'Customers', selected: _tab == 'customers', onTap: () => setState(() => _tab = 'customers')),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text(_error!, style: AppText.body))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: _tab == 'buy'
                            ? _buyList()
                            : _tab == 'customers'
                                ? _customerList()
                                : _orderList(),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
        child: SwCard(
          padding: const EdgeInsets.all(Insets.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.caption),
              Text(value, style: AppText.h4),
            ],
          ),
        ),
      );

  Widget _orderList() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final s in _statuses)
                Padding(
                  padding: const EdgeInsets.only(right: Insets.sm),
                  child: SwChip(
                    label: s.isEmpty ? 'All' : s,
                    selected: _status == s,
                    dense: true,
                    onTap: () {
                      _status = s;
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        if (_orders.isEmpty) Text('No orders yet.', style: AppText.body),
        for (final o in _orders) _orderCard(Map<String, dynamic>.from(o as Map)),
      ],
    );
  }

  Widget _orderCard(Map<String, dynamic> o) {
    final contact = (o['contact'] as Map?) ?? {};
    final items = (o['items'] as List?) ?? [];
    final moves = _next['${o['status']}'] ?? const <String>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: SwCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('${o['orderNumber'] ?? o['id']}', style: AppText.bodyStrong)),
                SwChip(label: '${o['status']}', dense: true, selected: true),
              ],
            ),
            const SizedBox(height: Insets.xs),
            Text('${contact['name'] ?? ''} - ${contact['phone'] ?? ''}', style: AppText.body),
            Text('${contact['address'] ?? ''}', style: AppText.caption),
            const Divider(),
            for (final l in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '${(l as Map)['qty']}x ${l['name']}  |  from: ${l['store'] ?? 'unknown'}  |  store ${_money(l['storePrice'])} -> ${_money(l['price'])}',
                  style: AppText.caption,
                ),
              ),
            const SizedBox(height: Insets.xs),
            Text('Total ${_money(o['total'], o['currency'])}  (${o['paymentMethod']}, ${o['paymentStatus']})',
                style: AppText.bodyStrong),
            if (moves.isNotEmpty) ...[
              const SizedBox(height: Insets.sm),
              Wrap(
                spacing: Insets.sm,
                children: [
                  for (final m in moves)
                    SwChip(
                      label: m == 'cancelled' ? 'Cancel' : 'Mark $m',
                      dense: true,
                      tone: SwChipTone.neutral,
                      onTap: () => _move('${o['id']}', m),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _customerList() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
      children: [
        if (_customers.isEmpty) Text('No customers yet.', style: AppText.body),
        for (final c in _customers) _customerCard(Map<String, dynamic>.from(c as Map)),
      ],
    );
  }

  Widget _customerCard(Map<String, dynamic> c) {
    final stores = ((c['stores'] as List?) ?? []).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: SwCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('${c['name'] ?? '-'}', style: AppText.bodyStrong)),
                if (c['lastStatus'] != null)
                  SwChip(label: '${c['lastStatus']}', dense: true, selected: true),
              ],
            ),
            const SizedBox(height: Insets.xs),
            Text('${c['phone'] ?? '-'}  |  ${c['city'] ?? '-'}', style: AppText.body),
            if (c['address'] != null) Text('${c['address']}', style: AppText.caption),
            const Divider(),
            Text(
              '${c['orders']} orders (${c['cancelled']} cancelled)  |  spent ${_money(c['spent'], c['currency'])}',
              style: AppText.caption,
            ),
            if (stores.isNotEmpty) Text('Stores: $stores', style: AppText.caption),
            Text('Last order: ${c['lastOrderNumber'] ?? '-'}', style: AppText.caption),
          ],
        ),
      ),
    );
  }

  Widget _buyList() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
      children: [
        if (_stores.isEmpty) Text('Nothing to buy: no new or confirmed orders.', style: AppText.body),
        for (final s in _stores) _storeCard(Map<String, dynamic>.from(s as Map)),
      ],
    );
  }

  Widget _storeCard(Map<String, dynamic> s) {
    final lines = (s['lines'] as List?) ?? [];
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: SwCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${s['store']}', style: AppText.h4),
            Text(
              'Pay store ${_money(s['storeCost'])}  |  customers ${_money(s['customerTotal'])}  |  margin ${_money(s['margin'])}',
              style: AppText.caption,
            ),
            const Divider(),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '${(l as Map)['qty']}x ${l['name']} (${l['orderNumber']}) ${_money(l['storePrice'])}\n${l['productUrl'] ?? ''}',
                  style: AppText.caption,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
