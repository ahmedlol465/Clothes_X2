import 'dart:async';

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../data/app_state.dart';
import '../../data/backend_status.dart';
import '../../data/controllers/wardrobe_controller.dart';
import '../../data/models.dart';
import 'item_detail_screen.dart';
import '../../core/widgets/aurora_backdrop.dart';
import '../../l10n/app_localizations.dart';

/// Frame 8 - searchable, filterable grid of every catalogued garment.
///
/// Data comes from the backend (`GET /wardrobe/items`) via [WardrobeController]
/// and falls back to the bundled catalogue when the backend is unreachable.
class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({
    super.key,
    this.wardrobeController,
    this.backendStatus,
  });

  final WardrobeController? wardrobeController;
  final BackendStatus? backendStatus;

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> {
  final _search = TextEditingController();
  String _filter = 'All';

  // Advanced filters (client side, on top of the category/search reload).
  final Set<String> _colorFilters = {};
  final Set<String> _seasonFilters = {};
  final Set<String> _formalityFilters = {};
  String _sort = 'newest'; // newest | mostWorn | az
  Timer? _debounce;
  late final WardrobeController _wardrobeController;
  late final BackendStatus _backendStatus;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearch);
    _wardrobeController = widget.wardrobeController ?? AppState.instance.wardrobeController;
    _backendStatus = widget.backendStatus ?? AppState.instance.backendStatus;
    // Defer the first load until after the first frame: loadWardrobe()
    // notifies listeners synchronously and initState runs during the build
    // phase, which would make an already-mounted ListenableBuilder (on a
    // screen below this one, or a sibling tab) request a build mid-build
    // (setState/markNeedsBuild called during build).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _wardrobeController.load();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search
      ..removeListener(_onSearch)
      ..dispose();
    super.dispose();
  }

  void _onSearch() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _reload);
  }

  void _reload() {
    _wardrobeController.load(search: _search.text.trim(), category: _filter);
  }

  /// Applies the advanced filter state to the loaded items.
  List<ClothingItem> _applyAdvancedFilters(List<ClothingItem> items) {
    var out = items.where((item) {
      if (_colorFilters.isNotEmpty &&
          !_colorFilters.any(
            (c) => item.color.toLowerCase().contains(c.toLowerCase()),
          )) {
        return false;
      }
      if (_seasonFilters.isNotEmpty &&
          !_seasonFilters.any(
            (v) => item.season.toLowerCase() == v.toLowerCase(),
          )) {
        return false;
      }
      if (_formalityFilters.isNotEmpty &&
          !_formalityFilters.any(
            (v) => item.formality.toLowerCase() == v.toLowerCase(),
          )) {
        return false;
      }
      return true;
    }).toList();
    switch (_sort) {
      case 'mostWorn':
        out.sort((a, b) => b.timesWorn.compareTo(a.timesWorn));
      case 'az':
        out.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
    }
    return out;
  }

  void _openFilterSheet(List<ClothingItem> items) {
    final colors = <String>{
      for (final i in items)
        if (i.color.trim().isNotEmpty) i.color.trim(),
    }.toList()
      ..sort();
    final seasons = <String>{
      for (final i in items)
        if (i.season.trim().isNotEmpty) i.season.trim(),
    }.toList()
      ..sort();
    final formalities = <String>{
      for (final i in items)
        if (i.formality.trim().isNotEmpty) i.formality.trim(),
    }.toList()
      ..sort();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            Widget chips(
              String title,
              List<String> options,
              Set<String> selected,
            ) =>
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.label),
                    const SizedBox(height: Insets.sm),
                    Wrap(
                      spacing: Insets.sm,
                      runSpacing: Insets.sm,
                      children: [
                        for (final o in options)
                          SwChip(
                            label: o,
                            selected: selected.contains(o),
                            tone: SwChipTone.tinted,
                            dense: true,
                            onTap: () => setSheet(() {
                              if (!selected.remove(o)) selected.add(o);
                            }),
                          ),
                      ],
                    ),
                  ],
                );
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Insets.gutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                            child: Text(AppLocalizations.of(sheetContext).filters,
                                style: AppText.h4)),
                        TextButton(
                          onPressed: () => setSheet(() {
                            _colorFilters.clear();
                            _seasonFilters.clear();
                            _formalityFilters.clear();
                            _sort = 'newest';
                          }),
                          child: Text(
                              AppLocalizations.of(sheetContext).clearAll),
                        ),
                      ],
                    ),
                    if (colors.isNotEmpty) ...[
                      chips(AppLocalizations.of(sheetContext).filterColor, colors, _colorFilters),
                      const SizedBox(height: Insets.lg),
                    ],
                    if (seasons.isNotEmpty) ...[
                      chips(AppLocalizations.of(sheetContext).filterSeason, seasons, _seasonFilters),
                      const SizedBox(height: Insets.lg),
                    ],
                    if (formalities.isNotEmpty) ...[
                      chips(AppLocalizations.of(sheetContext).filterFormality, formalities, _formalityFilters),
                      const SizedBox(height: Insets.lg),
                    ],
                    Text(AppLocalizations.of(sheetContext).sortBy, style: AppText.label),
                    const SizedBox(height: Insets.sm),
                    Wrap(
                      spacing: Insets.sm,
                      runSpacing: Insets.sm,
                      children: [
                        for (final (value, label) in [
                          ('newest', AppLocalizations.of(sheetContext).sortNewest),
                          ('mostWorn', AppLocalizations.of(sheetContext).sortMostWorn),
                          ('az', AppLocalizations.of(sheetContext).sortAz),
                        ])
                          SwChip(
                            label: label,
                            selected: _sort == value,
                            tone: SwChipTone.tinted,
                            dense: true,
                            onTap: () => setSheet(() => _sort = value),
                          ),
                      ],
                    ),
                    const SizedBox(height: Insets.xl),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          setState(() {});
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(AppLocalizations.of(sheetContext).applyFilters),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).then((_) => setState(() {}));
  }

  Future<void> _openAdd() async {
    await Navigator.of(context).pushNamed(Routes.addClothing);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return SwScreen(
      child: Stack(children: [
       Positioned.fill(child: ListenableBuilder(
        listenable: Listenable.merge([
          _wardrobeController,
          _backendStatus,
        ]),
        builder: (context, _) {
          final rawItems = _wardrobeController.items;
          final items = _applyAdvancedFilters(rawItems);
          return Column(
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              AppLocalizations.of(context).piecesCount(
                                  _wardrobeController.items.length),
                              style: AppText.overline.copyWith(letterSpacing: 2.4, color: AppColors.textSecondary)),
                          const SizedBox(height: 6),
                          Text(AppLocalizations.of(context).yourPieces,
                              style: AppText.h1.copyWith(fontSize: 40, height: 1.0, letterSpacing: -1.4)),
                        ],
                      ),
                    ),
                    SwIconButton(
                      icon: SwIconButtonKind.filter,
                      onTap: () => _openFilterSheet(rawItems),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Insets.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
                child: _SearchField(controller: _search),
              ),
              const SizedBox(height: Insets.md),
              _FilterBar(
                filters: _wardrobeController.filters,
                selected: _filter,
                onSelect: (v) {
                  setState(() => _filter = v);
                  _reload();
                },
              ),
              const SizedBox(height: Insets.lg),
              Expanded(
                child: _wardrobeController.loading && items.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation(
                            AppColors.primary,
                          ),
                        ),
                      )
                    : items.isEmpty
                        ? _EmptyWardrobe(query: _search.text)
                        : RefreshIndicator(
                            color: AppColors.primary,
                            onRefresh: () async => _reload(),
                            child: _StaggerGrid(items: items, onOpen: _reload),
                          ),
              ),
            ],
          );
        },
      )),
      Positioned(
        right: 22,
        bottom: 96,
        child: GestureDetector(
          onTap: _openAdd,
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.brand,
              boxShadow: const [BoxShadow(color: Color(0x80FF6B8A), blurRadius: 22, offset: Offset(0, 8))],
            ),
            child: const Icon(Icons.add_rounded, color: AppColors.onPrimary, size: 30),
          ),
        ),
      ),
      ]),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      style: AppText.field,
      cursorColor: AppColors.primary,
      decoration: InputDecoration(
        hintText: AppLocalizations.of(context).searchWardrobe,
        hintStyle: AppText.fieldHint,
        prefixIcon: const Padding(
          padding: EdgeInsetsDirectional.only(start: Insets.lg, end: Insets.md),
          child: SwIconView(
            SwIcon.search,
            size: 18,
            color: AppColors.textTertiary,
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Insets.lg,
          vertical: Insets.lg,
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.selected,
    required this.onSelect,
  });

  final List<String> filters;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
        physics: const BouncingScrollPhysics(),
        itemCount: filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: Insets.sm),
        itemBuilder: (context, i) {
          final label = filters[i];
          return SwChip(
            label: label,
            selected: label == selected,
            onTap: () => onSelect(label),
          );
        },
      ),
    );
  }
}

class _StaggerGrid extends StatelessWidget {
  const _StaggerGrid({required this.items, required this.onOpen});

  final List<ClothingItem> items;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final left = <int>[for (var i = 0; i < items.length; i += 2) i];
    final right = <int>[for (var i = 1; i < items.length; i += 2) i];
    Widget col(List<int> idx, double top) => Expanded(
          child: Column(
            children: [
              SizedBox(height: top),
              for (final i in idx)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _GridCell(
                    index: i,
                    item: items[i],
                    onOpen: onOpen,
                    height: i % 4 < 2 ? 210 : 176,
                  ),
                ),
            ],
          ),
        );
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(Insets.gutter, 0, Insets.gutter, 120),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [col(left, 0), const SizedBox(width: 14), col(right, 34)],
      ),
    );
  }
}

class _GridCell extends StatelessWidget {
  const _GridCell({required this.item, required this.onOpen, required this.index, required this.height});

  final ClothingItem item;
  final VoidCallback onOpen;
  final int index;
  final double height;

  void _open(BuildContext context) {
    final box = context.findRenderObject() as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    Navigator.of(context)
        .push(_ExpandRoute(item: item, from: origin))
        .then((_) => onOpen());
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 500 + (index.clamp(0, 8)) * 90),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, 40 * (1 - t)), child: child),
      ),
      child: GestureDetector(
        onTap: () => _open(context),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            color: const Color(0x17FFFFFF),
            border: Border.all(color: const Color(0x2EFFFFFF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: height - 56,
                width: double.infinity,
                child: SwProductImage(image: item.image, radius: 20),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.labelStrong.copyWith(fontSize: 12.5)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 1, 4, 2),
                child: Text(item.meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(fontSize: 10.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card grows from its grid position to the full screen (container transform).
class _ExpandRoute extends PageRouteBuilder<void> {
  _ExpandRoute({required ClothingItem item, required Rect from})
      : super(
          settings: RouteSettings(name: Routes.itemDetail, arguments: item),
          transitionDuration: const Duration(milliseconds: 620),
          reverseTransitionDuration: const Duration(milliseconds: 480),
          opaque: false,
          pageBuilder: (_, _, _) => ItemDetailScreen(item: item),
          transitionsBuilder: (ctx, anim, sec, child) {
            final t = CurvedAnimation(
                parent: anim,
                curve: Curves.easeInOutCubicEmphasized,
                reverseCurve: Curves.easeInOutCubic);
            return AnimatedBuilder(
              animation: t,
              builder: (ctx, _) {
                final size = MediaQuery.of(ctx).size;
                final rect = Rect.lerp(from, Offset.zero & size, t.value)!;
                final r = 26 * (1 - t.value);
                final content = ((t.value - 0.35) / 0.65).clamp(0.0, 1.0);
                return Stack(children: [
                  Positioned.fill(
                    child: ColoredBox(color: Color.fromRGBO(10, 4, 20, 0.7 * t.value.clamp(0.0, 1.0))),
                  ),
                  Positioned.fromRect(
                    rect: rect,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(r),
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minWidth: size.width,
                        maxWidth: size.width,
                        minHeight: size.height,
                        maxHeight: size.height,
                        child: Opacity(
                          opacity: content,
                          child: AuroraBackdrop(child: child),
                        ),
                      ),
                    ),
                  ),
                ]);
              },
            );
          },
        );
}

class _EmptyWardrobe extends StatelessWidget {
  const _EmptyWardrobe({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Insets.xxxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SwIconBadge(
              icon: SwIcon.shirt,
              size: 64,
              iconSize: 28,
              circle: true,
            ),
            const SizedBox(height: Insets.lg),
            Text(
              query.isEmpty
                  ? AppLocalizations.of(context).nothingHereYet
                  : AppLocalizations.of(context).noMatches,
              style: AppText.h4,
            ),
            const SizedBox(height: Insets.sm),
            Text(
              query.isEmpty
                  ? AppLocalizations.of(context).addToFillCategory
                  : AppLocalizations.of(context).tryDifferentSearch,
              textAlign: TextAlign.center,
              style: AppText.body,
            ),
          ],
        ),
      ),
    );
  }
}
