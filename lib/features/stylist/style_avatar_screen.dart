import 'package:flutter/material.dart';

import '../../core/app_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../data/app_state.dart';
import '../../data/assets.dart';
import '../../data/controllers/outfits_controller.dart';
import '../../data/controllers/wardrobe_controller.dart';
import '../../data/models.dart';

/// Frame 14 - try a combination on the fitting room mannequin.
///
/// The top and bottom choices are garments from the database; there are no
/// bundled avatar items.
class StyleAvatarScreen extends StatefulWidget {
  const StyleAvatarScreen({
    super.key,
    this.wardrobeController,
    this.outfitsController,
  });

  final WardrobeController? wardrobeController;
  final OutfitsController? outfitsController;

  @override
  State<StyleAvatarScreen> createState() => _StyleAvatarScreenState();
}

class _StyleAvatarScreenState extends State<StyleAvatarScreen> {
  late final WardrobeController _wardrobe;
  late final OutfitsController _outfits;
  int _topIndex = 0;
  int _bottomIndex = 0;
  bool _suggesting = false;

  /// One line explaining the pair the avatar is wearing right now.
  String? _suggestionReason;

  @override
  void initState() {
    super.initState();
    _wardrobe = widget.wardrobeController ?? AppState.instance.wardrobeController;
    _outfits = widget.outfitsController ?? AppState.instance.outfitsController;
    _wardrobe.load();
  }

  List<ClothingItem> get _tops => [
        for (final item in _wardrobe.items)
          if (item.category == 'Tops' || item.category == 'Outerwear') item,
      ];

  List<ClothingItem> get _bottoms => [
        for (final item in _wardrobe.items)
          if (item.category == 'Bottoms') item,
      ];

  Future<void> _saveLook() async {
    final tops = _tops;
    final bottoms = _bottoms;
    if (tops.isEmpty || bottoms.isEmpty) {
      _toast('Add at least one top and one bottom to your wardrobe first.');
      return;
    }
    final top = tops[_topIndex.clamp(0, tops.length - 1)];
    final bottom = bottoms[_bottomIndex.clamp(0, bottoms.length - 1)];
    try {
      await _outfits.api.createOutfit(
        '${top.name} + ${bottom.name}',
        [top.id, bottom.id],
        occasion: 'Casual',
      );
      await _outfits.loadSaved();
      if (!mounted) return;
      _toast('Outfit saved.');
    } catch (_) {
      if (!mounted) return;
      _toast('Could not save the look. Check the backend and try again.');
    }
  }

  /// Picks a top and a bottom from the wardrobe, puts them on the mannequin and
  /// says why in one line. It used to send the user to another tab, which is
  /// the one thing a suggestions button must not do.
  Future<void> _suggest() async {
    final tops = _tops;
    final bottoms = _bottoms;
    if (tops.isEmpty || bottoms.isEmpty) {
      _toast('Add at least one top and one bottom to your wardrobe first.');
      return;
    }
    setState(() => _suggesting = true);
    try {
      final rows = await _outfits.api.recommendedOutfits(count: 1);
      final items = (rows.isNotEmpty
              ? (rows.first as Map)['items'] as List? ?? const []
              : const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final ids = {for (final it in items) '${it['id']}': it};
      final topIdx = tops.indexWhere((t) => ids.containsKey(t.id));
      final bottomIdx = bottoms.indexWhere((b) => ids.containsKey(b.id));
      if (topIdx < 0 && bottomIdx < 0) {
        _suggestLocally(tops, bottoms);
        return;
      }
      final top = topIdx >= 0 ? tops[topIdx] : tops[_topIndex];
      final bottom = bottomIdx >= 0 ? bottoms[bottomIdx] : bottoms[_bottomIndex];
      final outfit = rows.first as Map;
      final why = (outfit['reason'] ?? outfit['name'] ?? '').toString().trim();
      setState(() {
        _topIndex = topIdx >= 0 ? topIdx : _topIndex;
        _bottomIndex = bottomIdx >= 0 ? bottomIdx : _bottomIndex;
        _suggestionReason = why.isNotEmpty
            ? why
            : '${top.name} over ${bottom.name}: ${top.color} and '
                '${bottom.color} read as one outfit.';
      });
    } catch (_) {
      // Offline or the recommender is down: still dress the avatar rather than
      // leaving the button silent.
      _suggestLocally(tops, bottoms);
    } finally {
      if (mounted) setState(() => _suggesting = false);
    }
  }

  /// Local fallback: the most contrasting pair, which is what the recommender
  /// does first anyway.
  void _suggestLocally(List<ClothingItem> tops, List<ClothingItem> bottoms) {
    var bestTop = 0;
    var bestBottom = 0;
    var best = -1;
    for (var t = 0; t < tops.length; t++) {
      for (var b = 0; b < bottoms.length; b++) {
        final score = tops[t].color == bottoms[b].color ? 0 : 1;
        if (score > best) {
          best = score;
          bestTop = t;
          bestBottom = b;
        }
      }
    }
    setState(() {
      _topIndex = bestTop;
      _bottomIndex = bestBottom;
      _suggestionReason = best > 0
          ? '${tops[bestTop].name} with ${bottoms[bestBottom].name}: '
              'contrasting ${tops[bestTop].color} and '
              '${bottoms[bestBottom].color} keep the look from going flat.'
          : '${tops[bestTop].name} with ${bottoms[bestBottom].name}: '
              'a tonal pair from your own wardrobe.';
    });
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _wardrobe,
      builder: (context, _) {
        final tops = _tops;
        final bottoms = _bottoms;
        final top = tops.isEmpty
            ? null
            : tops[_topIndex.clamp(0, tops.length - 1)];
        final bottom = bottoms.isEmpty
            ? null
            : bottoms[_bottomIndex.clamp(0, bottoms.length - 1)];

        return SwScreen(
          scroll: true,
          padding: const EdgeInsets.only(bottom: Insets.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SwAppBar(title: 'Style Avatar'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (top == null && bottom == null)
                      Text(AppCopy.emptyWardrobe, style: AppText.caption)
                    else ...[
                      _FittingRoom(top: top, bottom: bottom),
                      const SizedBox(height: Insets.xl),
                      Text(
                        'CHOOSE TOP',
                        style: AppText.overline.copyWith(
                          color: AppColors.primary,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: Insets.md),
                      _SwatchRow(
                        items: tops,
                        selected: _topIndex,
                        onSelect: (i) => setState(() => _topIndex = i),
                      ),
                      const SizedBox(height: Insets.xl),
                      Text(
                        'CHOOSE BOTTOM',
                        style: AppText.overline.copyWith(
                          color: AppColors.primary,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: Insets.md),
                      _SwatchRow(
                        items: bottoms,
                        selected: _bottomIndex,
                        onSelect: (i) => setState(() => _bottomIndex = i),
                      ),
                      const SizedBox(height: Insets.xxxl),
                      SwButton(
                        label: 'Save Look',
                        onTap: _saveLook,
                      ),
                      const SizedBox(height: Insets.md),
                      SwOutlineButton(
                        label: _suggesting ? 'Picking a look…' : 'AI Suggestions',
                        onTap: _suggesting ? null : _suggest,
                      ),
                      if (_suggestionReason != null) ...[
                        const SizedBox(height: Insets.md),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.auto_awesome,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: Insets.sm),
                            Expanded(
                              child: Text(
                                _suggestionReason!,
                                style: AppText.caption,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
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

/// Mannequin panel with the selected garments and a "Fitting Room" chip.
class _FittingRoom extends StatelessWidget {
  const _FittingRoom({required this.top, required this.bottom});

  final ClothingItem? top;
  final ClothingItem? bottom;

  @override
  Widget build(BuildContext context) {
    return SwCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: AspectRatio(
        aspectRatio: 1.05,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: AppColors.background,
              child: Padding(
                padding: const EdgeInsets.all(Insets.xl),
                child: Image.asset(
                  Img.avatarFittingRoom,
                  fit: BoxFit.contain,
                  alignment: Alignment.topCenter,
                ),
              ),
            ),
            if (top != null)
              Positioned(
                left: Insets.lg,
                bottom: Insets.lg,
                child: _AvatarThumb(item: top!),
              ),
            if (bottom != null)
              Positioned(
                right: Insets.lg,
                bottom: Insets.lg,
                child: _AvatarThumb(item: bottom!),
              ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Container(
                  margin: const EdgeInsets.all(Insets.md),
                  padding: const EdgeInsets.symmetric(
                    horizontal: Insets.md,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: Radii.pillRadius,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text('Fitting Room', style: AppText.label),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvatarThumb extends StatelessWidget {
  const _AvatarThumb({required this.item});

  final ClothingItem item;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 72,
      child: SwProductImage(image: item.image, radius: Radii.md),
    );
  }
}

/// Horizontal row of selectable garment thumbnails.
class _SwatchRow extends StatelessWidget {
  const _SwatchRow({
    required this.items,
    required this.selected,
    required this.onSelect,
  });

  final List<ClothingItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Text('No matching items yet.', style: AppText.caption);
    }
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: Insets.md),
          Expanded(
            child: GestureDetector(
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 86,
                decoration: BoxDecoration(
                  borderRadius: Radii.tileRadius,
                  border: Border.all(
                    color: i == selected ? AppColors.primary : AppColors.border,
                    width: i == selected ? 2 : 1,
                  ),
                ),
                padding: const EdgeInsets.all(3),
                child: SwProductImage(image: items[i].image, radius: Radii.sm),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
