import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartwardrobe/features/stylist/outfit_fan.dart';

Widget _board(int n) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 220,
            height: 260,
            child: OutfitMosaic(
              pieces: [
                for (var i = 0; i < n; i++) FanPiece(label: 'Piece ${i + 1}'),
              ],
            ),
          ),
        ),
      ),
    );

void main() {
  // v4.6: every piece the backend returns is shown, with no empty slot, for
  // 3, 4, 5 and 6 pieces (4 used to leave a blank tile, 6 lost a piece).
  for (final n in [3, 4, 5, 6]) {
    testWidgets('mosaic shows all $n pieces', (t) async {
      await t.pumpWidget(_board(n));
      await t.pump();
      expect(find.textContaining('Piece'), findsNWidgets(n));
      expect(t.takeException(), isNull);
    });
  }
}
