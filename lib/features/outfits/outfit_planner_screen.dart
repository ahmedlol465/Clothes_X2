import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

import '../../app.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../data/app_state.dart';
import '../../data/assets.dart';
import '../../data/controllers/planner_controller.dart';
import '../../data/models.dart';

/// Frame 18 - week strip plus the recommended look for each day.
///
/// The week loads from the backend (`GET /planner/weekly`).
class OutfitPlannerScreen extends StatefulWidget {
  const OutfitPlannerScreen._(this._plannerController);

  factory OutfitPlannerScreen({Key? key, PlannerController? plannerController}) {
    return OutfitPlannerScreen._(
      plannerController ?? AppState.instance.plannerController,
    );
  }

  final PlannerController _plannerController;

  @override
  State<OutfitPlannerScreen> createState() => _OutfitPlannerScreenState();
}

class _OutfitPlannerScreenState extends State<OutfitPlannerScreen> {
  // Default to today's column (Monday = 0).
  int _selected = DateTime.now().weekday - 1;

  /// One key per day card so tapping a day can scroll its card into view.
  final List<GlobalKey> _cardKeys = List.generate(7, (_) => GlobalKey());

  /// Scroll position of the day strip, so the selected day is always visible.
  final ScrollController _stripController = ScrollController();

  @override
  void initState() {
    super.initState();
    widget._plannerController.loadWeek();
  }

  @override
  void dispose() {
    _stripController.dispose();
    super.dispose();
  }

  /// Selects a day, then brings that day's recommendation up under the strip.
  /// A highlight with nothing scrolling is what made the strip feel dead.
  void _selectDay(int index, {bool scrollToCard = true}) {
    setState(() => _selected = index);
    if (!scrollToCard) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _cardKeys[index].currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: 0.05,
      );
    });
  }

  /// The filter used to be decoration. It now re-plans the week for a chosen
  /// occasion, which is the only thing a week view can usefully be filtered by.
  Future<void> _pickOccasion() async {
    final l10n = AppLocalizations.of(context);
    final occasions = {
      l10n.occasionEveryday: 'casual',
      l10n.occasionWork: 'work',
      l10n.occasionFormal: 'formal',
      l10n.occasionDateNight: 'date',
      l10n.occasionSport: 'sport',
    };
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Insets.gutter,
                0,
                Insets.gutter,
                Insets.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.planWeekFor, style: AppText.h4),
                  const SizedBox(height: 4),
                  Text(
                    l10n.planReplacesWeek,
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            for (final e in occasions.entries)
              ListTile(
                title: Text(e.key, style: AppText.body),
                onTap: () => Navigator.of(ctx).pop(e.value),
              ),
            const SizedBox(height: Insets.sm),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    await widget._plannerController.replanWeek(choice);
  }

  List<PlanDay> get _week => [
        for (final d in widget._plannerController.week)
          PlanDay(
            weekday: '${d['weekday'] ?? ''}',
            date: '${d['date'] ?? ''}',
            occasion: '${d['occasion'] ?? ''}',
            outfitName: '${d['outfitName'] ?? ''}',
            image: '${d['image'] ?? Img.outfitFlatlayBeige}',
            isToday: d['isToday'] as bool? ?? false,
          ),
      ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget._plannerController,
      builder: (context, _) {
        final week = _week;
        // The first build runs while loadWeek() is still in flight; an empty
        // week makes clamp(0, -1) throw "Invalid argument(s): 0". Show a
        // loading state instead of crashing the whole tab.
        if (week.isEmpty) {
          return SwScreen(
            child: Column(
              children: [
                SwAppBar(
                  title: AppLocalizations.of(context).plannerTitle,
                  subtitle: AppLocalizations.of(context).plannerSubtitle,
                ),
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: Insets.md),
                        Text(AppLocalizations.of(context).planningWeek),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        final selected = _selected.clamp(0, week.length - 1);
        return SwScreen(
          scroll: true,
          padding: const EdgeInsets.only(bottom: Insets.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwAppBar(
                title: AppLocalizations.of(context).plannerTitle,
                subtitle: AppLocalizations.of(context).plannerSubtitle,
                trailing: SwIconButton(
                  icon: SwIconButtonKind.filter,
                  onTap: _pickOccasion,
                ),
              ),
              const SizedBox(height: Insets.lg),
              _WeekStrip(
                week: week,
                selected: selected,
                controller: _stripController,
                onSelect: _selectDay,
              ),
              const SizedBox(height: Insets.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
                child: Text('Weekly Recommendations', style: AppText.h4),
              ),
              const SizedBox(height: Insets.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
                child: Column(
                  children: [
                    for (final (i, day) in week.indexed) ...[
                      _DayCard(
                        key: _cardKeys[i],
                        day: day,
                        onUse: () => Navigator.of(context).pushNamed(Routes.perfectMatch),
                      ),
                      const SizedBox(height: Insets.md),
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

/// Mon - Sun selector; the active day is filled with the brand purple.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.week,
    required this.selected,
    required this.onSelect,
    required this.controller,
  });

  final List<PlanDay> week;
  final int selected;
  final ValueChanged<int> onSelect;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Seven days fit at phone width when the chips share the space evenly,
        // so the last day is never cut off. Narrower screens scroll instead,
        // and the strip keeps the selected day in view.
        const gap = Insets.sm;
        final available = constraints.maxWidth - Insets.gutter * 2;
        final chipWidth = ((available - gap * (week.length - 1)) / week.length)
            .clamp(38.0, 52.0);
        final fits = chipWidth * week.length + gap * (week.length - 1) <=
            available;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!controller.hasClients || fits) return;
          final target = (selected * (chipWidth + gap)).clamp(
            0.0,
            controller.position.maxScrollExtent,
          );
          controller.animateTo(
            target,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          );
        });
        return SizedBox(
      height: 68,
      child: ListView.separated(
        controller: controller,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
        physics: fits
            ? const NeverScrollableScrollPhysics()
            : const BouncingScrollPhysics(),
        itemCount: week.length,
        separatorBuilder: (_, _) => const SizedBox(width: gap),
        itemBuilder: (context, i) {
          final day = week[i];
          final active = i == selected;

          return GestureDetector(
            onTap: () => onSelect(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: chipWidth,
              padding: const EdgeInsets.symmetric(vertical: Insets.sm),
              decoration: BoxDecoration(
                color: active ? AppColors.primary : AppColors.surface,
                borderRadius: Radii.tileRadius,
                border: Border.all(
                  color: active ? AppColors.primary : AppColors.border,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    day.weekday,
                    style: AppText.overline.copyWith(
                      fontSize: 9,
                      letterSpacing: 0,
                      color: active ? Colors.white : AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    day.date,
                    style: AppText.cardTitle.copyWith(
                      fontSize: 15,
                      color: active ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
        );
      },
    );
  }
}

/// Recommendation card for one day of the week.
class _DayCard extends StatelessWidget {
  const _DayCard({super.key, required this.day, required this.onUse});

  final PlanDay day;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final title = day.isToday ? '${day.weekday} (Today)' : day.weekday;

    return SwCard(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.cardTitle),
                    const SizedBox(height: 2),
                    Text(day.occasion, style: AppText.caption),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Insets.md,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: Radii.pillRadius,
                ),
                child: Text(
                  AppLocalizations.of(context).recommended,
                  style: AppText.labelStrong.copyWith(
                    color: AppColors.primary,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: SwProductImage(image: day.image, radius: Radii.sm),
              ),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      day.outfitName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodyStrong,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppLocalizations.of(context).styledFromPieces,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: onUse,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              textStyle: AppText.button,
              shape: const RoundedRectangleBorder(
                borderRadius: Radii.pillRadius,
              ),
            ),
            child: Text(AppLocalizations.of(context).useThisOutfit),
          ),
        ],
      ),
    );
  }
}
