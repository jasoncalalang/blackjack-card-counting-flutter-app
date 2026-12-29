import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/features/drills/basic_strategy_drill.dart';
import 'package:ace_count/features/drills/deviations_drill.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';

/// What a drill handed back, and how often.
class _Ending {
  int calls = 0;
  late DrillResult result;
  late List<DrillMistake> mistakes;
  void call(DrillResult r, List<DrillMistake> m) {
    calls++;
    result = r;
    mistakes = m;
  }
}

DrillRun _run(
  DrillId id,
  int level, {
  int? items,
  List<String> focus = const [],
}) {
  final l = drillLevels[id]![level - 1];
  return DrillRun(
    id: id,
    level: items == null
        ? l
        : DrillLevel(
            l.number,
            l.summary,
            items: items,
            pass: items,
            maxMedian: l.maxMedian,
            answerLimit: l.answerLimit,
          ),
    system: CountingSystem.hiLo,
    variant: drillVariant(
      id,
      system: CountingSystem.hiLo,
      rules: const GameRules(),
    ),
    focus: focus,
  );
}

Widget _screen(DrillRun run, _Ending end) => run.id == DrillId.basicStrategy
    ? BasicStrategyDrill(run: run, onFinished: end.call)
    : DeviationsDrill(run: run, onFinished: end.call);

Future<AppServices> _pump(
  WidgetTester tester,
  DrillRun run,
  _Ending end, {
  AppSettings? settings,
  bool screenReader = false,
}) => pumpScreen(
  tester,
  _screen(run, end),
  settings: settings,
  screenReader: screenReader,
  now: tester.binding.clock.now,
);

/// The dealer's card and the player's, read from the screen.
(int up, List<PlayingCardView> all) _cards(WidgetTester tester) {
  final views = tester
      .widgetList<PlayingCardView>(find.byType(PlayingCardView))
      .toList();
  return (views.first.card!.value, views);
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.pump(settleTime); // new buttons ignore taps at first
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pump();
}

/// Goes on after an answer: by itself with a time limit, else with a button.
Future<void> _goOn(WidgetTester tester) async {
  for (final label in ['Next', 'See results']) {
    if (find.text(label).evaluate().isNotEmpty) return _tap(tester, label);
  }
  await tester.pump(Motion.advance);
  await tester.pump();
}

void main() {
  const one = ['h16v10']; // hit under the default rules

  group('basic strategy', () {
    testWidgets('right answers move on by themselves and end the run', (
      tester,
    ) async {
      final end = _Ending();
      final services = await _pump(
        tester,
        _run(DrillId.basicStrategy, 5, items: 3, focus: one),
        end,
      );
      for (var i = 0; i < 3; i++) {
        expect(end.calls, 0);
        expect(_cards(tester).$1, 10);
        expect(find.text('Hard 16'), findsOneWidget);
        expect(find.text('Surrender'), findsNothing);
        await tester.pump(const Duration(seconds: 2) - settleTime);
        await _tap(tester, 'Hit');
        expect(find.byType(FeedbackPanel), findsOneWidget);
        expect(find.text('Next'), findsNothing);
        await tester.pump(Motion.advance);
        await tester.pump();
      }
      expect(end.calls, 1);
      expect(end.result.completed, isTrue);
      expect(end.result.qualified, isTrue);
      expect(end.result.correct, 3);
      expect(end.result.bestStreak, 3);
      expect(end.result.median, const Duration(seconds: 2));
      expect(end.result.variant, const GameRules().statKey);
      expect(end.mistakes, isEmpty);
      expect(
        services.stats.weakness(const GameRules().statKey, one.first),
        lessThan(0.5),
      );
    });

    testWidgets('without a time limit the reason stays until Next', (
      tester,
    ) async {
      final end = _Ending();
      await _pump(
        tester,
        _run(DrillId.basicStrategy, 1, items: 2, focus: one),
        end,
      );
      await _tap(tester, 'Hit');
      await tester.pump(const Duration(minutes: 1));
      final panel = tester.widget<FeedbackPanel>(find.byType(FeedbackPanel));
      expect(panel.correct, isTrue);
      expect(panel.message.length, greaterThan(20)); // a reason, not 'Hit.'
      await _tap(tester, 'Next');
      expect(find.byType(FeedbackPanel), findsNothing);
      await _tap(tester, 'Hit');
      await _tap(tester, 'See results');
      expect(end.result.correct, 2);
    });

    testWidgets('a miss explains, links the chart and waits', (tester) async {
      final end = _Ending();
      final services = await _pump(
        tester,
        _run(DrillId.basicStrategy, 1, items: 2, focus: one),
        end,
      );
      await _tap(tester, 'Stand');
      expect(find.textContaining('Hit. '), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      expect(find.byType(FeedbackPanel), findsOneWidget);
      expect(
        services.stats.mostMissed(const GameRules().statKey).single.cell,
        one.first,
      );

      await _tap(tester, 'See the chart');
      await tester.pumpAndSettle();
      expect(find.text('route:/reference'), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      await _tap(tester, 'Next');
      expect(find.byType(FeedbackPanel), findsNothing);
      await _tap(tester, 'Double');
      await _tap(tester, 'See results');
      expect(end.calls, 1);
      expect(end.result.correct, 0);
      expect(end.result.qualified, isFalse);
      expect(end.mistakes, hasLength(2));
      expect(end.mistakes.first.question, 'Hard 16 against 10');
      expect(end.mistakes.first.answer, 'Hit');
      expect(end.mistakes.first.given, 'Stand');
    });

    for (final (level, table) in [(1, 'Hard'), (2, 'Soft'), (3, 'Pair')]) {
      testWidgets('level $level asks only ${table.toLowerCase()} hands', (
        tester,
      ) async {
        await _pump(tester, _run(DrillId.basicStrategy, level), _Ending());
        for (var i = 0; i < 12; i++) {
          expect(find.textContaining(RegExp('^$table ')), findsOneWidget);
          await _tap(tester, 'Stand');
          await _goOn(tester);
        }
      });
    }

    testWidgets('a full run at level 4 can be played from the chart', (
      tester,
    ) async {
      const rules = GameRules(hitSoft17: true, lateSurrender: true);
      final end = _Ending();
      await _pump(
        tester,
        _run(DrillId.basicStrategy, 4),
        end,
        settings: const AppSettings(rules: rules),
      );
      for (var i = 0; i < 40; i++) {
        final (up, views) = _cards(tester);
        final a = views[1].card!, b = views[2].card!;
        final pair = a.value == b.value;
        final soft = !pair && (a.rank.isAce || b.rank.isAce);
        final code = chartCode(
          pair
              ? ChartTable.pair
              : soft
              ? ChartTable.soft
              : ChartTable.hard,
          pair ? a.value : a.value + b.value,
          up,
          rules,
        );
        await _tap(tester, switch (code[0]) {
          'H' => 'Hit',
          'S' => 'Stand',
          'D' => 'Double',
          'P' => 'Split',
          _ => 'Surrender',
        });
        await _goOn(tester);
      }
      expect(end.calls, 1);
      expect(end.result.correct, 40);
      expect(end.result.qualified, isTrue);
    });

    testWidgets('level 5 runs out of time', (tester) async {
      final end = _Ending();
      await _pump(
        tester,
        _run(DrillId.basicStrategy, 5, items: 1, focus: one),
        end,
      );
      expect(find.text('4 seconds left'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('2 seconds left'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Out of time'), findsOneWidget);
      await _tap(tester, 'See results');
      expect(end.mistakes.single.given, 'No answer');
      expect(end.result.median, const Duration(seconds: 4));
    });

    testWidgets('the limit stops while the app is away or a question is open', (
      tester,
    ) async {
      final end = _Ending();
      await _pump(tester, _run(DrillId.basicStrategy, 5, focus: one), end);
      await tester.pump(const Duration(seconds: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(minutes: 5));
      expect(find.text('3 seconds left'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _tap(tester, 'Hit');
      await tester.pump(Motion.advance);
      await tester.pump();

      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      await tester.pump(const Duration(minutes: 5));
      expect(find.text('Out of time'), findsNothing);
      await tester.tap(find.text('End drill'));
      await tester.pumpAndSettle();
      expect(end.calls, 1);
      expect(end.result.completed, isFalse);
      expect(end.result.attempts, 1);
      expect(end.result.elapsed, lessThan(const Duration(seconds: 10)));
    });

    testWidgets('a pair without the chips to split says so', (tester) async {
      await _pump(
        tester,
        _run(DrillId.basicStrategy, 1, items: 2, focus: ['s12v6']),
        _Ending(),
      );
      expect(find.text('Pair of aces'), findsOneWidget);
      expect(find.textContaining('no chips left to double'), findsOneWidget);
      await _tap(tester, 'Hit');
      expect(find.textContaining('Hit. '), findsOneWidget);
      await _tap(tester, 'Next');
      await _tap(tester, 'Stand');
      expect(find.textContaining('Hit. '), findsOneWidget);
      // The chart has no soft 12, and its pair row says split.
      expect(find.text('See the chart'), findsNothing);
    });

    testWidgets('with a screen reader nothing is timed', (tester) async {
      final end = _Ending();
      await _pump(
        tester,
        _run(DrillId.basicStrategy, 5, items: 1, focus: one),
        end,
        screenReader: true,
      );
      expect(find.textContaining('Self-paced'), findsOneWidget);
      expect(find.textContaining('left'), findsNothing);
      await tester.pump(const Duration(minutes: 1));
      await _tap(tester, 'Hit');
      await tester.pump(const Duration(minutes: 1));
      expect(end.calls, 0);
      await _tap(tester, 'See results');
      expect(end.calls, 1);
      expect(end.result.variant, endsWith('-self'));
      // A minute an answer cannot stand in the way when nothing is timed.
      expect(end.result.qualified, isTrue);
    });

    testWidgets('with a screen reader the next hand is announced', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        _run(DrillId.basicStrategy, 1, focus: one),
        _Ending(),
        screenReader: true,
      );
      await _tap(tester, 'Hit');
      await _tap(tester, 'Next');
      final live = find.semantics.byPredicate(
        (n) => n.flagsCollection.isLiveRegion && n.label.contains('hard 16'),
      );
      expect(live, findsOne);
      handle.dispose();
    });

    testWidgets('cards, choices and tap targets are labelled', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        _run(DrillId.basicStrategy, 1, focus: one),
        _Ending(),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      expect(
        find.bySemanticsLabel(RegExp(' of (clubs|diamonds|hearts|spades)')),
        findsWidgets,
      );
      handle.dispose();
    });
  });

  group('deviations', () {
    testWidgets('a full run at level 1 played by the index', (tester) async {
      const indices = {'16 10': 0, '15 10': 4, '12 3': 2, '12 2': 3};
      final end = _Ending();
      await _pump(tester, _run(DrillId.deviations, 1), end);
      for (var i = 0; i < 30; i++) {
        final count = tester.widget<CountRail>(find.byType(CountRail)).value;
        if (find.text('Take insurance').evaluate().isNotEmpty) {
          await _tap(tester, count >= 3 ? 'Take insurance' : 'No insurance');
        } else {
          final (up, views) = _cards(tester);
          final total = views.skip(1).fold(0, (sum, v) => sum + v.card!.value);
          await _tap(tester, count >= indices['$total $up']! ? 'Stand' : 'Hit');
        }
        await _goOn(tester);
      }
      expect(end.calls, 1);
      expect(end.result.correct, 30);
      expect(end.result.qualified, isTrue);
    });

    testWidgets('a miss names the index and the count', (tester) async {
      final end = _Ending();
      await _pump(tester, _run(DrillId.deviations, 1), end);
      // Surrender is off, so splitting an unpaired hand is never offered.
      var misses = 0;
      while (misses < 5) {
        final insurance = find.text('Take insurance').evaluate().isNotEmpty;
        await _tap(tester, insurance ? 'Take insurance' : 'Double');
        final panel = tester.widget<FeedbackPanel>(find.byType(FeedbackPanel));
        if (panel.correct) {
          await _goOn(tester);
          continue;
        }
        misses++;
        final count = tester.widget<CountRail>(find.byType(CountRail)).value;
        expect(find.textContaining('or higher'), findsOneWidget);
        expect(
          find.textContaining('The count is ${signed(count)}'),
          findsOneWidget,
        );
        await _tap(tester, 'Next');
      }
      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      await tester.tap(find.text('End drill'));
      await tester.pumpAndSettle();
      expect(end.result.completed, isFalse);
      expect(end.mistakes, hasLength(5));
      expect(end.mistakes.first.question, contains('true count'));
    });

    testWidgets('level 3 offers surrender although the rules do not', (
      tester,
    ) async {
      await _pump(tester, _run(DrillId.deviations, 3), _Ending());
      expect(find.text('Surrender'), findsOneWidget);
      expect(find.textContaining('late surrender'), findsOneWidget);
    });

    testWidgets('level 3 opens a chart with its own rules', (tester) async {
      Future<ReferenceArgs> chart(GameRules rules) async {
        await _pump(
          tester,
          _run(DrillId.deviations, 3),
          _Ending(),
          settings: AppSettings(rules: rules),
        );
        await _tap(tester, 'Double'); // never right here
        await _tap(tester, 'See the chart');
        await tester.pumpAndSettle();
        return routeArguments(tester, '/reference')! as ReferenceArgs;
      }

      const surrender = GameRules(lateSurrender: true);
      final args = await chart(const GameRules());
      expect(args.cell, isNotNull);
      expect(args.rules, surrender);
      // The same as the settings: the chart keeps following those.
      expect((await chart(surrender)).rules, isNull);
    });

    testWidgets('level 5 gives a running count and decks, then the working', (
      tester,
    ) async {
      final end = _Ending();
      await _pump(tester, _run(DrillId.deviations, 5), end);
      final rail = tester.widget<CountRail>(find.byType(CountRail));
      expect(rail.label, 'Running count');
      expect(find.text('Decks left'), findsOneWidget);
      expect(find.textContaining('true count of'), findsNothing);
      while (find.text('Next').evaluate().isEmpty) {
        await tester.pump(Motion.advance);
        await tester.pump();
        final insurance = find.text('Take insurance').evaluate().isNotEmpty;
        await _tap(tester, insurance ? 'Take insurance' : 'Double');
      }
      expect(find.textContaining('rounded down'), findsOneWidget);
      expect(find.textContaining('true count of'), findsOneWidget);
    });
  });

  testLayouts(
    'basic strategy drill',
    () => _screen(_run(DrillId.basicStrategy, 5, focus: one), _Ending()),
    settings: const AppSettings(
      rules: GameRules(decks: 2, lateSurrender: true),
    ),
    after: (tester) => _tap(tester, 'Stand'),
  );
  testLayouts(
    'deviations drill',
    () => _screen(_run(DrillId.deviations, 5), _Ending()),
    settings: const AppSettings(rules: GameRules(lateSurrender: true)),
  );
}
