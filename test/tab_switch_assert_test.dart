import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartwardrobe/core/api/api_client.dart';
import 'package:smartwardrobe/core/api/smartwardrobe_api.dart';
import 'package:smartwardrobe/data/backend_status.dart';
import 'package:smartwardrobe/data/controllers/account_controller.dart';
import 'package:smartwardrobe/features/shell/main_shell.dart';

class _FakeAccount extends AccountController {
  _FakeAccount()
      : super(
          client: ApiClient(),
          api: SmartWardrobeApi(ApiClient()),
          status: BackendStatus(),
        );
  @override
  bool get isAuthenticated => true;
}

/// Regression: switching bottom-nav tabs in debug threw red-screen
/// assertions ("_elements.contains(element)" / observer already attached /
/// setState during build) on every tab except Home.
void main() {
  testWidgets('switching across all five tabs never asserts', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: MainShell(accountController: _FakeAccount())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // The nav items are the five GestureDetectors inside SwBottomNav, in
    // ShellTab order: home, wardrobe, stylist, outfits, profile.
    Finder navItem(int i) => find
        .descendant(
          of: find.byType(SwBottomNav),
          matching: find.byType(GestureDetector),
        )
        .at(i);

    const tabs = ['home', 'wardrobe', 'stylist', 'outfits', 'profile'];
    // Order chosen to hit every tab, including repeat visits.
    for (final i in [1, 2, 3, 4, 0, 2, 3, 1, 4, 0]) {
      await tester.tap(navItem(i), warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // Drain exceptions after every switch so one bad tab cannot mask the
      // next, and fail on anything that is not a cosmetic layout overflow.
      Object? e;
      while ((e = tester.takeException()) != null) {
        final msg = e.toString();
        expect(
          msg.contains('RenderFlex overflowed'),
          isTrue,
          reason: 'tab=${tabs[i]}: $msg',
        );
        // ignore: avoid_print
        print('OVERFLOW-ON-TAB=' + tabs[i]);
      }
    }
  });
}
