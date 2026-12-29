import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/features/counter/practice_counter_screen.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';

int running(WidgetTester tester) =>
    tester.widget<CountReadout>(find.byType(CountReadout)).value;

Future<void> tag(WidgetTester tester, int value, [int times = 1]) async {
  for (var i = 0; i < times; i++) {
    final button = find.descendant(
      of: find.byType(SignedChoiceBar),
      matching: find.text(signed(value)),
    );
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
  }
}

Future<void> press(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  const screen = PracticeCounterScreen();

  testWidgets('counts, undoes and resets', (tester) async {
    await pumpScreen(tester, screen);
    await tag(tester, 1, 2);
    await tag(tester, 0);
    await tag(tester, -1);
    expect(running(tester), 1);
    expect(find.text('Cards seen 4 of 52'), findsOneWidget);

    await press(tester, 'Undo');
    expect(running(tester), 2);
    expect(find.text('Cards seen 3 of 52'), findsOneWidget);

    await press(tester, 'Reset');
    expect(find.byType(AlertDialog), findsNothing);
    expect(running(tester), 0);
    expect(find.text('Cards seen 0 of 52'), findsOneWidget);
  });

  testWidgets('reset asks once more than five cards are counted', (
    tester,
  ) async {
    await pumpScreen(tester, screen);
    await tag(tester, 1, 6);
    await press(tester, 'Reset');
    await press(tester, 'Keep counting');
    expect(running(tester), 6);
    await press(tester, 'Reset');
    await tester.tap(find.widgetWithText(FilledButton, 'Reset'));
    await tester.pumpAndSettle();
    expect(running(tester), 0);
  });

  testWidgets('true count follows decks left and the rounding setting', (
    tester,
  ) async {
    await pumpScreen(tester, screen);
    await tag(tester, -1, 3);
    expect(find.text('True count \u22123'), findsOneWidget);
    await tester.tap(find.byTooltip('Decks left, half a deck less'));
    await tester.pump();
    expect(find.text('True count \u22126'), findsOneWidget);
    await press(tester, 'Use cards seen');
    expect(find.text('True count \u22123'), findsOneWidget);
  });

  testWidgets('rounding: minus one over two decks', (tester) async {
    for (final (rounding, shown) in [
      (TrueCountRounding.floor, '\u22121'),
      (TrueCountRounding.truncate, '0'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pumpScreen(
        tester,
        screen,
        settings: AppSettings(rounding: rounding),
      );
      await press(tester, 'Hi-Lo, 1 deck');
      await press(tester, '2 decks');
      await press(tester, 'Start counting');
      await tag(tester, -1);
      expect(find.text('True count $shown'), findsOneWidget);
    }
  });

  testWidgets('KO starts below zero and has no true count', (tester) async {
    await pumpScreen(tester, screen);
    await press(tester, 'Hi-Lo, 1 deck');
    await press(tester, 'KO');
    await press(tester, '6 decks');
    await press(tester, 'Start counting');
    expect(running(tester), -20);
    expect(find.text('Cards seen 0 of 312'), findsOneWidget);
    expect(find.textContaining('True count'), findsNothing);
    expect(find.byType(DeckStepper), findsNothing);
    expect(find.textContaining('does not use a true count'), findsOneWidget);
  });

  testWidgets('starts in the chosen system with its own buttons', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      screen,
      settings: const AppSettings(system: CountingSystem.zen),
    );
    await tag(tester, 2);
    await tag(tester, -1);
    expect(running(tester), 1);
    expect(find.text('High\n10 to K'), findsOneWidget);
  });

  testWidgets('a full deck locks the buttons and checks the end', (
    tester,
  ) async {
    await pumpScreen(tester, screen);
    await tag(tester, 1, 20);
    await tag(tester, 0, 12);
    await tag(tester, -1, 20);
    expect(find.textContaining('as it should'), findsOneWidget);
    await tag(tester, 1);
    expect(find.text('Cards seen 52 of 52'), findsOneWidget);
    await press(tester, 'Undo');
    await tag(tester, 1);
    expect(find.textContaining('missed or misread'), findsOneWidget);
  });

  testWidgets('the notice stays and explains itself', (tester) async {
    await pumpScreen(tester, screen);
    expect(find.text(AppText.practiceOnly), findsOneWidget);
    await tester.tap(find.byTooltip('Why practice only'));
    await tester.pumpAndSettle();
    expect(find.text(AppText.legal), findsOneWidget);
  });

  testWidgets('leaving asks only when there is a count to lose', (
    tester,
  ) async {
    await pumpScreen(tester, const Text('home'));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    Future<void> open() async {
      navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
      await tester.pumpAndSettle();
    }

    await open();
    await tag(tester, 1, 5);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);

    await open();
    await tag(tester, 1, 6);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Leave the counter?'), findsOneWidget);
    await press(tester, 'Leave');
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('reads the count once and labels every control', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester, screen);
    await tag(tester, -1);
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.byType(CountReadout));
    expect(node.label, 'Running count');
    expect(node.value, 'minus 1');
    expect(find.bySemanticsLabel('Running count'), findsOneWidget);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });

  Future<void> reach(WidgetTester tester) => tag(tester, 1);
  testLayouts('counter', () => screen, after: reach);
  testLayouts(
    'level 2 counter',
    () => screen,
    settings: const AppSettings(system: CountingSystem.omegaII),
    after: reach,
  );

  testWidgets('each card is read out where announcements do not work', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(supportsAnnounce: false),
          child: screen,
        ),
      ),
    );
    await tag(tester, -1);
    await tester.pumpAndSettle();
    expect(liveLabels(tester), contains('Running count minus 1. Card 1 of 52'));
    await tag(tester, 0);
    await tester.pumpAndSettle();
    expect(liveLabels(tester), contains('Running count minus 1. Card 2 of 52'));
    semantics.dispose();
  });
}
