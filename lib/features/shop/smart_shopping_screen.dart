import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format/app_format.dart';
import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../app.dart' show Routes;
import '../../data/app_state.dart';
import '../orders/order_confirmation_screen.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/locale_controller.dart';
import '../../data/assets.dart';
import '../../data/controllers/cart_controller.dart';
import '../../data/controllers/shop_controller.dart';
import '../../data/models.dart';

/// Frame 22 - gap filling product recommendations.
///
/// Picks load from the backend (`GET /shop/recommended`, gap analysis §8.4)
/// and wishlist taps persist (`POST /shop/wishlist`).
class SmartShoppingScreen extends StatefulWidget {
  const SmartShoppingScreen._(this._shopController);

  factory SmartShoppingScreen({Key? key, ShopController? shopController}) {
    return SmartShoppingScreen._(
      shopController ?? AppState.instance.shopController,
    );
  }

  final ShopController _shopController;

  @override
  State<SmartShoppingScreen> createState() => _SmartShoppingScreenState();
}

class _SmartShoppingScreenState extends State<SmartShoppingScreen> {
  final Set<int> _wishlisted = {};

  @override
  void initState() {
    super.initState();
    widget._shopController.load();
  }

  Future<void> _toggle(int index) async {
    setState(() {
      if (!_wishlisted.remove(index)) _wishlisted.add(index);
    });
    if (_wishlisted.contains(index)) {
      final pick = widget._shopController.picks[index];
      try {
        await widget._shopController.api.addToWishlist({
          if (pick.id != null && pick.id!.isNotEmpty)
            'shoppingItemId': pick.id,
          'name': pick.name,
          'price': double.tryParse(
                pick.price.replaceAll(RegExp(r'[^0-9.]'), ''),
              ) ??
              0,
          'imageUrl': pick.image,
        });
      } catch (_) {
        // Offline: keep the local wishlist state.
      }
    }
  }

  /// Saved-for-later list: everything hearted on this screen, removable.
  void _openWishlist() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) =>
          _WishlistSheet(shopController: widget._shopController),
    );
  }

  /// Cart sheet: quantities, total and the simulated checkout.
  void _openCart() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) =>
          _CartSheet(cart: AppState.instance.cartController),
    );
  }

  /// Product details sheet with sale info, sizes and the Before You Buy
  /// wardrobe-compatibility check.
  void _openProduct(ShoppingPick pick) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _ProductDetailSheet(
        pick: pick,
        shopController: widget._shopController,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget._shopController,
      builder: (context, _) => SwScreen(
        scroll: true,
        padding: const EdgeInsets.only(bottom: Insets.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwAppBar(
              title: 'Smart Shopping',
              subtitle: 'Based on your current wardrobe gaps',
              trailing: Row(
                children: [
                  SwIconButton(
                    icon: SwIconButtonKind.heart,
                    onTap: _openWishlist,
                  ),
                  const SizedBox(width: Insets.sm),
                  ListenableBuilder(
                    listenable: AppState.instance.cartController,
                    builder: (context, _) {
                      final count = AppState.instance.cartController.count;
                      return SwIconButton(
                        icon: SwIconButtonKind.bag,
                        badge: count > 0 ? '$count' : null,
                        onTap: _openCart,
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: Insets.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
              child: SwCard(
                onTap: () => Navigator.of(context).pushNamed(Routes.outfitStudio),
                child: Row(
                  children: [
                    const SwIconView(SwIcon.bag, size: 22, color: AppColors.primary),
                    const SizedBox(width: Insets.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Avatar Stylist', style: AppText.bodyStrong),
                          Text(
                            'Build a full outfit on the mannequin from real store pieces',
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                    const SwIconView(SwIcon.chevronRight, size: 18, color: AppColors.textTertiary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Insets.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
              child: _BudgetBuilderCard(shopController: widget._shopController),
            ),
            const SizedBox(height: Insets.xl),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
              child: Column(
                children: [
                  for (var i = 0; i < widget._shopController.picks.length; i++) ...[
                    _PickCard(
                      pick: widget._shopController.picks[i],
                      wishlisted: _wishlisted.contains(i),
                      onToggle: () => _toggle(i),
                      onView: () => _openProduct(
                        widget._shopController.picks[i],
                      ),
                    ),
                    const SizedBox(height: Insets.lg),
                  ],
                ],
              ),
            ),
            const SizedBox(height: Insets.xl),
            _CatalogSection(
              shopController: widget._shopController,
              onOpenProduct: _openProduct,
            ),
          ],
        ),
      ),
    );
  }
}

class _PickCard extends StatelessWidget {
  const _PickCard({
    required this.pick,
    required this.wishlisted,
    required this.onToggle,
    required this.onView,
  });

  final ShoppingPick pick;
  final bool wishlisted;
  final VoidCallback onToggle;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    return SwCard(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: SwProductImage(image: pick.image, radius: Radii.sm),
              ),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pick.name, style: AppText.cardTitle),
                    const SizedBox(height: 2),
                    Text(
                      pick.price,
                      style: AppText.bodyStrong.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.all(Insets.xs),
                  child: SwIconView(
                    wishlisted ? SwIcon.heartFill : SwIcon.heart,
                    size: 19,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          SwBanner(title: 'WHY RECOMMENDED?', message: pick.reason),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: onView,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              textStyle: AppText.button,
              shape: const RoundedRectangleBorder(
                borderRadius: Radii.pillRadius,
              ),
            ),
            child: const Text('View Product'),
          ),
        ],
      ),
    );
  }
}

/// "Set a budget, get an outfit" card. The server picks the best-value
/// in-stock set that fits the budget and scores it with the stylist's
/// compatibility engine (`POST /shop/outfit-builder`).
class _BudgetBuilderCard extends StatefulWidget {
  const _BudgetBuilderCard({required this.shopController});

  final ShopController shopController;

  @override
  State<_BudgetBuilderCard> createState() => _BudgetBuilderCardState();
}

class _BudgetBuilderCardState extends State<_BudgetBuilderCard> {
  final _budget = TextEditingController(text: '6000');
  bool _loading = false;
  Map<String, dynamic>? _result;
  String? _error;

  @override
  void dispose() {
    _budget.dispose();
    super.dispose();
  }

  Future<void> _build() async {
    final budget = double.tryParse(_budget.text.trim()) ?? 0;
    if (budget <= 0) {
      setState(() => _error = 'Enter a budget first.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final res = await widget.shopController.api
          .buildOutfitWithinBudget(budget);
      final data = res['data'] is Map
          ? Map<String, dynamic>.from(res['data'] as Map)
          : res;
      setState(() => _result = data);
    } catch (_) {
      setState(() => _error = 'Could not build an outfit right now.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final items = (result?['items'] as List?) ?? const [];
    final total = result?['total'];
    final currency = '${result?['currency'] ?? 'EGP'}';
    final match = result?['match'];
    final withinBudget = result?['withinBudget'] == true;
    return SwCard(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Radii.sm),
                  child: Image.asset(Img.avatarFittingRoom, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Outfit Budget Builder', style: AppText.cardTitle),
                    const SizedBox(height: 2),
                    Text(
                      'Set a budget, get a full outfit',
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          SwField(
            label: 'Budget (EGP)',
            controller: _budget,
            hint: '6000',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: Insets.md),
          FilledButton(
            onPressed: _loading ? null : _build,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              textStyle: AppText.button,
              shape: const RoundedRectangleBorder(
                borderRadius: Radii.pillRadius,
              ),
            ),
            child: Text(_loading ? 'Building…' : 'Build my outfit'),
          ),
          if (_error != null) ...[
            const SizedBox(height: Insets.md),
            Text(
              _error!,
              style: AppText.caption.copyWith(color: AppColors.danger),
            ),
          ],
          if (result != null) ...[
            const SizedBox(height: Insets.lg),
            if (items.isEmpty)
              Text(
                'No full outfit fits that budget yet. Try a higher budget.',
                style: AppText.caption,
              )
            else ...[
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${(item as Map)['name'] ?? ''}',
                          style: AppText.body,
                        ),
                      ),
                      Text(
                        '${item['price']} $currency',
                        style: AppText.bodyStrong,
                      ),
                    ],
                  ),
                ),
              const Divider(),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      withinBudget ? 'Total' : 'Best partial set',
                      style: AppText.bodyStrong,
                    ),
                  ),
                  Text('$total $currency', style: AppText.bodyStrong),
                ],
              ),
              if (match != null) ...[
                const SizedBox(height: 2),
                Text(
                  'Stylist match: $match%',
                  style: AppText.caption.copyWith(color: AppColors.primary),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

/// Product detail sheet: gallery image, price (with sale strike-through),
/// store metadata, sizes, the recommendation reason, and a Before You Buy
/// check against the user's own wardrobe.
class _ProductDetailSheet extends StatefulWidget {
  const _ProductDetailSheet({required this.pick, required this.shopController});

  final ShoppingPick pick;
  final ShopController shopController;

  @override
  State<_ProductDetailSheet> createState() => _ProductDetailSheetState();
}

class _ProductDetailSheetState extends State<_ProductDetailSheet> {
  bool _checking = false;
  Map<String, dynamic>? _verdict;
  String? _selectedSize;

  Future<void> _beforeYouBuy() async {
    setState(() {
      _checking = true;
      _verdict = null;
    });
    try {
      final res = await widget.shopController.api.beforeYouBuy({
        'productName': widget.pick.name,
        'color': widget.pick.color ?? 'White',
        'category': widget.pick.category ?? 'Tops',
      });
      final data = res['data'] is Map
          ? Map<String, dynamic>.from(res['data'] as Map)
          : res;
      setState(() => _verdict = data);
    } catch (_) {
      setState(() => _verdict = {'verdict': 'Check unavailable right now'});
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pick = widget.pick;
    final verdict = _verdict;
    final bestMatch = verdict?['bestMatch'];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Insets.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: SizedBox(
                width: 140,
                height: 140,
                child: SwProductImage(image: pick.image, radius: Radii.md),
              ),
            ),
            const SizedBox(height: Insets.lg),
            Text(pick.name, style: AppText.h3),
            const SizedBox(height: Insets.sm),
            Row(
              children: [
                Text(
                  pick.price,
                  style: AppText.bodyStrong.copyWith(
                    color: AppColors.primary,
                    fontSize: 16,
                  ),
                ),
                if (pick.originalPrice != null) ...[
                  const SizedBox(width: Insets.sm),
                  Text(
                    pick.originalPrice!,
                    style: AppText.caption.copyWith(
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  const SizedBox(width: Insets.sm),
                  Text(
                    'SALE',
                    style: AppText.overline.copyWith(
                      color: AppColors.danger,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: Insets.sm),
            Text(
              [
                if (pick.store != null) pick.store!,
                if (pick.color != null) pick.color!,
                if (pick.category != null) pick.category!,
                if (!pick.inStock) 'Out of stock',
              ].join(' • '),
              style: AppText.caption,
            ),
            if (pick.sizes.isNotEmpty) ...[
              const SizedBox(height: Insets.md),
              Wrap(
                spacing: Insets.sm,
                runSpacing: Insets.sm,
                children: [
                  for (final size in pick.sizes)
                    SwChip(
                      label: size,
                      selected: _selectedSize == size,
                      tone: SwChipTone.tinted,
                      dense: true,
                      onTap: () => setState(() => _selectedSize = size),
                    ),
                ],
              ),
            ],
            if (pick.reason.isNotEmpty) ...[
              const SizedBox(height: Insets.lg),
              SwBanner(title: 'WHY RECOMMENDED?', message: pick.reason),
            ],
            const SizedBox(height: Insets.lg),
            if (verdict != null) ...[
              SwBanner(
                title: 'BEFORE YOU BUY',
                message:
                    '${verdict['verdict'] ?? ''}'
                    '${bestMatch is Map && bestMatch['with'] != null ? ' — best match: ${bestMatch['with']} (${bestMatch['match']}%)' : ''}',
              ),
              const SizedBox(height: Insets.lg),
            ],
            FilledButton(
              onPressed: _checking ? null : _beforeYouBuy,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                textStyle: AppText.button,
                shape: const RoundedRectangleBorder(
                  borderRadius: Radii.pillRadius,
                ),
              ),
              child: Text(
                _checking ? 'Checking your wardrobe…' : 'Check with my wardrobe',
              ),
            ),
            const SizedBox(height: Insets.sm),
            OutlinedButton(
              onPressed: pick.inStock
                  ? () {
                      if (pick.sizes.isNotEmpty && _selectedSize == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                AppLocalizations.of(context).pickSizeFirst),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                        return;
                      }
                      AppState.instance.cartController
                          .add(pick, size: _selectedSize);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${pick.name} added to your cart'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  : null,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                textStyle: AppText.button,
                shape: const RoundedRectangleBorder(
                  borderRadius: Radii.pillRadius,
                ),
              ),
              child: const Text('Add to cart'),
            ),
            const SizedBox(height: Insets.md),
          ],
        ),
      ),
    );
  }
}

/// The user's saved products (`GET /shop/wishlist`), each removable
/// (`DELETE /shop/wishlist/:id`).
class _WishlistSheet extends StatefulWidget {
  const _WishlistSheet({required this.shopController});

  final ShopController shopController;

  @override
  State<_WishlistSheet> createState() => _WishlistSheetState();
}

class _WishlistSheetState extends State<_WishlistSheet> {
  List<dynamic>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.shopController.api.wishlist();
      if (mounted) setState(() => _items = items);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load your wishlist.');
    }
  }

  Future<void> _remove(String id) async {
    try {
      await widget.shopController.api.removeFromWishlist(id);
    } catch (_) {
      // Keep the UI honest: only drop the row when the server accepted it.
      return;
    }
    if (mounted) {
      setState(() {
        _items = [
          for (final i in _items ?? const []) if ('${(i as Map)['id']}' != id) i,
        ];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Insets.gutter,
          0,
          Insets.gutter,
          Insets.gutter,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Wishlist', style: AppText.h3)),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: Insets.sm),
            if (_error != null)
              Text(_error!, style: AppText.caption)
            else if (items == null)
              const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation(AppColors.primary),
                ),
              )
            else if (items.isEmpty)
              Text(
                'Nothing saved yet. Tap the heart on any product.',
                style: AppText.caption,
              )
            else
              Expanded(
                child: ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: Insets.md),
                  itemBuilder: (context, i) {
                    final item = items[i];
                    return Row(
                    children: [
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: SwProductImage(
                          image:
                              '${(item as Map)['imageUrl'] ?? Img.teeWhite}',
                          radius: Radii.sm,
                        ),
                      ),
                      const SizedBox(width: Insets.md),
                      Expanded(
                        child: Text(
                          '${item['name'] ?? ''}',
                          style: AppText.bodyStrong,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _remove('${item['id']}'),
                        child: const Padding(
                          padding: EdgeInsets.all(Insets.xs),
                          child: SwIconView(
                            SwIcon.close,
                            size: 16,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  );
                  },
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }
}

/// The full store catalog below the personalized picks: category filter
/// chips and a 2-column grid of every in-stock product. Tapping a tile
/// opens the same detail sheet as a pick.
class _CatalogSection extends StatefulWidget {
  const _CatalogSection({
    required this.shopController,
    required this.onOpenProduct,
  });

  final ShopController shopController;
  final void Function(ShoppingPick) onOpenProduct;

  @override
  State<_CatalogSection> createState() => _CatalogSectionState();
}

class _CatalogSectionState extends State<_CatalogSection> {
  static const _categories = [
    'All', 'Tops', 'Bottoms', 'Dresses', 'Shoes', 'Outerwear', 'Accessories',
  ];

  String _category = 'All';
  List<ShoppingPick>? _products;

  @override
  void initState() {
    super.initState();
    _load();
  }

  ShoppingPick _map(Map j) => ShoppingPick(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        price: _formatPrice(j['price'], j['currency']),
        image: '${j['imageUrl'] ?? Img.teeWhite}',
        reason: '${j['reason'] ?? ''}',
        store: j['store'] == null ? null : '${j['store']}',
        color: j['color'] == null ? null : '${j['color']}',
        category: j['category'] == null ? null : '${j['category']}',
        sizes: [for (final v in (j['sizes'] as List? ?? const [])) '$v'],
        originalPrice: j['originalPrice'] == null
            ? null
            : _formatPrice(j['originalPrice'], j['currency']),
        inStock: j['inStock'] != false,
      );

  static String _formatPrice(Object? raw, Object? currency) => AppFormat.money(
        raw,
        currency: currency?.toString(),
        locale: LocaleController.instance.locale?.toLanguageTag(),
      );

  Future<void> _load() async {
    try {
      final rows = await widget.shopController.api.shopProducts(
        category: _category == 'All' ? null : _category,
      );
      if (mounted) {
        setState(() => _products = [for (final r in rows) _map(r as Map)]);
      }
    } catch (_) {
      if (mounted) setState(() => _products = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = _products;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CATALOG', style: AppText.overline),
          const SizedBox(height: Insets.md),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in _categories) ...[
                  SwChip(
                    label: c,
                    selected: _category == c,
                    tone: SwChipTone.tinted,
                    dense: true,
                    onTap: () {
                      setState(() {
                        _category = c;
                        _products = null;
                      });
                      _load();
                    },
                  ),
                  const SizedBox(width: Insets.sm),
                ],
              ],
            ),
          ),
          const SizedBox(height: Insets.lg),
          if (products == null)
            const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation(AppColors.primary),
              ),
            )
          else if (products.isEmpty)
            // Say WHY it is empty and what to do, not just "nothing here":
            // the usual cause is a backend whose demo store was never seeded.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('No products here yet.', style: AppText.bodyStrong),
                  const SizedBox(height: Insets.sm),
                  Text(
                    'The store catalog on your server is empty. Load the demo catalog with `npm run seed` in the backend folder, then reopen this screen.',
                    style: AppText.caption,
                  ),
                ],
              ),
            )
          else
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: Insets.lg,
              crossAxisSpacing: Insets.md,
              childAspectRatio: 0.78,
              children: [
                for (final p in products)
                  GestureDetector(
                    onTap: () => widget.onOpenProduct(p),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SwProductImage(
                            image: p.image,
                            radius: Radii.md,
                          ),
                        ),
                        const SizedBox(height: Insets.sm),
                        Text(
                          p.name,
                          style: AppText.bodyStrong,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          p.price,
                          style: AppText.caption.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Cart sheet: the picks the user added, with quantity steppers, a total
/// and the entry into the checkout.
class _CartSheet extends StatefulWidget {
  const _CartSheet({required this.cart});

  final CartController cart;

  @override
  State<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<_CartSheet> {
  bool _checkingOut = false;
  String? _error;

  Future<void> _checkout() async {
    final profile = AppState.instance.profile;
    final methods = await widget.cart.paymentMethods();
    if (!mounted) return;
    final details = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _CheckoutSheet(initialName: profile?.name, methods: methods),
    );
    if (details == null || !mounted) return;
    setState(() {
      _checkingOut = true;
      _error = null;
    });
    final order = await widget.cart.checkout(
      name: details['name'],
      phone: details['phone'],
      address: details['address'],
      city: details['city'],
    );
    if (!mounted) return;
    final method = details['method'] ?? 'cod';
    String? note;
    if (order != null && method != 'cod') {
      final l10n = AppLocalizations.of(context);
      final url = await widget.cart.payUrl('${order['id']}', method);
      if (!mounted) return;
      if (url != null &&
          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
        note = l10n.payOpened;
      } else {
        note = l10n.payRedirectFailed;
      }
    }
    if (!mounted) return;
    if (order != null) {
      // The order number is what a person reads out loud, so the confirmation
      // is its own screen rather than a line inside the cart sheet.
      setState(() => _checkingOut = false);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OrderConfirmationScreen(order: order, note: note),
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _checkingOut = false;
      _error = widget.cart.lastError ?? AppLocalizations.of(context).checkoutFailed;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: Insets.gutter,
          end: Insets.gutter,
          top: Insets.gutter,
          bottom: MediaQuery.of(context).viewInsets.bottom + Insets.gutter,
        ),
        child: ListenableBuilder(
                listenable: widget.cart,
                builder: (context, _) {
                  final entries = widget.cart.entries;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppLocalizations.of(context).yourCart, style: AppText.h3),
                      const SizedBox(height: Insets.md),
                      if (entries.isEmpty)
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(vertical: Insets.xl),
                          child: Text(
                            AppLocalizations.of(context).cartEmpty,
                            style: AppText.caption,
                          ),
                        )
                      else ...[
                        for (final entry in List.of(entries))
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: Insets.sm),
                            child: Row(
                              children: [
                                SwProductImage(
                                  image: entry.pick.image,
                                  height: 48,
                                  width: 48,
                                  radius: Radii.sm,
                                ),
                                const SizedBox(width: Insets.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(entry.pick.name,
                                          style: AppText.bodyStrong,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                      Text(
                                          entry.size != null
                                              ? '${entry.pick.price} - ${AppLocalizations.of(context).sizeLabel(entry.size!)}'
                                              : entry.pick.price,
                                          style: AppText.caption),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => widget.cart
                                      .setQty(entry, entry.qty - 1),
                                  icon: const Icon(Icons.remove_circle_outline,
                                      size: 20),
                                ),
                                Text('${entry.qty}', style: AppText.bodyStrong),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => widget.cart
                                      .setQty(entry, entry.qty + 1),
                                  icon: const Icon(Icons.add_circle_outline,
                                      size: 20),
                                ),
                              ],
                            ),
                          ),
                        const Divider(),
                        Row(
                          children: [
                            Expanded(
                              child: Text(AppLocalizations.of(context).total, style: AppText.bodyStrong),
                            ),
                            Text(
                              widget.cart.totalText,
                              style: AppText.bodyStrong
                                  .copyWith(color: AppColors.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: Insets.sm),
                        Text(
                          AppLocalizations.of(context).payCod,
                          style: AppText.caption,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: Insets.sm),
                          Text(
                            _error!,
                            style: AppText.caption
                                .copyWith(color: AppColors.danger),
                          ),
                        ],
                        const SizedBox(height: Insets.md),
                        FilledButton(
                          onPressed:
                              _checkingOut || widget.cart.placing ? null : _checkout,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                            textStyle: AppText.button,
                            shape: const RoundedRectangleBorder(
                              borderRadius: Radii.pillRadius,
                            ),
                          ),
                          child: Text(
                            _checkingOut || widget.cart.placing
                                ? AppLocalizations.of(context).placingOrder
                                : AppLocalizations.of(context).checkout,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
      ),
    );
  }
}

/// Checkout details: who and where. Payment is cash on delivery.
class _CheckoutSheet extends StatefulWidget {
  const _CheckoutSheet({this.initialName, this.methods = const ['cod']});

  final String? initialName;
  final List<String> methods;

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName ?? '');
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _city = TextEditingController();
  String? _formError;
  String _method = 'cod';

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _phone, _address, _city]) {
      c.addListener(_revalidate);
    }
  }

  bool get _detailsValid {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    return _name.text.trim().isNotEmpty &&
        digits.length >= 8 &&
        _address.text.trim().isNotEmpty;
  }

  void _revalidate() {
    if (_formError != null && _detailsValid) {
      setState(() => _formError = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: Insets.gutter,
          end: Insets.gutter,
          top: Insets.gutter,
          bottom: MediaQuery.of(context).viewInsets.bottom + Insets.gutter,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).checkout, style: AppText.h3),
            const SizedBox(height: Insets.sm),
            Text(
              AppLocalizations.of(context).codNote,
              style: AppText.caption,
            ),
            const SizedBox(height: Insets.md),
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: AppLocalizations.of(context).fieldName),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: Insets.sm),
            TextField(
              controller: _phone,
              decoration: InputDecoration(labelText: AppLocalizations.of(context).fieldPhone),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: Insets.sm),
            TextField(
              controller: _address,
              decoration: InputDecoration(labelText: AppLocalizations.of(context).fieldAddress),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: Insets.sm),
            TextField(
              controller: _city,
              decoration: InputDecoration(labelText: AppLocalizations.of(context).fieldCity),
              textCapitalization: TextCapitalization.words,
            ),
            if (widget.methods.length > 1) ...[
              const SizedBox(height: Insets.md),
              Text(AppLocalizations.of(context).payMethod, style: AppText.bodyStrong),
              const SizedBox(height: Insets.xs),
              Wrap(
                spacing: Insets.sm,
                children: [
                  for (final m in widget.methods)
                    ChoiceChip(
                      label: Text(m == 'cod'
                          ? AppLocalizations.of(context).payCodOption
                          : m == 'paypal'
                              ? 'PayPal'
                              : m == 'whop'
                                  ? AppLocalizations.of(context).payCardWhop
                                  : m),
                      selected: _method == m,
                      onSelected: (_) => setState(() => _method = m),
                    ),
                ],
              ),
            ],
            if (widget.methods.length > 1) ...[
              const SizedBox(height: Insets.xs),
              Text(AppLocalizations.of(context).payRateNote, style: AppText.caption),
              InkWell(
                onTap: () => launchUrl(Uri.parse('https://www.exchangerate-api.com'),
                    mode: LaunchMode.externalApplication),
                child: Text(
                  'Rates By Exchange Rate API',
                  style: AppText.caption.copyWith(decoration: TextDecoration.underline),
                ),
              ),
            ],
            if (_formError != null) ...[
              const SizedBox(height: Insets.sm),
              Text(_formError!,
                  style: AppText.caption.copyWith(color: AppColors.danger)),
            ],
            const SizedBox(height: Insets.lg),
            FilledButton(
              onPressed: () {
                if (!_detailsValid) {
                  setState(() => _formError =
                      AppLocalizations.of(context).checkoutFormError);
                  return;
                }
                Navigator.of(context).pop({
                  'name': _name.text,
                  'phone': _phone.text,
                  'address': _address.text,
                  'city': _city.text,
                  'method': _method,
                });
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                textStyle: AppText.button,
                shape: const RoundedRectangleBorder(
                  borderRadius: Radii.pillRadius,
                ),
              ),
              child: Text(AppLocalizations.of(context).placeOrder),
            ),
          ],
        ),
      ),
    );
  }
}

/// Confirmation after an order is placed.
port 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format/app_format.dart';
import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../app.dart' show Routes;
import '../../data/app_state.dart';
import '../orders/order_confirmation_screen.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/locale_controller.dart';
import '../../data/assets.dart';
import '../../data/controllers/cart_controller.dart';
import '../../data/controllers/shop_controller.dart';
import '../../data/models.dart';

/// Frame 22 - gap filling product recommendations.
///
/// Picks load from the backend (`GET /shop/recommended`, gap analysis §8.4)
/// and wishlist taps persist (`POST /shop/wishlist`).
class SmartShoppingScreen extends StatefulWidget {
  const SmartShoppingScreen._(this._shopController);

  factory SmartShoppingScreen({Key? key, ShopController? shopController}) {
    return SmartShoppingScreen._(
      shopController ?? AppState.instance.shopController,
    );
  }

  final ShopController _shopController;

  @override
  State<SmartShoppingScreen> createState() => _SmartShoppingScreenState();
}

class _SmartShoppingScreenState extends State<SmartShoppingScreen> {
  final Set<int> _wishlisted = {};

  @override
  void initState() {
    super.initState();
    widget._shopController.load();
  }

  Future<void> _toggle(int index) async {
    setState(() {
      if (!_wishlisted.remove(index)) _wishlisted.add(index);
    });
    if (_wishlisted.contains(index)) {
      final pick = widget._shopController.picks[index];
      try {
        await widget._shopController.api.addToWishlist({
          if (pick.id != null && pick.id!.isNotEmpty)
            'shoppingItemId': pick.id,
          'name': pick.name,
          'price': double.tryParse(
                pick.price.replaceAll(RegExp(r'[^0-9.]'), ''),
              ) ??
              0,
          'imageUrl': pick.image,
        });
      } catch (_) {
        // Offline: keep the local wishlist state.
      }
    }
  }

  /// Saved-for-later list: everything hearted on this screen, removable.
  void _openWishlist() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) =>
          _WishlistSheet(shopController: widget._shopController),
    );
  }

  /// Cart sheet: quantities, total and the simulated checkout.
  void _openCart() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) =>
          _CartSheet(cart: AppState.instance.cartController),
    );
  }

  /// Product details sheet with sale info, sizes and the Before You Buy
  /// wardrobe-compatibility check.
  void _openProduct(ShoppingPick pick) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _ProductDetailSheet(
        pick: pick,
        shopController: widget._shopController,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget._shopController,
      builder: (context, _) => SwScreen(
        scroll: true,
        padding: const EdgeInsets.only(bottom: Insets.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwAppBar(
              title: 'Smart Shopping',
              subtitle: 'Based on your current wardrobe gaps',
              trailing: Row(
                children: [
                  SwIconButton(
                    icon: SwIconButtonKind.heart,
                    onTap: _openWishlist,
                  ),
                  const SizedBox(width: Insets.sm),
                  ListenableBuilder(
                    listenable: AppState.instance.cartController,
                    builder: (context, _) {
                      final count = AppState.instance.cartController.count;
                      return SwIconButton(
                        icon: SwIconButtonKind.bag,
                        badge: count > 0 ? '$count' : null,
                        onTap: _openCart,
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: Insets.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
              child: SwCard(
                onTap: () => Navigator.of(context).pushNamed(Routes.outfitStudio),
                child: Row(
                  children: [
                    const SwIconView(SwIcon.bag, size: 22, color: AppColors.primary),
                    const SizedBox(width: Insets.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Avatar Stylist', style: AppText.bodyStrong),
                          Text(
                            'Build a full outfit on the mannequin from real store pieces',
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                    const SwIconView(SwIcon.chevronRight, size: 18, color: AppColors.textTertiary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Insets.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
              child: _BudgetBuilderCard(shopController: widget._shopController),
            ),
            const SizedBox(height: Insets.xl),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
              child: Column(
                children: [
                  for (var i = 0; i < widget._shopController.picks.length; i++) ...[
                    _PickCard(
                      pick: widget._shopController.picks[i],
                      wishlisted: _wishlisted.contains(i),
                      onToggle: () => _toggle(i),
                      onView: () => _openProduct(
                        widget._shopController.picks[i],
                      ),
                    ),
                    const SizedBox(height: Insets.lg),
                  ],
                ],
              ),
            ),
            const SizedBox(height: Insets.xl),
            _CatalogSection(
              shopController: widget._shopController,
              onOpenProduct: _openProduct,
            ),
          ],
        ),
      ),
    );
  }
}

class _PickCard extends StatelessWidget {
  const _PickCard({
    required this.pick,
    required this.wishlisted,
    required this.onToggle,
    required this.onView,
  });

  final ShoppingPick pick;
  final bool wishlisted;
  final VoidCallback onToggle;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    return SwCard(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: SwProductImage(image: pick.image, radius: Radii.sm),
              ),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pick.name, style: AppText.cardTitle),
                    const SizedBox(height: 2),
                    Text(
                      pick.price,
                      style: AppText.bodyStrong.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.all(Insets.xs),
                  child: SwIconView(
                    wishlisted ? SwIcon.heartFill : SwIcon.heart,
                    size: 19,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          SwBanner(title: 'WHY RECOMMENDED?', message: pick.reason),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: onView,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              textStyle: AppText.button,
              shape: const RoundedRectangleBorder(
                borderRadius: Radii.pillRadius,
              ),
            ),
            child: const Text('View Product'),
          ),
        ],
      ),
    );
  }
}

/// "Set a budget, get an outfit" card. The server picks the best-value
/// in-stock set that fits the budget and scores it with the stylist's
/// compatibility engine (`POST /shop/outfit-builder`).
class _BudgetBuilderCard extends StatefulWidget {
  const _BudgetBuilderCard({required this.shopController});

  final ShopController shopController;

  @override
  State<_BudgetBuilderCard> createState() => _BudgetBuilderCardState();
}

class _BudgetBuilderCardState extends State<_BudgetBuilderCard> {
  final _budget = TextEditingController(text: '6000');
  bool _loading = false;
  Map<String, dynamic>? _result;
  String? _error;

  @override
  void dispose() {
    _budget.dispose();
    super.dispose();
  }

  Future<void> _build() async {
    final budget = double.tryParse(_budget.text.trim()) ?? 0;
    if (budget <= 0) {
      setState(() => _error = 'Enter a budget first.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final res = await widget.shopController.api
          .buildOutfitWithinBudget(budget);
      final data = res['data'] is Map
          ? Map<String, dynamic>.from(res['data'] as Map)
          : res;
      setState(() => _result = data);
    } catch (_) {
      setState(() => _error = 'Could not build an outfit right now.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final items = (result?['items'] as List?) ?? const [];
    final total = result?['total'];
    final currency = '${result?['currency'] ?? 'EGP'}';
    final match = result?['match'];
    final withinBudget = result?['withinBudget'] == true;
    return SwCard(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Radii.sm),
                  child: Image.asset(Img.avatarFittingRoom, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Outfit Budget Builder', style: AppText.cardTitle),
                    const SizedBox(height: 2),
                    Text(
                      'Set a budget, get a full outfit',
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          SwField(
            label: 'Budget (EGP)',
            controller: _budget,
            hint: '6000',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: Insets.md),
          FilledButton(
            onPressed: _loading ? null : _build,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              textStyle: AppText.button,
              shape: const RoundedRectangleBorder(
                borderRadius: Radii.pillRadius,
              ),
            ),
            child: Text(_loading ? 'Building…' : 'Build my outfit'),
          ),
          if (_error != null) ...[
            const SizedBox(height: Insets.md),
            Text(
              _error!,
              style: AppText.caption.copyWith(color: AppColors.danger),
            ),
          ],
          if (result != null) ...[
            const SizedBox(height: Insets.lg),
            if (items.isEmpty)
              Text(
                'No full outfit fits that budget yet. Try a higher budget.',
                style: AppText.caption,
              )
            else ...[
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${(item as Map)['name'] ?? ''}',
                          style: AppText.body,
                        ),
                      ),
                      Text(
                        '${item['price']} $currency',
                        style: AppText.bodyStrong,
                      ),
                    ],
                  ),
                ),
              const Divider(),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      withinBudget ? 'Total' : 'Best partial set',
                      style: AppText.bodyStrong,
                    ),
                  ),
                  Text('$total $currency', style: AppText.bodyStrong),
                ],
              ),
              if (match != null) ...[
                const SizedBox(height: 2),
                Text(
                  'Stylist match: $match%',
                  style: AppText.caption.copyWith(color: AppColors.primary),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

/// Product detail sheet: gallery image, price (with sale strike-through),
/// store metadata, sizes, the recommendation reason, and a Before You Buy
/// check against the user's own wardrobe.
class _ProductDetailSheet extends StatefulWidget {
  const _ProductDetailSheet({required this.pick, required this.shopController});

  final ShoppingPick pick;
  final ShopController shopController;

  @override
  State<_ProductDetailSheet> createState() => _ProductDetailSheetState();
}

class _ProductDetailSheetState extends State<_ProductDetailSheet> {
  bool _checking = false;
  Map<String, dynamic>? _verdict;
  String? _selectedSize;

  Future<void> _beforeYouBuy() async {
    setState(() {
      _checking = true;
      _verdict = null;
    });
    try {
      final res = await widget.shopController.api.beforeYouBuy({
        'productName': widget.pick.name,
        'color': widget.pick.color ?? 'White',
        'category': widget.pick.category ?? 'Tops',
      });
      final data = res['data'] is Map
          ? Map<String, dynamic>.from(res['data'] as Map)
          : res;
      setState(() => _verdict = data);
    } catch (_) {
      setState(() => _verdict = {'verdict': 'Check unavailable right now'});
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pick = widget.pick;
    final verdict = _verdict;
    final bestMatch = verdict?['bestMatch'];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Insets.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: SizedBox(
                width: 140,
                height: 140,
                child: SwProductImage(image: pick.image, radius: Radii.md),
              ),
            ),
            const SizedBox(height: Insets.lg),
            Text(pick.name, style: AppText.h3),
            const SizedBox(height: Insets.sm),
            Row(
              children: [
                Text(
                  pick.price,
                  style: AppText.bodyStrong.copyWith(
                    color: AppColors.primary,
                    fontSize: 16,
                  ),
                ),
                if (pick.originalPrice != null) ...[
                  const SizedBox(width: Insets.sm),
                  Text(
                    pick.originalPrice!,
                    style: AppText.caption.copyWith(
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  const SizedBox(width: Insets.sm),
                  Text(
                    'SALE',
                    style: AppText.overline.copyWith(
                      color: AppColors.danger,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: Insets.sm),
            Text(
              [
                if (pick.store != null) pick.store!,
                if (pick.color != null) pick.color!,
                if (pick.category != null) pick.category!,
                if (!pick.inStock) 'Out of stock',
              ].join(' • '),
              style: AppText.caption,
            ),
            if (pick.sizes.isNotEmpty) ...[
              const SizedBox(height: Insets.md),
              Wrap(
                spacing: Insets.sm,
                runSpacing: Insets.sm,
                children: [
                  for (final size in pick.sizes)
                    SwChip(
                      label: size,
                      selected: _selectedSize == size,
                      tone: SwChipTone.tinted,
                      dense: true,
                      onTap: () => setState(() => _selectedSize = size),
                    ),
                ],
              ),
            ],
            if (pick.reason.isNotEmpty) ...[
              const SizedBox(height: Insets.lg),
              SwBanner(title: 'WHY RECOMMENDED?', message: pick.reason),
            ],
            const SizedBox(height: Insets.lg),
            if (verdict != null) ...[
              SwBanner(
                title: 'BEFORE YOU BUY',
                message:
                    '${verdict['verdict'] ?? ''}'
                    '${bestMatch is Map && bestMatch['with'] != null ? ' — best match: ${bestMatch['with']} (${bestMatch['match']}%)' : ''}',
              ),
              const SizedBox(height: Insets.lg),
            ],
            FilledButton(
              onPressed: _checking ? null : _beforeYouBuy,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                textStyle: AppText.button,
                shape: const RoundedRectangleBorder(
                  borderRadius: Radii.pillRadius,
                ),
              ),
              child: Text(
                _checking ? 'Checking your wardrobe…' : 'Check with my wardrobe',
              ),
            ),
            const SizedBox(height: Insets.sm),
            OutlinedButton(
              onPressed: pick.inStock
                  ? () {
                      if (pick.sizes.isNotEmpty && _selectedSize == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                AppLocalizations.of(context).pickSizeFirst),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                        return;
                      }
                      AppState.instance.cartController
                          .add(pick, size: _selectedSize);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${pick.name} added to your cart'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  : null,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                textStyle: AppText.button,
                shape: const RoundedRectangleBorder(
                  borderRadius: Radii.pillRadius,
                ),
              ),
              child: const Text('Add to cart'),
            ),
            const SizedBox(height: Insets.md),
          ],
        ),
      ),
    );
  }
}

/// The user's saved products (`GET /shop/wishlist`), each removable
/// (`DELETE /shop/wishlist/:id`).
class _WishlistSheet extends StatefulWidget {
  const _WishlistSheet({required this.shopController});

  final ShopController shopController;

  @override
  State<_WishlistSheet> createState() => _WishlistSheetState();
}

class _WishlistSheetState extends State<_WishlistSheet> {
  List<dynamic>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.shopController.api.wishlist();
      if (mounted) setState(() => _items = items);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load your wishlist.');
    }
  }

  Future<void> _remove(String id) async {
    try {
      await widget.shopController.api.removeFromWishlist(id);
    } catch (_) {
      // Keep the UI honest: only drop the row when the server accepted it.
      return;
    }
    if (mounted) {
      setState(() {
        _items = [
          for (final i in _items ?? const []) if ('${(i as Map)['id']}' != id) i,
        ];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Insets.gutter,
          0,
          Insets.gutter,
          Insets.gutter,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Wishlist', style: AppText.h3)),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: Insets.sm),
            if (_error != null)
              Text(_error!, style: AppText.caption)
            else if (items == null)
              const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation(AppColors.primary),
                ),
              )
            else if (items.isEmpty)
              Text(
                'Nothing saved yet. Tap the heart on any product.',
                style: AppText.caption,
              )
            else
              Expanded(
                child: ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: Insets.md),
                  itemBuilder: (context, i) {
                    final item = items[i];
                    return Row(
                    children: [
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: SwProductImage(
                          image:
                              '${(item as Map)['imageUrl'] ?? Img.teeWhite}',
                          radius: Radii.sm,
                        ),
                      ),
                      const SizedBox(width: Insets.md),
                      Expanded(
                        child: Text(
                          '${item['name'] ?? ''}',
                          style: AppText.bodyStrong,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _remove('${item['id']}'),
                        child: const Padding(
                          padding: EdgeInsets.all(Insets.xs),
                          child: SwIconView(
                            SwIcon.close,
                            size: 16,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  );
                  },
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }
}

/// The full store catalog below the personalized picks: category filter
/// chips and a 2-column grid of every in-stock product. Tapping a tile
/// opens the same detail sheet as a pick.
class _CatalogSection extends StatefulWidget {
  const _CatalogSection({
    required this.shopController,
    required this.onOpenProduct,
  });

  final ShopController shopController;
  final void Function(ShoppingPick) onOpenProduct;

  @override
  State<_CatalogSection> createState() => _CatalogSectionState();
}

class _CatalogSectionState extends State<_CatalogSection> {
  static const _categories = [
    'All', 'Tops', 'Bottoms', 'Dresses', 'Shoes', 'Outerwear', 'Accessories',
  ];

  String _category = 'All';
  List<ShoppingPick>? _products;

  @override
  void initState() {
    super.initState();
    _load();
  }

  ShoppingPick _map(Map j) => ShoppingPick(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        price: _formatPrice(j['price'], j['currency']),
        image: '${j['imageUrl'] ?? Img.teeWhite}',
        reason: '${j['reason'] ?? ''}',
        store: j['store'] == null ? null : '${j['store']}',
        color: j['color'] == null ? null : '${j['color']}',
        category: j['category'] == null ? null : '${j['category']}',
        sizes: [for (final v in (j['sizes'] as List? ?? const [])) '$v'],
        originalPrice: j['originalPrice'] == null
            ? null
            : _formatPrice(j['originalPrice'], j['currency']),
        inStock: j['inStock'] != false,
      );

  static String _formatPrice(Object? raw, Object? currency) => AppFormat.money(
        raw,
        currency: currency?.toString(),
        locale: LocaleController.instance.locale?.toLanguageTag(),
      );

  Future<void> _load() async {
    try {
      final rows = await widget.shopController.api.shopProducts(
        category: _category == 'All' ? null : _category,
      );
      if (mounted) {
        setState(() => _products = [for (final r in rows) _map(r as Map)]);
      }
    } catch (_) {
      if (mounted) setState(() => _products = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = _products;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CATALOG', style: AppText.overline),
          const SizedBox(height: Insets.md),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in _categories) ...[
                  SwChip(
                    label: c,
                    selected: _category == c,
                    tone: SwChipTone.tinted,
                    dense: true,
                    onTap: () {
                      setState(() {
                        _category = c;
                        _products = null;
                      });
                      _load();
                    },
                  ),
                  const SizedBox(width: Insets.sm),
                ],
              ],
            ),
          ),
          const SizedBox(height: Insets.lg),
          if (products == null)
            const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation(AppColors.primary),
              ),
            )
          else if (products.isEmpty)
            // Say WHY it is empty and what to do, not just "nothing here":
            // the usual cause is a backend whose demo store was never seeded.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('No products here yet.', style: AppText.bodyStrong),
                  const SizedBox(height: Insets.sm),
                  Text(
                    'The store catalog on your server is empty. Load the demo catalog with `npm run seed` in the backend folder, then reopen this screen.',
                    style: AppText.caption,
                  ),
                ],
              ),
            )
          else
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: Insets.lg,
              crossAxisSpacing: Insets.md,
              childAspectRatio: 0.78,
              children: [
                for (final p in products)
                  GestureDetector(
                    onTap: () => widget.onOpenProduct(p),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SwProductImage(
                            image: p.image,
                            radius: Radii.md,
                          ),
                        ),
                        const SizedBox(height: Insets.sm),
                        Text(
                          p.name,
                          style: AppText.bodyStrong,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          p.price,
                          style: AppText.caption.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Cart sheet: the picks the user added, with quantity steppers, a total
/// and the entry into the checkout.
class _CartSheet extends StatefulWidget {
  const _CartSheet({required this.cart});

  final CartController cart;

  @override
  State<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<_CartSheet> {
  bool _checkingOut = false;
  String? _error;

  Future<void> _checkout() async {
    final profile = AppState.instance.profile;
    final methods = await widget.cart.paymentMethods();
    if (!mounted) return;
    final details = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _CheckoutSheet(initialName: profile?.name, methods: methods),
    );
    if (details == null || !mounted) return;
    setState(() {
      _checkingOut = true;
      _error = null;
    });
    final order = await widget.cart.checkout(
      name: details['name'],
      phone: details['phone'],
      address: details['address'],
      city: details['city'],
    );
    if (!mounted) return;
    final method = details['method'] ?? 'cod';
    String? note;
    if (order != null && method != 'cod') {
      final l10n = AppLocalizations.of(context);
      final url = await widget.cart.payUrl('${order['id']}', method);
      if (!mounted) return;
      if (url != null &&
          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
        note = l10n.payOpened;
      } else {
        note = l10n.payRedirectFailed;
      }
    }
    if (!mounted) return;
    if (order != null) {
      // The order number is what a person reads out loud, so the confirmation
      // is its own screen rather than a line inside the cart sheet.
      setState(() => _checkingOut = false);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OrderConfirmationScreen(order: order, note: note),
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _checkingOut = false;
      _error = widget.cart.lastError ?? AppLocalizations.of(context).checkoutFailed;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: Insets.gutter,
          end: Insets.gutter,
          top: Insets.gutter,
          bottom: MediaQuery.of(context).viewInsets.bottom + Insets.gutter,
        ),
        child: ListenableBuilder(
                listenable: widget.cart,
                builder: (context, _) {
                  final entries = widget.cart.entries;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppLocalizations.of(context).yourCart, style: AppText.h3),
                      const SizedBox(height: Insets.md),
                      if (entries.isEmpty)
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(vertical: Insets.xl),
                          child: Text(
                            AppLocalizations.of(context).cartEmpty,
                            style: AppText.caption,
                          ),
                        )
                      else ...[
                        for (final entry in List.of(entries))
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: Insets.sm),
                            child: Row(
                              children: [
                                SwProductImage(
                                  image: entry.pick.image,
                                  height: 48,
                                  width: 48,
                                  radius: Radii.sm,
                                ),
                                const SizedBox(width: Insets.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(entry.pick.name,
                                          style: AppText.bodyStrong,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                      Text(
                                          entry.size != null
                                              ? '${entry.pick.price} - ${AppLocalizations.of(context).sizeLabel(entry.size!)}'
                                              : entry.pick.price,
                                          style: AppText.caption),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => widget.cart
                                      .setQty(entry, entry.qty - 1),
                                  icon: const Icon(Icons.remove_circle_outline,
                                      size: 20),
                                ),
                                Text('${entry.qty}', style: AppText.bodyStrong),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => widget.cart
                                      .setQty(entry, entry.qty + 1),
                                  icon: const Icon(Icons.add_circle_outline,
                                      size: 20),
                                ),
                              ],
                            ),
                          ),
                        const Divider(),
                        Row(
                          children: [
                            Expanded(
                              child: Text(AppLocalizations.of(context).total, style: AppText.bodyStrong),
                            ),
                            Text(
                              widget.cart.totalText,
                              style: AppText.bodyStrong
                                  .copyWith(color: AppColors.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: Insets.sm),
                        Text(
                          AppLocalizations.of(context).payCod,
                          style: AppText.caption,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: Insets.sm),
                          Text(
                            _error!,
                            style: AppText.caption
                                .copyWith(color: AppColors.danger),
                          ),
                        ],
                        const SizedBox(height: Insets.md),
                        FilledButton(
                          onPressed:
                              _checkingOut || widget.cart.placing ? null : _checkout,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                            textStyle: AppText.button,
                            shape: const RoundedRectangleBorder(
                              borderRadius: Radii.pillRadius,
                            ),
                          ),
                          child: Text(
                            _checkingOut || widget.cart.placing
                                ? AppLocalizations.of(context).placingOrder
                                : AppLocalizations.of(context).checkout,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
      ),
    );
  }
}

/// Checkout details: who and where. Payment is cash on delivery.
class _CheckoutSheet extends StatefulWidget {
  const _CheckoutSheet({this.initialName, this.methods = const ['cod']});

  final String? initialName;
  final List<String> methods;

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName ?? '');
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _city = TextEditingController();
  String? _formError;
  String _method = 'cod';

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _phone, _address, _city]) {
      c.addListener(_revalidate);
    }
  }

  bool get _detailsValid {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    return _name.text.trim().isNotEmpty &&
        digits.length >= 8 &&
        _address.text.trim().isNotEmpty;
  }

  void _revalidate() {
    if (_formError != null && _detailsValid) {
      setState(() => _formError = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: Insets.gutter,
          end: Insets.gutter,
          top: Insets.gutter,
          bottom: MediaQuery.of(context).viewInsets.bottom + Insets.gutter,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).checkout, style: AppText.h3),
            const SizedBox(height: Insets.sm),
            Text(
              AppLocalizations.of(context).codNote,
              style: AppText.caption,
            ),
            const SizedBox(height: Insets.md),
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: AppLocalizations.of(context).fieldName),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: Insets.sm),
            TextField(
              controller: _phone,
              decoration: InputDecoration(labelText: AppLocalizations.of(context).fieldPhone),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: Insets.sm),
            TextField(
              controller: _address,
              decoration: InputDecoration(labelText: AppLocalizations.of(context).fieldAddress),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: Insets.sm),
            TextField(
              controller: _city,
              decoration: InputDecoration(labelText: AppLocalizations.of(context).fieldCity),
              textCapitalization: TextCapitalization.words,
            ),
            if (widget.methods.length > 1) ...[
              const SizedBox(height: Insets.md),
              Text(AppLocalizations.of(context).payMethod, style: AppText.bodyStrong),
              const SizedBox(height: Insets.xs),
              Wrap(
                spacing: Insets.sm,
                children: [
                  for (final m in widget.methods)
                    ChoiceChip(
                      label: Text(m == 'cod'
                          ? AppLocalizations.of(context).payCodOption
                          : m == 'paypal'
                              ? 'PayPal'
                              : m == 'whop'
                                  ? AppLocalizations.of(context).payCardWhop
                                  : m),
                      selected: _method == m,
                      onSelected: (_) => setState(() => _method = m),
                    ),
                ],
              ),
            ],
            if (widget.methods.length > 1) ...[
              const SizedBox(height: Insets.xs),
              Text(AppLocalizations.of(context).payRateNote, style: AppText.caption),
              InkWell(
                onTap: () => launchUrl(Uri.parse('https://www.exchangerate-api.com'),
                    mode: LaunchMode.externalApplication),
                child: Text(
                  'Rates By Exchange Rate API',
                  style: AppText.caption.copyWith(decoration: TextDecoration.underline),
                ),
              ),
            ],
            if (_formError != null) ...[
              const SizedBox(height: Insets.sm),
              Text(_formError!,
                  style: AppText.caption.copyWith(color: AppColors.danger)),
            ],
            const SizedBox(height: Insets.lg),
            FilledButton(
              onPressed: () {
                if (!_detailsValid) {
                  setState(() => _formError =
                      AppLocalizations.of(context).checkoutFormError);
                  return;
                }
                Navigator.of(context).pop({
                  'name': _name.text,
                  'phone': _phone.text,
                  'address': _address.text,
                  'city': _city.text,
                  'method': _method,
                });
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                textStyle: AppText.button,
                shape: const RoundedRectangleBorder(
                  borderRadius: Radii.pillRadius,
                ),
              ),
              child: Text(AppLocalizations.of(context).placeOrder),
            ),
          ],
        ),
      ),
    );
  }
}
