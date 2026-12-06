import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../data/app_state.dart';
import '../../data/controllers/outfits_controller.dart';
import '../../data/models.dart';
import '../outfits/outfit_history_screen.dart';
import '../stylist/outfit_fan.dart';

/// Frame 16 - saved outfits with Saved / History / Favorites tabs.
///
/// Grids load from the backend (`GET /outfits`) via [OutfitsController].
class OutfitsScreen extends StatefulWidget {
  const OutfitsScreen._(this._outfitsController);

  factory OutfitsScreen({Key? key, OutfitsController? outfitsController}) {
    return OutfitsScreen._(
      outfitsController ?? AppState.instance.outfitsController,
    );
  }

  final OutfitsController _outfitsController;

  @override
  State<OutfitsScreen> createState() => _OutfitsScreenState();
}

class _OutfitsScreenState extends State<OutfitsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);

  @override
  void initState() {
    super.initState();
    widget._outfitsController.loadSaved();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _open(BuildContext context, Outfit outfit) {
    Navigator.of(context).pushNamed(Routes.perfectMatch, arguments: outfit);
  }

  @override
  Widget build(BuildContext context) {
    return SwScreen(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Insets.gutter,
              Insets.sm,
              Insets.gutter,
              0,
            ),
            child: Row(
              children: [
                Expanded(child: Text('Saved Outfits', style: AppText.h1)),
                SwIconButton(
                  icon: SwIconButtonKind.bag,
                  onTap: () => Navigator.of(context).pushNamed(Routes.travelPlanner),
                ),
                const SizedBox(width: Insets.sm),
                SwIconButton(
                  icon: SwIconButtonKind.planner,
                  onTap: () => Navigator.of(context).pushNamed(Routes.outfitPlanner),
                ),
                const SizedBox(width: Insets.sm),
                SwIconButton(
                  icon: SwIconButtonKind.plus,
                  onTap: () => Navigator.of(context).pushNamed(Routes.createOutfit),
                ),
              ],
            ),
          ),
          _SegTabs(controller: _tabs, labels: const ['Saved', 'History', 'Favorites']),
          Expanded(
            child: ListenableBuilder(
              listenable: widget._outfitsController,
              builder: (context, _) {
                final saved = widget._outfitsController.saved;
                final favorites =
                    saved.where((o) => o.favorite).toList();
                return TabBarView(
                  controller: _tabs,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _SavedGrid(
                      outfits: saved,
                      onOpen: (o) => _open(context, o),
                    ),
                    OutfitHistoryScreen(embedded: true),
                    _FavoritesList(
                      outfits:
                          favorites.isNotEmpty ? favorites : saved.take(3).toList(),
                      onOpen: (o) => _open(context, o),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Pill tabs with a gradient indicator that slides between segments.
class _SegTabs extends StatelessWidget {
  const _SegTabs({required this.controller, required this.labels});

  final TabController controller;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.gutter, Insets.md, Insets.gutter, 0),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          color: const Color(0x17FFFFFF),
          border: Border.all(color: const Color(0x38FFFFFF)),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth / labels.length;
            return AnimatedBuilder(
              animation: controller.animation!,
              builder: (context, _) {
                final v = controller.animation!.value;
                return Stack(
                  children: [
                    Positioned(
                      left: v * w + 3,
                      top: 3,
                      width: w - 6,
                      height: 36,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: AppColors.brand,
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                    ),
                    for (var i = 0; i < labels.length; i++)
                      Positioned(
                        left: i * w,
                        width: w,
                        top: 0,
                        bottom: 0,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => controller.animateTo(i),
                          child: Center(
                            child: Text(
                              labels[i],
                              style: AppText.bodyStrong.copyWith(
                                fontSize: 13,
                                color: (v - i).abs() < 0.5
                                    ? AppColors.onPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Builds the 5-piece board for a saved outfit from the wardrobe.
List<FanPiece> piecesFor(Outfit o) {
  // Prefer the engine-resolved pieces: local wardrobe ids can lag or miss
  // pieces the backend picked (accessories, rotated or since-deleted items).
  if (o.items.isNotEmpty) {
    return [
      for (final it in o.items)
        if (it.image.trim().isNotEmpty)
          FanPiece(label: it.name, image: it.image),
    ];
  }
  final items = AppState.instance.wardrobe;
  final out = <FanPiece>[];
  for (final id in o.itemIds ?? const <String>[]) {
    if (id == 'watch') {
      out.add(const FanPiece(label: 'Watch', isWatch: true));
      continue;
    }
    for (final w in items) {
      if (w.id == id) out.add(FanPiece(label: w.name, image: w.image));
    }
  }
  // Last resort: the outfit's own cover image rather than an empty card.
  if (out.isEmpty && o.image.trim().isNotEmpty) {
    out.add(FanPiece(label: o.name, image: o.image));
  }
  return out;
}

/// Two column grid of saved outfits.
class _SavedGrid extends StatelessWidget {
  const _SavedGrid({required this.outfits, required this.onOpen});

  final List<Outfit> outfits;
  final ValueChanged<Outfit> onOpen;

  @override
  Widget build(BuildContext context) {
    if (outfits.isEmpty) {
      // Honest empty state instead of a blank dark hole: either nothing is
      // saved yet, or the list is still loading.
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Insets.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SwIconView(
                SwIcon.shirt,
                size: 44,
                color: AppColors.textTertiary,
              ),
              const SizedBox(height: Insets.md),
              Text('No saved outfits yet', style: AppText.h4),
              const SizedBox(height: Insets.sm),
              Text(
                'Star a look you like, or tap + to build one of your own.',
                textAlign: TextAlign.center,
                style: AppText.caption,
              ),
            ],
          ),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(
        Insets.gutter,
        Insets.lg,
        Insets.gutter,
        Insets.xxl,
      ),
      physics: const BouncingScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: Insets.md,
        crossAxisSpacing: Insets.md,
        childAspectRatio: 0.7,
      ),
      itemCount: outfits.length,
      itemBuilder: (context, i) =>
          OutfitCard(outfit: outfits[i], onTap: () => onOpen(outfits[i])),
    );
  }
}

/// Outfit card used by the saved grid and the favorites list.
class OutfitCard extends StatelessWidget {
  const OutfitCard({super.key, required this.outfit, required this.onTap});

  final Outfit outfit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SwCard(
        color: const Color(0xFFF7F3EC),
        padding: EdgeInsets.zero,
        clip: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Builder(builder: (context) {
                final pcs = piecesFor(outfit);
                return pcs.length >= 2
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                        child: OutfitMosaic(pieces: pcs, gap: 4, radius: 9),
                      )
                    : SizedBox(width: double.infinity, child: SwPhoto(path: outfit.image));
              }),
            ),
            Padding(
              padding: const EdgeInsets.all(Insets.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    outfit.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.cardTitle.copyWith(fontSize: 14, color: AppColors.onPrimary),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          outfit.occasion,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(fontSize: 11, color: const Color(0xFF7C879B)),
                        ),
                      ),
                      SwMatchBadge(match: outfit.match),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoritesList extends StatelessWidget {
  const _FavoritesList({required this.outfits, required this.onOpen});

  final List<Outfit> outfits;
  final ValueChanged<Outfit> onOpen;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        Insets.gutter,
        Insets.lg,
        Insets.gutter,
        Insets.xxl,
      ),
      physics: const BouncingScrollPhysics(),
      itemCount: outfits.length,
      separatorBuilder: (_, _) => const SizedBox(height: Insets.md),
      itemBuilder: (context, i) {
        final outfit = outfits[i];
        return SwCard(
          onTap: () => onOpen(outfit),
          padding: const EdgeInsets.all(Insets.md),
          child: Row(
            children: [
              SizedBox(
                width: 118,
                height: 80,
                child: piecesFor(outfit).length >= 2
                    ? OutfitMosaic(pieces: piecesFor(outfit), gap: 3, radius: 8)
                    : SwProductImage(image: outfit.image),
              ),
              const SizedBox(width: Insets.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(outfit.name, style: AppText.cardTitle),
                    const SizedBox(height: 3),
                    Text(outfit.occasion, style: AppText.caption),
                  ],
                ),
              ),
              SwMatchBadge(match: outfit.match),
            ],
          ),
        );
      },
    );
  }
}
