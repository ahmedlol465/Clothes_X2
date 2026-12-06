import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartwardrobe/core/api/api_client.dart';
import 'package:smartwardrobe/core/api/smartwardrobe_api.dart';
import 'package:smartwardrobe/data/backend_status.dart';
import 'package:smartwardrobe/data/controllers/outfits_controller.dart';
import 'package:smartwardrobe/data/controllers/planner_controller.dart';
import 'package:smartwardrobe/data/models.dart';
import 'package:smartwardrobe/features/outfits/outfit_planner_screen.dart';
import 'package:smartwardrobe/features/outfits/outfits_screen.dart';
import 'package:smartwardrobe/features/travel/travel_planner_screen.dart';

/// Planner whose week never loads (first-frame state on a cold open).
class _FrozenPlanner extends PlannerController {
  _FrozenPlanner()
      : super(api: SmartWardrobeApi(ApiClient()), status: BackendStatus());

  @override
  Future<void> loadWeek() async {}

  void seedPacking(List<PackingEntry> entries) {
    packing = entries;
  }

  @override
  Future<void> loadPacking({String destination = 'Istanbul', int days = 7}) async {}
}

class _EmptyOutfits extends OutfitsController {
  _EmptyOutfits()
      : super(api: SmartWardrobeApi(ApiClient()), status: BackendStatus());

  @override
  Future<void> loadSaved() async {}
}

void main() {
  testWidgets('outfit planner with an empty week loads without throwing',
      (tester) async {
    // Regression: _selected.clamp(0, week.length - 1) threw
    // "Invalid argument(s): 0" while loadWeek() was in flight.
    await tester.pumpWidget(MaterialApp(
      home: OutfitPlannerScreen(plannerController: _FrozenPlanner()),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Planning your week…'), findsOneWidget);
  });

  testWidgets('saved outfits with nothing saved shows an empty state',
      (tester) async {
    // Regression: an empty saved list rendered as a blank dark hole.
    await tester.pumpWidget(MaterialApp(
      home: OutfitsScreen(outfitsController: _EmptyOutfits()),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('No saved outfits yet'), findsOneWidget);
  });

  testWidgets('travel planner groups packing by real category and toggles pack',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final planner = _FrozenPlanner()
      ..seedPacking(const [
        PackingEntry(name: 'Blazer', image: 'a', category: 'Outerwear'),
        PackingEntry(name: 'Tee', image: 'b', category: 'Tops'),
        PackingEntry(name: 'Sneakers', image: 'c', category: 'Shoes'),
        PackingEntry(name: 'Belt', image: 'd', category: 'Accessories'),
      ]);
    await tester.pumpWidget(MaterialApp(
      home: TravelPlannerScreen(plannerController: planner),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    // Regression: groups were positional (first pair = "Tops", ...), so
    // sneakers landed under Bottoms and the belt under Shoes.
    expect(find.text('Shoes (1)'), findsOneWidget);
    expect(find.text('Accessories (1)'), findsOneWidget);
    expect(find.text('Tops (1)'), findsOneWidget);
    expect(find.text('Outerwear (1)'), findsOneWidget);

    // Regression: packed cells were static text; tapping must toggle.
    expect(find.text('Packed'), findsNWidgets(4));
    await tester.ensureVisible(find.text('Belt'));
    await tester.pump();
    await tester.tap(find.text('Belt'));
    await tester.pump();
    expect(find.text('Packed'), findsNWidgets(3));
    expect(find.text('Tap to pack'), findsOneWidget);
  });
}
