import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/features/drills/basic_strategy_drill.dart';
import 'package:ace_count/features/drills/card_flash_drill.dart';
import 'package:ace_count/features/drills/deviations_drill.dart';
import 'package:ace_count/features/drills/drill_results.dart';
import 'package:ace_count/features/drills/drill_screen.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/features/drills/running_count_drill.dart';
import 'package:ace_count/features/drills/true_count_drill.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';

DrillResult _result(
  DrillRun run, {
  int? correct,
  int? attempts,
  bool completed = true,
  bool qualified = true,
  DateTime? at,
  Duration elapsed = const Duration(seconds: 50),
}) => DrillResult(
  id: run.id,
  variant: run.variant,
  level: run.level.number,
  correct: correct ?? run.level.items,
  attempts: attempts ?? run.level.items,
  bestStreak: 5,
  elapsed: elapsed,
  median: const Duration(seconds: 1),
  completed: completed,
  qualified: qualified,
  at: at ?? DateTime(2026, 5, 4),
);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.pump(settleTime); // new buttons ignore taps at first
  await tester.ensureVisible(find.text(text).last);
  await tester.pump();
  await tester.tap(find.text(text).last);
  await tester.pump();
}

bool _canStart(WidgetTester tester) =>
    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Start drill'))
        .onPressed !=
    null;

void main() {
  testWidgets('setup shows every level and starts the chosen one', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.cardFlash)),
    );
    for (final level in drillLevels[DrillId.cardFlash]!) {
      expect(
        find.text('Level ${level.number}: ${level.summary}'),
        findsOneWidget,
      );
    }
    expect(
      find.text('To pass: 38 of 40 right, half of them in 1.2 s or less.'),
      findsOneWidget,
    );
    await _tap(tester, 'Level 2: Faster answers');
    await _tap(tester, 'Start drill');
    final run = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill)).run;
    expect(run.level.number, 2);
    expect(run.variant, 'hiLo');
  });

  testWidgets('a level in the arguments skips setup', (tester) async {
    await pumpScreen(
      tester,
      const DrillScreen(
        args: DrillArgs(DrillId.cardFlash, level: 1, system: CountingSystem.ko),
      ),
    );
    final run = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill)).run;
    expect(run.system, CountingSystem.ko);
    expect(run.variant, 'ko');
  });

  testWidgets('an unknown level shows setup', (tester) async {
    await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.cardFlash, level: 9)),
    );
    expect(find.text('Start drill'), findsOneWidget);
  });

  testWidgets('results are saved, compared and lead to the next level', (
    tester,
  ) async {
    final services = await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.cardFlash, level: 1)),
    );
    var drill = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill));
    drill.onFinished(_result(drill.run), const [
      DrillMistake('K♠', '\u22121', '0'),
    ]);
    await tester.pump();
    expect(services.stats.history(), hasLength(1));
    expect(find.text('30 of 30'), findsOneWidget);
    expect(find.text('New best'), findsOneWidget);
    expect(find.text('K♠'), findsOneWidget);
    expect(find.text('Answer: \u22121. You: 0.'), findsOneWidget);
    expect(find.textContaining('another day'), findsOneWidget);

    await _tap(tester, 'Go again');
    drill = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill));
    expect(drill.run.level.number, 1);
    drill.onFinished(
      _result(
        drill.run,
        correct: 20,
        qualified: false,
        at: DateTime(2026, 5, 5),
      ),
      const [],
    );
    await tester.pump();
    expect(find.text('New best'), findsNothing);
    expect(find.text('Best 100%, 1.0 s'), findsOneWidget);
    expect(find.textContaining('27 right'), findsOneWidget);
    expect(find.text('Try level 2'), findsNothing);

    await _tap(tester, 'Go again');
    drill = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill));
    drill.onFinished(_result(drill.run, at: DateTime(2026, 5, 6)), const []);
    await tester.pump();
    expect(find.textContaining('mastered'), findsOneWidget);
    await _tap(tester, 'Try level 2');
    drill = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill));
    expect(drill.run.level.number, 2);
  });

  testWidgets('setup suggests the level after the last one passed', (
    tester,
  ) async {
    final store = MemoryKeyValueStore();
    await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.cardFlash, level: 1)),
      store: store,
    );
    final drill = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill));
    drill.onFinished(_result(drill.run), const []);
    await tester.pump();
    // The only screen, so Done returns to setup.
    await _tap(tester, 'Done');
    expect(find.text('Proficient, Best 100%, 1.0 s'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.cardFlash)),
      store: store,
    );
    await _tap(tester, 'Start drill');
    final next = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill));
    expect(next.run.level.number, 2);
  });

  testWidgets('leaving with nothing answered closes the drill unsaved', (
    tester,
  ) async {
    final services = await pumpScreen(tester, const SizedBox());
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            const DrillScreen(args: DrillArgs(DrillId.trueCount, level: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TrueCountDrill), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(DrillScreen), findsNothing);
    expect(services.stats.history(), isEmpty);
  });

  testWidgets('system back asks first, then keeps an early result', (
    tester,
  ) async {
    final services = await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.trueCount, level: 1)),
    );
    await _tap(tester, '?');
    await _tap(tester, 'Check');
    await _tap(tester, 'Next');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('End this drill?'), findsOneWidget);
    await tester.tap(find.text('Keep going'));
    await tester.pumpAndSettle();
    expect(find.byType(TrueCountDrill), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End drill'));
    await tester.pumpAndSettle();
    expect(find.byType(DrillResults), findsOneWidget);
    expect(find.textContaining('ended this one early'), findsOneWidget);
    final saved = services.stats.history().single;
    expect(saved.completed, isFalse);
    expect(saved.qualified, isFalse);
    expect(services.stats.best(DrillId.trueCount, 'hiLo', 1), isNull);
  });

  group('settings that do not fit', () {
    testWidgets('true count with KO offers Hi-Lo', (tester) async {
      await pumpScreen(
        tester,
        const DrillScreen(args: DrillArgs(DrillId.trueCount, level: 2)),
        settings: const AppSettings(system: CountingSystem.ko),
      );
      expect(find.text('KO does not use a true count.'), findsOneWidget);
      expect(_canStart(tester), isFalse);
      await _tap(tester, 'Practise with Hi-Lo');
      await _tap(tester, 'Start drill');
      final run = tester
          .widget<TrueCountDrill>(find.byType(TrueCountDrill))
          .run;
      expect(run.system, CountingSystem.hiLo);
      expect(run.level.number, 2);
    });

    testWidgets('deviations are for Hi-Lo', (tester) async {
      await pumpScreen(
        tester,
        const DrillScreen(args: DrillArgs(DrillId.deviations)),
        settings: const AppSettings(system: CountingSystem.zen),
      );
      expect(_canStart(tester), isFalse);
      await _tap(tester, 'Practise with Hi-Lo');
      expect(_canStart(tester), isTrue);
    });

    testWidgets('Fab 4 asks for surrender, for this drill only', (
      tester,
    ) async {
      final services = await pumpScreen(
        tester,
        const DrillScreen(args: DrillArgs(DrillId.deviations, level: 3)),
      );
      expect(_canStart(tester), isFalse);
      await _tap(tester, 'Allow it for this drill');
      await _tap(tester, 'Start drill');
      expect(find.byType(DeviationsDrill), findsOneWidget);
      expect(services.settings.value.rules.lateSurrender, isFalse);
    });

    testWidgets('Fab 4 starts at once when surrender is on', (tester) async {
      await pumpScreen(
        tester,
        const DrillScreen(args: DrillArgs(DrillId.deviations, level: 3)),
        settings: const AppSettings(rules: GameRules(lateSurrender: true)),
      );
      expect(find.byType(DeviationsDrill), findsOneWidget);
    });
  });

  testWidgets('hands to review start at once as level 0', (tester) async {
    await pumpScreen(
      tester,
      const DrillScreen(
        args: DrillArgs(DrillId.basicStrategy, focus: ['h16v10']),
      ),
    );
    final run = tester
        .widget<BasicStrategyDrill>(find.byType(BasicStrategyDrill))
        .run;
    expect(run.level.number, 0);
    expect(run.focus, ['h16v10']);
  });

  testWidgets('own pace sets cards, group size and speed', (tester) async {
    await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.runningCount)),
    );
    await _tap(tester, 'Your own pace');
    for (final name in [
      'Cards at a time, more',
      'Cards per round, less',
      'Seconds on screen, less',
      'Seconds on screen, less',
    ]) {
      await tester.ensureVisible(find.byTooltip(name));
      await tester.pump();
      await tester.tap(find.byTooltip(name));
      await tester.pump();
    }
    await _tap(tester, 'Start drill');
    final level = tester
        .widget<RunningCountDrill>(find.byType(RunningCountDrill))
        .run
        .level;
    expect(level.number, 0);
    expect(level.perFlash, 2);
    expect(level.cardsPerItem, 15);
    expect(level.interval, const Duration(seconds: 1));
  });

  testWidgets('a run with nothing right is no best', (tester) async {
    final services = await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.cardFlash, level: 1)),
    );
    final drill = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill));
    drill.onFinished(
      _result(drill.run, correct: 0, qualified: false),
      const [],
    );
    await tester.pumpAndSettle();
    expect(find.byType(DrillResults), findsOneWidget);
    expect(find.textContaining('New best'), findsNothing);
    expect(find.textContaining('Best 0%'), findsNothing);
    expect(services.stats.best(DrillId.cardFlash, 'hiLo', 1), isNull);
  });

  testWidgets('a first run below the pass mark is not celebrated', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.cardFlash, level: 1)),
    );
    final drill = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill));
    drill.onFinished(
      _result(drill.run, correct: 9, qualified: false),
      const [],
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('New best'), findsNothing);
  });

  testWidgets('a screen reader gets its own bests', (tester) async {
    await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.runningCount)),
      screenReader: true,
    );
    expect(
      find.text('Self-paced while your screen reader is on.'),
      findsOneWidget,
    );
    await _tap(tester, 'Start drill');
    final run = tester
        .widget<RunningCountDrill>(find.byType(RunningCountDrill))
        .run;
    expect(run.variant, 'hiLo-self');
    expect(run.selfPaced, isTrue);
  });

  testWidgets('setup and results targets are labelled', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(
      tester,
      const DrillScreen(args: DrillArgs(DrillId.runningCount)),
      size: const Size(390, 1800), // nothing cut off at a scroll edge
    );
    await _tap(tester, 'Your own pace');
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  for (final id in DrillId.values) {
    testLayouts('${id.name} setup', () => DrillScreen(args: DrillArgs(id)));
  }

  testLayouts(
    'setup with a notice',
    () => const DrillScreen(args: DrillArgs(DrillId.deviations, level: 3)),
  );

  testLayouts(
    'results',
    () => const DrillScreen(args: DrillArgs(DrillId.cardFlash, level: 1)),
    after: (tester) async {
      final drill = tester.widget<CardFlashDrill>(find.byType(CardFlashDrill));
      drill.onFinished(_result(drill.run), [
        for (var i = 0; i < 5; i++)
          const DrillMistake('5♦ and K♠', '0', 'No answer in time'),
      ]);
      await tester.pump();
      expect(find.byType(ResultSummary), findsOneWidget);
    },
  );
}
