import 'dart:io';

import 'package:ace_count/features/counter/practice_counter_screen.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump.dart';

void main() {
  // The test font is much wider than a real one, and this is about what fits
  // on a phone. In a file of its own, as a loaded font stays loaded.
  setUpAll(() async {
    final font = File(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
      'material_fonts/Roboto-Regular.ttf',
    ).readAsBytesSync();
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.sublistView(font)));
    await loader.load();
  });

  for (final size in const [Size(320, 568), Size(844, 390)]) {
    testWidgets('all numbers are in view at ${size.width.toInt()}x'
        '${size.height.toInt()}', (tester) async {
      await pumpScreen(tester, const PracticeCounterScreen(), size: size);
      for (final finder in [
        find.text('Decks left'),
        find.text('Cards seen 0 of 52'),
        find.byType(CountReadout),
      ]) {
        expect(finder.hitTestable(), findsOneWidget);
        expect(
          tester.getRect(finder).bottom,
          lessThanOrEqualTo(size.height - 8),
        );
      }
    });
  }
}
