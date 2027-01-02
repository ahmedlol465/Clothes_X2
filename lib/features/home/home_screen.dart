
import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/app_copy.dart';
import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../data/app_state.dart';
import '../../data/controllers/account_controller.dart';
import '../../data/controllers/outfits_controller.dart';
import '../../data/controllers/planner_controller.dart';
import '../../data/controllers/wardrobe_controller.dart';
import '../../data/backend_status.dart';
import '../../data/models.dart';
import '../shell/main_shell.dart';
import '../stylist/outfit_fan.dart';
import '../../l10n/app_localizations.dart';
import 'home_hero.dart';

/// Frame 7 - the dashboard shown after sign in.
///
/// The hero outfit and weather load from the backend
/// (`GET /outfits/recommended`, `GET /weather/current`). Nothing is invented
/// when those calls fail; the cards show an honest empty state.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenTab,
    this.outfitsController,
    this.wardrobeController,
    this.plannerController,
    this.accountController,
    this.backendStatus,
  });

  final ValueChanged<ShellTab> onOpenTab;
  final OutfitsController? outfitsController;
  final WardrobeController? wardrobeController;
  final PlannerController? plannerController;
  final AccountController? accountController;
  final BackendStatus? backendStatus;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final OutfitsController _outfitsController;

  /// Look whose images we already kicked off a precache for this session.
  String? _precachedLookKey;

  /// Preload the hero look's photos as soon as the outfit payload arrives,
  /// so the mosaic fades in instead of popping tile by tile over a slow
  /// connection.
  void _precacheLookImages(BuildContext context, Outfit? look) {
    if (look == null) return;
    final key = '${look.id}|${look.name}|${look.createdAt ?? ''}';
    if (key == _precachedLookKey) return;
    _precachedLookKey = key;
    final urls = <String>{
      if (SwPhoto.isRemote(look.image)) look.image,
      for (final item in look.items)
        if (SwPhoto.isRemote(item.image)) item.image,
    };
    if (urls.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final url in urls) {
        precacheImage(NetworkImage(url), context);
      }
    });
  }
  late final WardrobeController _wardrobeController;
  late final PlannerController _plannerController;
  late final AccountController _accountController;
  late final BackendStatus _backendStatus;

  @override
  void initState() {
    super.initState();
    _outfitsController = widget.outfitsController ?? AppState.instance.outfitsController;
    _wardrobeController = widget.wardrobeController ?? AppState.instance.wardrobeController;
    _plannerController = widget.plannerController ?? AppState.instance.plannerController;
    _accountController = widget.accountController ?? AppState.instance.accountController;
    _backendStatus = widget.backendStatus ?? AppState.instance.backendStatus;
    _outfitsController.loadToday();
    _wardrobeController.load();
    _plannerController.loadEvents();
    // Cheap check for order status changes, so the badge on Home is current.
    AppState.instance.notificationsController.refresh();
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyOnboarding());
  }

  /// Pre-select today's occasion from the 3-tap onboarding answers; ask
  /// the questions once when he has not answered yet.
  Future<void> _applyOnboarding() async {
    try {
      final ob = await AppState.instance.shopController.api.onboarding();
      if (!mounted) return;
      final defaultOccasion = ob?['defaultOccasion'];
      if (defaultOccasion is String && defaultOccasion.isNotEmpty) {
        _outfitsController.todayOccasion = defaultOccasion;
        _refreshToday();
        return;
      }
      if (ob == null) await _showOnboardingSheet();
    } catch (_) {
      // Onboarding is a nicety, never a blocker for the home screen.
    }
  }

  void _refreshToday() {
    setState(() {
      _outfitsController.loadToday();
    });
  }

  /// The chips are (value, label) pairs so the label can be translated while
  /// the value the app sends stays the same in every language.
  List<(String, String)> _occasionChoices(AppLocalizations l10n) => [
        ('casual', l10n.occasionCasual),
        ('work', l10n.occasionWork),
        ('smart casual', l10n.occasionSmartCasual),
        ('formal', l10n.occasionFormalWear),
        ('date', l10n.occasionDate),
      ];

  Future<void> _showOnboardingSheet() async {
    if (!mounted) return;
    String? usualDay;
    String? formalDays;
    await showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          // Extra bottom room: the floating tab bar (60 + 14 inset) overlaps
          // modal sheets on the home tab, plus the Android system nav bar.
          padding: EdgeInsets.fromLTRB(
            Insets.lg,
            Insets.lg,
            Insets.lg,
            Insets.lg + 88 + MediaQuery.of(ctx).viewPadding.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppLocalizations.of(ctx).twoQuickQuestions, style: AppText.h4),
              const SizedBox(height: Insets.md),
              Text(AppLocalizations.of(ctx).usualDayQuestion, style: AppText.cardTitle),
              Wrap(spacing: Insets.sm, children: [
                for (final e in const {
                  'University': 'university',
                  'Office': 'office',
                  'Remote': 'remote',
                  'Mixed': 'mixed',
                }.entries)
                  ChoiceChip(
                    label: Text(e.key),
                    selected: usualDay == e.value,
                    onSelected: (_) => setSheet(() => usualDay = e.value),
                  ),
              ]),
              const SizedBox(height: Insets.md),
              Text(AppLocalizations.of(ctx).formalDaysQuestion, style: AppText.cardTitle),
              Wrap(spacing: Insets.sm, children: [
                for (final e in const {
                  'Rarely': 'rarely',
                  'Sometimes': 'sometimes',
                  'Often': 'often',
                }.entries)
                  ChoiceChip(
                    label: Text(e.key),
                    selected: formalDays == e.value,
                    onSelected: (_) => setSheet(() => formalDays = e.value),
                  ),
              ]),
              const SizedBox(height: Insets.lg),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: usualDay == null || formalDays == null
                      ? null
                      : () => Navigator.of(ctx).pop(),
                  child: Text(AppLocalizations.of(ctx).done),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (usualDay == null || formalDays == null) return;
    try {
      final saved = await AppState.instance.shopController.api
          .saveOnboarding(usualDay!, formalDays!);
      final occ = saved['defaultOccasion'];
      if (occ is String && occ.isNotEmpty) {
        _outfitsController.todayOccasion = occ;
      }
    } catch (_) {
      // Saved answers are a bonus; the Today row still works without them.
    }
    if (mounted) _refreshToday();
  }

  /// The five quick actions, in display order.
  List<Widget> _quickActions(BuildContext context) => [
    _QuickAction(
      icon: SwIcon.plus,
      label: AppLocalizations.of(context).addClothes,
      onTap: () => _push(context, Routes.addClothing),
    ),
    _QuickAction(
      icon: SwIcon.sparkle,
      label: AppLocalizations.of(context).aiStylist,
      onTap: () => widget.onOpenTab(ShellTab.stylist),
    ),
    _QuickAction(
      icon: SwIcon.calendar,
      label: AppLocalizations.of(context).planOutfit,
      onTap: () => _push(context, Routes.outfitPlanner),
    ),
    _QuickAction(
      icon: SwIcon.shirt,
      label: AppLocalizations.of(context).myWardrobe,
      onTap: () => widget.onOpenTab(ShellTab.wardrobe),
    ),
    _QuickAction(
      icon: SwIcon.bag,
      label: AppLocalizations.of(context).avatarStylist,
      onTap: () => _push(context, Routes.outfitStudio),
    ),
  ];

  void _push(BuildContext context, String routeName, {Object? arguments}) {
    Navigator.of(context).pushNamed(routeName, arguments: arguments);
  }

  /// Today's outfit as a piece board. Falls back to a demo look offline.
  FanLook _todayLook(Outfit? today) {
    if (today != null) {
      // Prefer the item images the backend resolved: local wardrobe ids can
      // lag or miss pieces the engine picked (accessories, rotated items).
      final fromPayload = [
        for (final it in today.items)
          if (it.image.trim().isNotEmpty)
            FanPiece(label: it.name, image: it.image),
      ];
      if (fromPayload.isNotEmpty) {
        return FanLook(
          id: today.id,
          name: today.name,
          match: today.match,
          pieces: fromPayload,
        );
      }
      final ids = today.itemIds ?? const <String>[];
      final items = [
        for (final id in ids)
          for (final w in _wardrobeController.items)
            if (w.id == id) w,
      ];
      if (items.isNotEmpty) {
        return FanLook(
          id: today.id,
          name: today.name,
          match: today.match,
          pieces: [for (final w in items) FanPiece(label: w.name, image: w.image)],
        );
      }
      // Last resort: the outfit's own cover image, so the hero is never empty.
      if (today.image.trim().isNotEmpty) {
        return FanLook(
          id: today.id,
          name: today.name,
          match: today.match,
          pieces: [FanPiece(label: today.name, image: today.image)],
        );
      }
    }
    return const FanLook(id: 'today', name: 'No look yet', match: 0, pieces: []);
  }

@override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _outfitsController,
        _wardrobeController,
        _plannerController,
        _accountController,
        _backendStatus,
      ]),
      builder: (context, _) {
        final profile = _accountController.profile;
        final today = _outfitsController.today;
        _precacheLookImages(context, today);
        final event = _plannerController.events.isEmpty
            ? null
            : _plannerController.events.first;
        return SwScreen(
          scroll: true,
          padding: const EdgeInsets.only(bottom: 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomeHero(
                name: profile?.name ?? '',
                look: _todayLook(today),
                weatherLine: _outfitsController.weather?['summary']?.toString(),
                onRetryWeather: _outfitsController.loadToday,
                onAvatar: () => widget.onOpenTab(ShellTab.profile),
                onNotifications: () => _push(context, Routes.notifications),
                unreadUpdates:
                    AppState.instance.notificationsController.unread,
                onWear: today == null
                    ? () => widget.onOpenTab(ShellTab.stylist)
                    : () => _push(context, Routes.perfectMatch, arguments: today),
                onMore: () => widget.onOpenTab(ShellTab.stylist),
                onModel: () => showModalBottomSheet<void>(
                  context: context,
                  backgroundColor: Colors.transparent,
                  isScrollControlled: true,
                  builder: (ctx) => ModelRenderSheet(api: _outfitsController.api),
                ),
              ),
              const SizedBox(height: Insets.md),
              // Today row: what is today for him? Pre-selected from the
              // onboarding answers; one tap re-dresses the day.
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.symmetric(
                    horizontal: Insets.gutter,
                  ),
                  children: [
                    for (final (value, label)
                        in _occasionChoices(AppLocalizations.of(context)))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: Insets.sm),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _outfitsController.todayOccasion
                                  .toLowerCase() ==
                              value,
                          onSelected: (_) {
                            _outfitsController.todayOccasion = value;
                            _refreshToday();
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Insets.sectionGap),

              // Quick actions ---------------------------------------------------
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppLocalizations.of(context).quickActions, style: AppText.h4),
                    const SizedBox(height: Insets.md),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        const gap = Insets.md;
                        final tileWidth = (constraints.maxWidth - gap) / 2;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final action in _quickActions(context))
                              SizedBox(
                                width: tileWidth,
                                height: tileWidth / 2.55,
                                child: action,
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: Insets.md),
                    if (event != null)
                      _UpcomingEvent(
                        event: event,
                        onTap: () => _push(context, Routes.outfitPlanner),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Insets.sectionGap),

              // Recently added -------------------------------------------------
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
                child: SwSectionHeader(
                  title: AppLocalizations.of(context).recentlyAdded,
                  actionLabel: AppLocalizations.of(context).seeAll,
                  onAction: () => widget.onOpenTab(ShellTab.wardrobe),
                ),
              ),
              const SizedBox(height: Insets.xs),
              if (_wardrobeController.items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
                  child: Text(AppCopy.emptyWardrobe, style: AppText.caption),
                )
              else
                RecentlyAddedRail(
                  items: _wardrobeController.items,
                  onTap: (item) =>
                      _push(context, Routes.itemDetail, arguments: item),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final SwIcon icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SwCard(
      padding: const EdgeInsets.symmetric(horizontal: Insets.md),
      onTap: onTap,
      child: Row(
        children: [
          SwIconBadge(icon: icon, size: 34, iconSize: 17),
          const SizedBox(width: Insets.sm),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.bodyStrong.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Highlighted next event card.
class _UpcomingEvent extends StatelessWidget {
  const _UpcomingEvent({required this.event, required this.onTap});

  final Map<String, dynamic> event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = '${event['title'] ?? AppLocalizations.of(context).upcomingEvent}';
    final when = '${event['startsAtRaw'] ?? event['startsAt'] ?? ''}';
    return SwCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Insets.md),
      child: Row(
        children: [
          const SwIconBadge(icon: SwIcon.calendar, size: 40, iconSize: 19),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.cardTitle),
                if (when.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(when, style: AppText.caption),
                ],
              ],
            ),
          ),
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
            ),
            child: const SwIconView(
              SwIcon.chevronRight,
              size: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal rail of newly catalogued garments.
class RecentlyAddedRail extends StatelessWidget {
  const RecentlyAddedRail({super.key, required this.items, required this.onTap});

  final List<ClothingItem> items;
  final void Function(ClothingItem) onTap;

  @override
  Widget build(BuildContext context) {
    final rail = items.take(4).toList();
    return SizedBox(
      height: 190,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
        physics: const BouncingScrollPhysics(),
        itemCount: rail.length,
        separatorBuilder: (_, _) => const SizedBox(width: Insets.md),
        itemBuilder: (context, i) {
          final ClothingItem item = rail[i];
          return GestureDetector(
            onTap: () => onTap(item),
            child: SizedBox(
              width: 132,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 132,
                    width: 132,
                    child: SwProductImage(image: item.image, radius: Radii.md),
                  ),
                  const SizedBox(height: Insets.sm),
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.labelStrong.copyWith(fontSize: 11),
                  ),
                  Text(
                    item.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.overline.copyWith(letterSpacing: 0),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
