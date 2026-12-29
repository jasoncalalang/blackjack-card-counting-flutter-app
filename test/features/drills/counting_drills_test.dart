import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/features/drills/card_flash_drill.dart';
import 'package:ace_count/features/drills/countdown_drill.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/features/drills/running_count_drill.dart';
import 'package:ace_count/features/drills/true_count_drill.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';

class _Finished {
  final List<DrillResult> results = [];
  List<DrillMistake> mistakes = [];
  void call(DrillResult result, List<DrillMistake> m) {
    results.add(result);
    mistakes = m;
  }
}

DrillRun _run(
  DrillId id,
  int level, {
  CountingSystem system = CountingSystem.hiLo,
  bool selfPaced = false,
  DrillLevel? custom,
}) => DrillRun(
  id: id,
  level: custom ?? drillLevels[id]![level - 1],
  system: system,
  variant: '${system.name}${selfPaced ? '-self' : ''}',
);

Widget _drill(DrillRun run, [_Finished? done]) {
  final onFinished = (done ?? _Finished()).call;
  return switch (run.id) {
    DrillId.cardFlash => CardFlashDrill(run: run, onFinished: onFinished),
    DrillId.runningCount => RunningCountDrill(run: run, onFinished: onFinished),
    DrillId.deckCountdown => CountdownDrill(run: run, onFinished: onFinished),
    _ => TrueCountDrill(run: run, onFinished: onFinished),
  };
}

/// Pumps the drill with the test's fake clock, so pump(duration) is time spent.
Future<void> _start(
  WidgetTester tester,
  DrillRun run,
  _Finished done, {
  AppSettings? settings,
  int seed = 1,
}) => pumpScreen(
  tester,
  _drill(run, done),
  settings: settings,
  seed: seed,
  now: tester.binding.clock.now,
);

List<PlayingCard> _cards(WidgetTester tester) => [
  for (final v in tester.widgetList<PlayingCardView>(
    find.byType(PlayingCardView),
  ))
    ?v.card,
];

int _sum(WidgetTester tester, [CountingSystem system = CountingSystem.hiLo]) =>
    _cards(tester).fold(0, (sum, c) => sum + system.tag(c.rank));

Future<void> _choose(WidgetTester tester, int value) async {
  tester.widget<SignedChoiceBar>(find.byType(SignedChoiceBar)).onChosen!(value);
  await tester.pump();
}

Future<void> _setRail(WidgetTester tester, int value) async {
  tester.widget<AnswerRail>(find.byType(AnswerRail)).onChanged!(value);
  await tester.pump();
}

Future<void> _press(WidgetTester tester, String label) async {
  tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, label))
      .onPressed!();
  await tester.pump();
}

Future<void> _guess(WidgetTester tester, String kind) async {
  tester
      .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, kind))
      .onPressed!();
  await tester.pump();
}

Future<void> _lifecycle(WidgetTester tester, List<AppLifecycleState> to) async {
  for (final state in to) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
}

const _toBackground = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];
const _toForeground = [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

void main() {
  group('card flash', () {
    testWidgets('a full run of right answers moves on by itself', (
      tester,
    ) async {
      final done = _Finished();
      await _start(tester, _run(DrillId.cardFlash, 2), done);
      for (var i = 0; i < 40; i++) {
        expect(find.text('$i of 40'), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Right').hitTestable(), findsNothing);
        await _choose(tester, _sum(tester));
        expect(find.text('Right').hitTestable(), findsOneWidget);
        if (i == 1) expect(find.text('2 in a row'), findsNothing);
        if (i == 2) expect(find.text('3 in a row'), findsOneWidget);
        await tester.pump(Motion.advance);
      }
      final result = done.results.single;
      expect(result.correct, 40);
      expect(result.median, const Duration(seconds: 1));
      expect(result.elapsed, const Duration(seconds: 60));
      expect(result.qualified, isTrue);
      expect(done.mistakes, isEmpty);
    });

    testWidgets('a wrong answer explains the group and waits', (tester) async {
      final done = _Finished();
      await _start(tester, _run(DrillId.cardFlash, 1), done);
      final card = _cards(tester).single;
      final tag = CountingSystem.hiLo.tag(card.rank);
      await _choose(tester, tag == 1 ? -1 : 1);
      expect(find.text('Not quite'), findsOneWidget);
      expect(find.textContaining('in Hi-Lo.'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      expect(_cards(tester).single, card);
      await _press(tester, 'Next');
      expect(find.text('Not quite'), findsNothing);
      expect(_cards(tester).single, isNot(card));
    });

    testWidgets('time runs out at the limit', (tester) async {
      final done = _Finished();
      await _start(tester, _run(DrillId.cardFlash, 3), done);
      await tester.pump(const Duration(milliseconds: 1499));
      expect(find.text('Out of time'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('Out of time'), findsOneWidget);
    });

    testWidgets('the limit stops in the background and under a question', (
      tester,
    ) async {
      await _start(tester, _run(DrillId.cardFlash, 3), _Finished());
      await tester.pump(const Duration(milliseconds: 1000));
      await _lifecycle(tester, _toBackground);
      await tester.pump(const Duration(minutes: 5));
      expect(find.text('Out of time'), findsNothing);
      await _lifecycle(tester, _toForeground);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Out of time'), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Out of time'), findsOneWidget);

      await _press(tester, 'Next');
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      expect(find.text('End this drill?'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      await tester.tap(find.text('Keep going'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Out of time'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Out of time'), findsOneWidget);
    });

    testWidgets('pairs ask for the sum, in two-level systems too', (
      tester,
    ) async {
      final done = _Finished();
      await _start(
        tester,
        _run(DrillId.cardFlash, 4, system: CountingSystem.omegaII),
        done,
      );
      expect(
        tester.widget<SignedChoiceBar>(find.byType(SignedChoiceBar)).values,
        [-4, -3, -2, -1, 0, 1, 2, 3, 4],
      );
      expect(_cards(tester), hasLength(2));
      final sum = _sum(tester, CountingSystem.omegaII);
      await _choose(tester, sum == 0 ? 1 : 0);
      expect(find.textContaining('together'), findsOneWidget);
    });

    testWidgets('self-paced: no limit and no automatic next card', (
      tester,
    ) async {
      await _start(
        tester,
        _run(DrillId.cardFlash, 3, selfPaced: true),
        _Finished(),
      );
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('Out of time'), findsNothing);
      final card = _cards(tester).single;
      await _choose(tester, _sum(tester));
      await tester.pump(const Duration(minutes: 1));
      expect(_cards(tester).single, card);
      await _press(tester, 'Next');
      expect(find.text('1 of 50'), findsOneWidget);
    });

    testWidgets('leaving early reports an unfinished run once', (tester) async {
      final done = _Finished();
      await _start(tester, _run(DrillId.cardFlash, 1), done);
      await _choose(tester, _sum(tester));
      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('End drill'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(done.results.single.completed, isFalse);
      expect(done.results.single.correct, 1);
    });
  });

  group('running count', () {
    /// Plays the cards of one round and returns the right count.
    Future<int> watch(
      WidgetTester tester,
      DrillLevel level, {
      CountingSystem system = CountingSystem.hiLo,
      int start = 0,
    }) async {
      await _press(tester, 'Show the cards');
      var count = start;
      final groups = (level.cardsPerItem / level.perFlash).ceil();
      for (var i = 0; i < groups; i++) {
        expect(find.text('What is the count?'), findsNothing);
        count += _sum(tester, system);
        await tester.pump(level.interval);
      }
      expect(find.text('What is the count?'), findsOneWidget);
      return count;
    }

    testWidgets('a full run, with one mistake replayed', (tester) async {
      final done = _Finished();
      final run = _run(DrillId.runningCount, 3);
      await _start(tester, run, done);
      for (var i = 0; i < 10; i++) {
        final count = await watch(tester, run.level);
        await _setRail(tester, i == 4 ? count + 1 : count);
        await _press(tester, 'Check');
        if (i == 4) {
          expect(find.text('Not quite'), findsOneWidget);
          final strip = tester.widget<CardStrip>(find.byType(CardStrip));
          expect(strip.cards, hasLength(20));
          expect(strip.captions.last, signed(count));
        } else {
          expect(find.text('The count is ${signed(count)}.'), findsOneWidget);
        }
        await _press(tester, i == 9 ? 'See results' : 'Next round');
      }
      final result = done.results.single;
      expect(result.correct, 9);
      expect(result.qualified, isTrue);
      expect(done.mistakes, hasLength(1));
    });

    testWidgets('from level 4 the true count carries on', (tester) async {
      final run = _run(DrillId.runningCount, 4);
      await _start(tester, run, _Finished());
      expect(find.text('A new shoe. Start from'), findsOneWidget);
      final count = await watch(tester, run.level);
      await _setRail(tester, count + 3);
      await _press(tester, 'Check');
      await _press(tester, 'Next round');
      expect(find.text('The same shoe goes on. Start from'), findsOneWidget);
      expect(find.text(signed(count)), findsOneWidget);
      final next = await watch(tester, run.level, start: count);
      await _setRail(tester, next);
      await _press(tester, 'Check');
      expect(find.text('Right'), findsOneWidget);
    });

    testWidgets('KO starts at 4 - 4 x decks', (tester) async {
      final run = _run(DrillId.runningCount, 1, system: CountingSystem.ko);
      await _start(tester, run, _Finished());
      expect(find.text('\u221220'), findsOneWidget);
      final count = await watch(
        tester,
        run.level,
        system: CountingSystem.ko,
        start: -20,
      );
      await _setRail(tester, count);
      await _press(tester, 'Check');
      expect(find.text('Right'), findsOneWidget);
    });

    testWidgets('pause hides the card until Resume', (tester) async {
      final run = _run(DrillId.runningCount, 1);
      await _start(tester, run, _Finished());
      await _press(tester, 'Show the cards');
      await tester.pump(run.level.interval);
      expect(find.text('Card 2 of 10'), findsOneWidget);
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('Paused at card 2 of 10'), findsOneWidget);
      expect(
        tester.widget<PlayingCardView>(find.byType(PlayingCardView)).faceDown,
        isTrue,
      );
      await _press(tester, 'Resume');
      await tester.pump(run.level.interval);
      expect(find.text('Card 3 of 10'), findsOneWidget);
    });

    testWidgets('the background pauses the cards, and they wait for Resume', (
      tester,
    ) async {
      final run = _run(DrillId.runningCount, 1);
      await _start(tester, run, _Finished());
      await _press(tester, 'Show the cards');
      await _lifecycle(tester, _toBackground);
      await tester.pump(const Duration(minutes: 1));
      await _lifecycle(tester, _toForeground);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('Paused at card 1 of 10'), findsOneWidget);
      await _press(tester, 'Resume');
      expect(find.text('Card 1 of 10'), findsOneWidget);
    });

    testWidgets('self-paced moves with Next only', (tester) async {
      final run = _run(DrillId.runningCount, 1, selfPaced: true);
      await _start(tester, run, _Finished());
      await _press(tester, 'Show the cards');
      expect(find.byTooltip('Pause'), findsNothing);
      for (var i = 1; i <= 10; i++) {
        await tester.pump(const Duration(minutes: 1));
        expect(find.text('Card $i of 10'), findsOneWidget);
        await _press(tester, 'Next');
      }
      expect(find.text('What is the count?'), findsOneWidget);
    });

    testWidgets('an uneven last group is counted too', (tester) async {
      final run = _run(
        DrillId.runningCount,
        0,
        custom: const DrillLevel(
          0,
          'Your own pace',
          items: 10,
          pass: 10,
          perFlash: 4,
          cardsPerItem: 10,
          interval: Duration(milliseconds: 500),
        ),
      );
      await _start(tester, run, _Finished());
      final count = await watch(tester, run.level);
      await _setRail(tester, count);
      await _press(tester, 'Check');
      expect(find.text('Right'), findsOneWidget);
    });
  });

  group('deck countdown', () {
    /// Turns all 51 cards, [perCard] each, and returns the count.
    Future<int> turnAll(
      WidgetTester tester,
      Duration perCard, [
      CountingSystem system = CountingSystem.hiLo,
    ]) async {
      await _press(tester, 'Turn the first card');
      var count = 0;
      for (var i = 1; i <= 51; i++) {
        expect(find.text('$i of 51'), findsOneWidget);
        count += _sum(tester, system);
        if (i == 51) break;
        await tester.pump(perCard);
        await _press(tester, 'Next card');
      }
      return count;
    }

    testWidgets('the clock covers the cards only, first turn to last', (
      tester,
    ) async {
      final done = _Finished();
      await _start(tester, _run(DrillId.deckCountdown, 4), done);
      await tester.pump(const Duration(minutes: 1));
      final count = await turnAll(tester, const Duration(milliseconds: 500));
      expect(find.text('25.0 s'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('25.0 s'), findsOneWidget);
      await _press(tester, 'Give the count');
      await _setRail(tester, count);
      await _press(tester, 'Check');
      expect(find.text('Right'), findsOneWidget);

      // Hi-Lo: the hidden card is minus the count.
      await _guess(tester, ['Low', 'Neutral', 'High'][1 + count]);
      expect(find.text('Right'), findsOneWidget);
      expect(_cards(tester).single.value, switch (count) {
        -1 => lessThan(7),
        0 => inInclusiveRange(7, 9),
        _ => greaterThan(9),
      });
      await _press(tester, 'See results');
      final result = done.results.single;
      expect(result.elapsed, const Duration(seconds: 25));
      expect(result.qualified, isTrue);
    });

    testWidgets('exact but too slow does not pass; wrong is replayed', (
      tester,
    ) async {
      final done = _Finished();
      await _start(tester, _run(DrillId.deckCountdown, 4), done);
      var count = await turnAll(tester, const Duration(seconds: 1));
      await _press(tester, 'Give the count');
      await _setRail(tester, count);
      await _press(tester, 'Check');
      await _guess(tester, 'Low');
      await _press(tester, 'See results');
      expect(done.results.single.correct, 1);
      expect(done.results.single.qualified, isFalse);

      final ko = _Finished();
      await tester.pumpWidget(const SizedBox());
      await _start(
        tester,
        _run(DrillId.deckCountdown, 1, system: CountingSystem.ko),
        ko,
        seed: 3,
      );
      count = await turnAll(tester, Duration.zero, CountingSystem.ko);
      expect(count, inInclusiveRange(3, 5));
      await _press(tester, 'Give the count');
      await _setRail(tester, count + 4);
      await _press(tester, 'Check');
      expect(find.text('Not quite'), findsOneWidget);
      expect(
        tester.widget<CardStrip>(find.byType(CardStrip)).captions.last,
        signed(count),
      );
    });

    testWidgets('the clock stops in the background', (tester) async {
      await _start(tester, _run(DrillId.deckCountdown, 1), _Finished());
      await _press(tester, 'Turn the first card');
      await tester.pump(const Duration(seconds: 2));
      await _lifecycle(tester, _toBackground);
      await tester.pump(const Duration(minutes: 9));
      await _lifecycle(tester, _toForeground);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('3.0 s'), findsOneWidget);
    });

    testWidgets('tapping the card turns the next one', (tester) async {
      await _start(tester, _run(DrillId.deckCountdown, 1), _Finished());
      await tester.pump(settleTime);
      await tester.tap(find.byType(PlayingCardView));
      await tester.pump();
      await tester.pump(settleTime);
      expect(find.text('1 of 51'), findsOneWidget);
      await tester.tap(find.byType(PlayingCardView));
      await tester.pump();
      expect(find.text('2 of 51'), findsOneWidget);
    });

    testWidgets('closing after the count keeps the finished result', (
      tester,
    ) async {
      final done = _Finished();
      await _start(tester, _run(DrillId.deckCountdown, 1), done);
      final count = await turnAll(tester, Duration.zero);
      await _press(tester, 'Give the count');
      await _setRail(tester, count);
      await _press(tester, 'Check');
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('End drill'), findsNothing); // nothing left to lose
      expect(done.results.single.completed, isTrue);
    });
  });

  testWidgets('level 5 shows the tray at once, even with large text', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      TrueCountDrill(
        run: _run(DrillId.trueCount, 5),
        onFinished: _Finished().call,
      ),
      size: const Size(320, 568),
      textScale: 2,
    );
    await tester.pump(settleTime);
    expect(find.byType(DeckTray).hitTestable(), findsOneWidget);
    expect(find.byKey(scrollCueKey), findsOneWidget);
  });

  group('true count', () {
    /// Running count and decks left as drawn on the screen.
    (int, double, int) read(WidgetTester tester) {
      final numbers = tester
          .widgetList<Text>(find.byType(Text))
          .where((t) => t.style?.fontSize == 44)
          .map((t) => double.parse(t.data!.replaceAll('\u2212', '-')))
          .toList();
      final tray = tester.widget<DeckTray>(find.byType(DeckTray));
      final left = tray.totalDecks - tray.decksInTray;
      if (numbers.length > 1) expect(numbers[1], left);
      return (numbers.first.toInt(), left, tray.totalDecks);
    }

    for (var level = 1; level <= 4; level++) {
      testWidgets('level $level played to the end', (tester) async {
        final done = _Finished();
        await _start(tester, _run(DrillId.trueCount, level), done);
        for (var i = 0; i < 20; i++) {
          final (running, decks, _) = read(tester);
          await tester.pump(const Duration(seconds: 2));
          await _setRail(tester, (running / decks).floor());
          await _press(tester, 'Check');
          expect(find.text('Right'), findsOneWidget);
          expect(find.textContaining('÷'), findsOneWidget);
          await _press(tester, i == 19 ? 'See results' : 'Next');
        }
        final result = done.results.single;
        expect(result.correct, 20);
        expect(result.median, const Duration(seconds: 2));
        expect(result.qualified, isTrue);
      });
    }

    testWidgets('truncate is graded and explained as set', (tester) async {
      await _start(
        tester,
        _run(DrillId.trueCount, 3),
        _Finished(),
        settings: const AppSettings(rounding: TrueCountRounding.truncate),
      );
      var seen = false;
      for (var i = 0; i < 19; i++) {
        final (running, decks, _) = read(tester);
        final exact = running / decks;
        await _setRail(tester, exact.truncate());
        await _press(tester, 'Check');
        expect(find.text('Right'), findsOneWidget);
        if (exact < 0 && exact % 1 != 0) {
          seen = true;
          expect(find.textContaining('without the fraction'), findsOneWidget);
        }
        await _press(tester, 'Next');
      }
      expect(seen, isTrue);
    });

    testWidgets('a wrong answer says why', (tester) async {
      final done = _Finished();
      await _start(tester, _run(DrillId.trueCount, 2), done);
      final (running, _, _) = read(tester);
      await _setRail(tester, running);
      await _press(tester, 'Check');
      expect(find.text('Not quite'), findsOneWidget);
      expect(find.textContaining('÷'), findsOneWidget);
    });

    Future<void> setDecks(WidgetTester tester, double decks) async {
      tester.widget<DeckStepper>(find.byType(DeckStepper)).onChanged!(decks);
      await tester.pump();
      await _press(tester, 'Next');
    }

    testWidgets('level 5 grades the division on an estimate half a deck off', (
      tester,
    ) async {
      final done = _Finished();
      await _start(tester, _run(DrillId.trueCount, 5), done);
      for (var i = 0; i < 20; i++) {
        final (running, decks, total) = read(tester);
        expect(tester.widget<DeckTray>(find.byType(DeckTray)).labelled, false);
        final estimate = decks + 0.5 <= total ? decks + 0.5 : decks;
        await setDecks(tester, estimate);
        await _setRail(tester, (running / estimate).floor());
        await _press(tester, 'Check');
        expect(find.text('Right'), findsOneWidget);
        await _press(tester, i == 19 ? 'See results' : 'Next');
      }
      expect(done.results.single.qualified, isTrue);
    });

    testWidgets('level 5 stops at an estimate a whole deck off', (
      tester,
    ) async {
      final done = _Finished();
      await _start(tester, _run(DrillId.trueCount, 5), done);
      final (_, decks, _) = read(tester);
      await setDecks(tester, decks > 1.5 ? decks - 1 : decks + 1);
      expect(find.text('Not quite'), findsOneWidget);
      expect(find.textContaining('are in the tray'), findsOneWidget);
      expect(find.text('What is the true count?'), findsNothing);
      await _press(tester, 'Next');
      expect(find.text('How many decks are left?'), findsOneWidget);
    });
  });

  testWidgets('nothing keeps running after a drill is closed', (tester) async {
    // The test framework fails a test that ends with a timer pending.
    for (final (id, button) in [
      (DrillId.cardFlash, null),
      (DrillId.runningCount, 'Show the cards'),
      (DrillId.deckCountdown, 'Turn the first card'),
    ]) {
      await _start(tester, _run(id, 3), _Finished());
      if (button != null) await _press(tester, button);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('targets are labelled', (tester) async {
    final handle = tester.ensureSemantics();
    for (final id in DrillId.values.take(4)) {
      await _start(tester, _run(id, 1), _Finished());
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tester.pumpWidget(const SizedBox());
    }
    handle.dispose();
  });

  group('layout', () {
    testLayouts(
      'card flash, wrong',
      () => _drill(_run(DrillId.cardFlash, 4, system: CountingSystem.omegaII)),
      after: (tester) async {
        final sum = _sum(tester, CountingSystem.omegaII);
        await _choose(tester, sum == 0 ? 1 : 0);
        await tester.pump();
      },
    );
    testLayouts(
      'running count, cards then replay',
      () => _drill(_run(DrillId.runningCount, 5)),
      after: (tester) async {
        await _press(tester, 'Show the cards');
        expect(tester.takeException(), isNull);
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
        expect(tester.takeException(), isNull);
        await _setRail(tester, 20);
        await _press(tester, 'Check');
        await tester.pump();
      },
    );
    testLayouts(
      'countdown',
      () => _drill(_run(DrillId.deckCountdown, 2)),
      after: (tester) async {
        expect(tester.takeException(), isNull);
        await _press(tester, 'Turn the first card');
        expect(tester.takeException(), isNull);
        for (var i = 0; i < 50; i++) {
          await _press(tester, 'Next card');
        }
        await _press(tester, 'Give the count');
        expect(tester.takeException(), isNull);
        await _setRail(tester, 9);
        await _press(tester, 'Check');
        expect(tester.takeException(), isNull);
        await _guess(tester, 'Low');
      },
    );
    testLayouts(
      'true count',
      () => _drill(_run(DrillId.trueCount, 5)),
      after: (tester) async {
        expect(tester.takeException(), isNull);
        final tray = tester.widget<DeckTray>(find.byType(DeckTray));
        tester.widget<DeckStepper>(find.byType(DeckStepper)).onChanged!(
          tray.totalDecks - tray.decksInTray,
        );
        await tester.pump();
        await _press(tester, 'Next');
        expect(tester.takeException(), isNull);
        await _setRail(tester, 20);
        await _press(tester, 'Check');
        await tester.pump();
      },
    );
  });

  for (final size in const [Size(844, 390), Size(320, 568)]) {
    testWidgets('a replay starts in view at ${size.width.toInt()}', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        _drill(_run(DrillId.runningCount, 5)),
        size: size,
        reduceMotion: false,
      );
      await _press(tester, 'Show the cards');
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await _setRail(tester, 20);
      await _press(tester, 'Check');
      await tester.pumpAndSettle();
      final top = tester.getRect(find.byType(FeedbackPanel)).top;
      expect(top, inInclusiveRange(0, size.height / 2));
      expect(find.text('Not quite').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('each start of a round is read out', (tester) async {
    final semantics = tester.ensureSemantics();
    await _start(tester, _run(DrillId.runningCount, 5), _Finished());
    expect(
      liveLabels(tester),
      contains(startsWith('Round 1. A new shoe. Start from ')),
    );
    semantics.dispose();
  });
}
