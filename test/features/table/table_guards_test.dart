import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/table/table_felt.dart';
import 'package:ace_count/features/table/table_screen.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';
import 'table_support.dart';

const _sizes = [Size(390, 844), Size(320, 568), Size(844, 390)];
const _gaps = [80, 100, 160, 240, 320];

Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 40; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _press(WidgetTester t, String label) async {
  await t.ensureVisible(find.text(label));
  await t.tap(find.text(label));
  await _wait(t);
}

/// Two taps in the same place, [gap] milliseconds apart.
Future<void> _twice(WidgetTester t, String label, int gap) async {
  await t.ensureVisible(find.text(label));
  final at = t.getCenter(find.text(label));
  await t.tapAt(at);
  await t.pump();
  for (var ms = 0; ms < gap; ms += 20) {
    await t.pump(const Duration(milliseconds: 20));
  }
  await t.tapAt(at);
  await _wait(t);
}

void main() {
  group('a double tap', () {
    for (final size in _sizes) {
      final name = '${size.width.toInt()}x${size.height.toInt()}';
      testWidgets('on Next hand leaves the count check unanswered, $name', (
        t,
      ) async {
        for (final gap in _gaps) {
          final services = await pumpScreen(
            t,
            TablePage(createShoe: stacked('Tc Td 9h 9s')),
            size: size,
            reduceMotion: false,
            settings: const AppSettings(table: TableOptions(checkEvery: 1)),
          );
          await _press(t, 'Deal');
          await _press(t, 'Stand');
          await _twice(t, 'Next hand', gap);
          expect(find.text('What is the running count?'), findsOneWidget);
          expect(find.text('?'), findsOneWidget, reason: '$gap ms');
          expect(services.stats.table.checks, 0);
        }
      });

      testWidgets('on Now the true count still asks for it, $name', (t) async {
        for (final gap in _gaps) {
          await pumpScreen(
            t,
            TablePage(createShoe: stacked('Tc Td 9h 9s')),
            size: size,
            reduceMotion: false,
            settings: const AppSettings(table: TableOptions(checkEvery: 1)),
          );
          await _press(t, 'Deal');
          await _press(t, 'Stand');
          await _press(t, 'Next hand');
          await _press(t, '?');
          await _press(t, 'Submit');
          await _twice(t, 'Now the true count', gap);
          expect(find.text('What is the true count?'), findsOneWidget);
          expect(find.text('?'), findsOneWidget, reason: '$gap ms');
        }
      });

      testWidgets('at the cut card keeps the summary on screen, $name', (
        t,
      ) async {
        for (final gap in _gaps) {
          await pumpScreen(
            t,
            TablePage(
              createShoe: stacked('Tc Td 6h 9s', size: 12, penetration: 0.3),
            ),
            size: size,
            reduceMotion: false,
          );
          await _press(t, 'Deal');
          await _press(t, 'Stand');
          await _twice(t, 'Next hand', gap);
          expect(find.text('Shoe summary'), findsOneWidget, reason: '$gap ms');
          await _twice(t, 'Back to the table', gap);
          expect(find.text('Deal'), findsOneWidget, reason: '$gap ms');
        }
      });
    }
  });

  testWidgets('a count check cannot be sent before it is answered', (t) async {
    await pumpScreen(
      t,
      TablePage(createShoe: stacked('Tc Td 9h 9s')),
      settings: const AppSettings(table: TableOptions(checkEvery: 1)),
    );
    await _press(t, 'Deal');
    await _press(t, 'Stand');
    await _press(t, 'Next hand');
    FilledButton submit() =>
        t.widget(find.widgetWithText(FilledButton, 'Submit'));
    expect(submit().onPressed, isNull);
    await _press(t, '?');
    expect(submit().onPressed, isNotNull);
  });

  testWidgets('the last shoe can be looked at again', (t) async {
    await pumpScreen(
      t,
      TablePage(createShoe: stacked('Tc Td 6h 9s', penetration: 0.01)),
    );
    await _press(t, 'Deal');
    await _press(t, 'Stand');
    await _press(t, 'Next hand');
    await _press(t, 'Back to the table');
    await t.tap(find.byTooltip('Table options'));
    await _wait(t);
    await _press(t, 'Last shoe');
    expect(find.text('Shoe summary'), findsOneWidget);
    expect(find.text('16 against 10: hit, not stand'), findsOneWidget);
  });

  group('no card is dealt out of sight', () {
    Future<void> start(WidgetTester t) async {
      await pumpScreen(
        t,
        TablePage(createShoe: stacked('5c 6d 4h Ts')),
        reduceMotion: false,
      );
      await t.tap(find.text('Deal'));
      await t.pump();
      expect(find.textContaining('You 5'), findsOneWidget);
    }

    testWidgets('behind the options', (t) async {
      await start(t);
      await t.tap(find.byTooltip('Table options'));
      await _wait(t);
      expect(find.text('Table options'), findsOneWidget);
      expect(find.textContaining('You 5'), findsOneWidget);
      await t.tap(find.byTooltip('Close'));
      await _wait(t);
      expect(find.textContaining('You 9'), findsOneWidget);
    });

    testWidgets('behind the leave question', (t) async {
      await start(t);
      await t.binding.handlePopRoute();
      await _wait(t);
      expect(find.text('Leave this hand?'), findsOneWidget);
      expect(find.textContaining('You 5'), findsOneWidget);
      await _press(t, 'Keep playing');
      expect(find.textContaining('You 9'), findsOneWidget);
    });

    testWidgets('behind the notification shade', (t) async {
      await start(t);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await _wait(t);
      expect(find.textContaining('You 5'), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _wait(t);
      expect(find.textContaining('You 9'), findsOneWidget);
    });
  });

  testWidgets('a lesson can fix the counting system', (t) async {
    final services = await pumpScreen(
      t,
      const TablePage(preset: TablePreset.bet, system: CountingSystem.hiLo),
      settings: const AppSettings(system: CountingSystem.ko),
    );
    final table = t.widget<TableFelt>(find.byType(TableFelt)).table;
    expect(table.system, CountingSystem.hiLo);
    expect(table.running, 0);
    services.settings.update((s) => s.copyWith(system: CountingSystem.zen));
    await t.pump();
    expect(table.system, CountingSystem.hiLo);
    expect(table.newRulesWaiting, isFalse);
  });

  testWidgets('a new bet is read out', (t) async {
    final semantics = t.ensureSemantics();
    await pumpScreen(t, const TablePage(), screenReader: true);
    await t.tap(find.byTooltip('Bet one unit more'));
    await t.pump();
    expect(liveLabels(t), contains('Bet 20, 2 units'));
    semantics.dispose();
  });

  testWidgets('a coach note leaves the hand above the buttons', (t) async {
    await pumpScreen(
      t,
      TablePage(createShoe: stacked('6c 5d 4h Ts 2c 2d')),
      size: const Size(320, 568),
    );
    await _press(t, 'Deal');
    await _press(t, 'Hit'); // 10 against 5 should double
    expect(find.text('Basic strategy says double'), findsOneWidget);
    final felt = t.getRect(find.byType(TableFelt));
    expect(
      t.getRect(find.byType(CardFan).last).bottom,
      lessThanOrEqualTo(felt.bottom),
    );
  });
}
