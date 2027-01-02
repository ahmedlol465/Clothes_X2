import 'package:flutter/material.dart';

import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../app.dart';
import '../../data/app_state.dart';
import '../../data/controllers/account_controller.dart';
import '../home/home_screen.dart';
import '../outfits/outfits_screen.dart';
import '../profile/profile_screen.dart';
import '../stylist/stylist_desk_screen.dart' as desk;
import '../wardrobe/wardrobe_screen.dart';

/// The five destinations of the bottom navigation bar.
enum ShellTab { home, wardrobe, stylist, outfits, profile }

/// Height of the floating pill itself, and the gap under it.
const double kSwNavBarHeight = 60;
const double kSwNavBarMargin = 14;

/// Space the tab bar occupies at the bottom of a screen, including the device
/// safe area and a small breathing gap.
///
/// Every scrollable page has to end above the bar rather than behind it, so
/// [SwScreen] adds exactly this much bottom padding while the bar is visible.
double swNavBarSpace(BuildContext context) =>
    kSwNavBarHeight +
    kSwNavBarMargin +
    MediaQuery.paddingOf(context).bottom +
    12;

/// Publishes [swNavBarSpace] to the pages inside the shell.
///
/// Pages outside the shell (login, onboarding, splash) inherit nothing and get
/// zero, so their layout is unchanged. The value drops to zero while a detail
/// route has hidden the bar, which keeps pushed screens from ending in a gap.
class NavInsetScope extends InheritedWidget {
  const NavInsetScope({super.key, required this.space, required super.child});

  final double space;

  static double spaceOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavInsetScope>()?.space ?? 0;

  /// Same value without subscribing, for use in callbacks and toast helpers.
  static double readOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<NavInsetScope>()?.space ?? 0;

  @override
  bool updateShouldNotify(NavInsetScope oldWidget) => space != oldWidget.space;
}

/// Safety net for [navHidden]: when a detail route that hid the tab bar is
/// popped or removed, show the bar again even if the page's own dispose()
/// somehow did not (e.g. a first-frame race). ItemDetailScreen still writes
/// navHidden itself; this observer only ever clears it.
class _NavGuardObserver extends NavigatorObserver {
  void _clear(Route<dynamic> route) {
    if (route.settings.name == Routes.itemDetail) navHidden.value = false;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _clear(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _clear(route);
}

/// Bottom navigation host.
///
/// Each tab owns an independent [Navigator] so pushed detail screens keep their
/// own history while the user moves between destinations.
///
/// The whole shell is gated on a live session: a signed-out user (for example
/// after the token was rejected server-side) is bounced to Login, and the
/// shell route is removed from the stack behind them.
class MainShell extends StatefulWidget {
  const MainShell._({
    required this.initialTab,
    required this.accountController,
  });

  factory MainShell({
    Key? key,
    ShellTab initialTab = ShellTab.home,
    AccountController? accountController,
  }) {
    return MainShell._(
      initialTab: initialTab,
      accountController: accountController ?? AppState.instance.accountController,
    );
  }

  final ShellTab initialTab;
  final AccountController accountController;

  @override
  State<MainShell> createState() => _MainShellState();
}

/// Detail pages set this to slide the floating nav away.
final ValueNotifier<bool> navHidden = ValueNotifier<bool>(false);

class _MainShellState extends State<MainShell> {
  late ShellTab _tab = widget.initialTab;

  late final Map<ShellTab, GlobalKey<NavigatorState>> _keys = {
    for (final tab in ShellTab.values) tab: GlobalKey<NavigatorState>(),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _requireAuth());
  }

  /// Sends unauthenticated visitors back to Login without leaving the shell
  /// behind them in the back stack.
  void _requireAuth() {
    if (!mounted || widget.accountController.isAuthenticated) return;
    Navigator.of(context).pushNamedAndRemoveUntil(Routes.login, (_) => false);
  }

  void _select(ShellTab tab) {
    if (tab == _tab) {
      // Tapping the active tab pops that stack back to its root.
      _keys[tab]?.currentState?.popUntil((route) => route.isFirst);
      // Back at the root: the tab bar must be visible again, whatever leaked.
      navHidden.value = false;
      return;
    }
    setState(() => _tab = tab);
    // The tabs stay alive, so a screen's first load only happens once. Coming
    // back to the wardrobe is exactly when it can be stale (a piece added from
    // Home, another device, or a deploy), so refresh it on entry.
    if (tab == ShellTab.wardrobe) {
      AppState.instance.wardrobeController.load();
    }
    // Reflect the destination tab's own stack depth.
    navHidden.value = _keys[tab]?.currentState?.canPop() ?? false;
  }

  void _goToRoot() {
    _keys[_tab]?.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final nav = _keys[_tab]?.currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
        } else if (_tab != ShellTab.home) {
          setState(() => _tab = ShellTab.home);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: ValueListenableBuilder<bool>(
          valueListenable: navHidden,
          builder: (context, hidden, child) => NavInsetScope(
            space: hidden ? 0 : swNavBarSpace(context),
            child: child!,
          ),
          child: Stack(
          children: [
            for (final tab in ShellTab.values)
              Offstage(
                offstage: _tab != tab,
                child: TickerMode(
                  enabled: _tab == tab,
                  child: _TabNavigator(
                    navigatorKey: _keys[tab]!,
                    tab: tab,
                    onOpenTab: _select,
                    onOpenRoot: _goToRoot,
                  ),
                ),
              ),
          ],
        ),
        ),
        bottomNavigationBar: ValueListenableBuilder<bool>(
          valueListenable: navHidden,
          builder: (context, hidden, _) => AnimatedSlide(
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            offset: hidden ? const Offset(0, 1.6) : Offset.zero,
            child: SwBottomNav(current: _tab, onSelect: _select),
          ),
        ),
      ),
    );
  }
}

class _TabNavigator extends StatelessWidget {
  const _TabNavigator({
    required this.navigatorKey,
    required this.tab,
    required this.onOpenTab,
    required this.onOpenRoot,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final ShellTab tab;
  final ValueChanged<ShellTab> onOpenTab;
  final VoidCallback onOpenRoot;

  Widget _root() => switch (tab) {
    ShellTab.home => HomeScreen(onOpenTab: onOpenTab),
    ShellTab.wardrobe => WardrobeScreen(),
    ShellTab.stylist => const desk.StylistDeskScreen(),
    ShellTab.outfits => OutfitsScreen(),
    ShellTab.profile => ProfileScreen(),
  } as Widget;

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: navigatorKey,
      // Each Navigator needs its OWN observer instance: the framework
        // asserts `observer.navigator == null` when one observer object is
        // handed to more than one Navigator (debug red screen on tab switch).
        observers: [_NavGuardObserver()],
      onGenerateRoute: (settings) {
        if (settings.name == null ||
            settings.name == Navigator.defaultRouteName) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => _root(),
          );
        }
        return resolveAppRoute(settings) ??
            MaterialPageRoute(settings: settings, builder: (_) => _root());
      },
    );
  }
}

/// The persistent five item tab bar.
class SwBottomNav extends StatelessWidget {
  const SwBottomNav({super.key, required this.current, required this.onSelect});

  final ShellTab current;
  final ValueChanged<ShellTab> onSelect;

  static const List<(ShellTab, SwIcon, String)> _items = [
    (ShellTab.home, SwIcon.home, 'Home'),
    (ShellTab.wardrobe, SwIcon.shirt, 'Wardrobe'),
    (ShellTab.stylist, SwIcon.sparkle, 'AI Stylist'),
    (ShellTab.outfits, SwIcon.layers, 'Outfits'),
    (ShellTab.profile, SwIcon.user, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: const Color(0xE60E1422),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0x38FFFFFF)),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10)),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final (tab, icon, label) in _items)
                _NavItem(
                  icon: icon,
                  label: label,
                  active: tab == current,
                  onTap: () => onSelect(tab),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final SwIcon icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.onPrimary : AppColors.textSecondary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        height: 44,
        padding: EdgeInsets.symmetric(horizontal: active ? 16 : 11),
        decoration: BoxDecoration(
          gradient: active ? AppColors.brand : null,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwIconView(icon, size: 20, color: color, strokeWidth: 1.7),
            AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              child: active
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(start: 6),
                      child: Text(label.replaceFirst('AI ', ''),
                          maxLines: 1,
                          style: AppText.navLabelActive.copyWith(color: AppColors.onPrimary, fontSize: 12)),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
