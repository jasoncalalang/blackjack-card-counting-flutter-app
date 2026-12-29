import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/drills/practice_screen.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump.dart';

DrillResult _result(
  DrillId id,
  int level, {
  String variant = 'hiLo',
  int correct = 28,
  int attempts = 30,
  bool completed = true,
}) => DrillResult(
  id: id,
  variant: variant,
  level: level,
  correct: correct,
  attempts: attempts,
  bestStreak: 9,
  elapsed: const Duration(milliseconds: 28400),
  median: const Duration(milliseconds: 1230),
  completed: completed,
  qualified: completed,
  at: DateTime(2026, 5, 4),
);

void main() {
  testWidgets('lists the table, six drills and the counter', (tester) async {
    await pumpScreen(tester, const PracticeScreen());
    expect(find.text('Practice table'), findsOneWidget);
    for (final id in DrillId.values) {
      expect(find.text(id.title), findsOneWidget);
    }
    expect(find.text('Not tried yet'), findsNWidgets(6));
    expect(find.text('Count a real deck'), findsOneWidget);
    expect(find.textContaining('Do not use this at a casino'), findsOneWidget);
  });

  testWidgets('shows the best at the highest level finished', (tester) async {
    final services = await pumpScreen(tester, const PracticeScreen());
    services.stats
      ..addDrill(_result(DrillId.cardFlash, 1, correct: 30))
      ..addDrill(_result(DrillId.cardFlash, 2))
      ..addDrill(_result(DrillId.deckCountdown, 3, correct: 1, attempts: 1))
      ..addDrill(_result(DrillId.trueCount, 1, completed: false))
      ..addDrill(_result(DrillId.runningCount, 1, variant: 'zen'));
    await tester.pump();
    expect(find.text('Level 2: Best 93%, 1.3 s'), findsOneWidget);
    expect(find.text('Level 3: Best 28.4 s'), findsOneWidget);
    expect(find.text('No full run yet'), findsOneWidget);
    expect(find.text('Not tried yet'), findsNWidgets(3));
  });

  testWidgets('true count results show in Hi-Lo when the system is KO', (
    tester,
  ) async {
    final services = await pumpScreen(
      tester,
      const PracticeScreen(),
      settings: const AppSettings(system: CountingSystem.ko),
    );
    services.stats.addDrill(_result(DrillId.trueCount, 1));
    await tester.pump();
    expect(find.text('Level 1: Best 93%, 1.3 s'), findsOneWidget);
  });

  for (final (text, route) in [
    ('Go to the table', '/table'),
    ('Count a real deck', '/counter'),
  ]) {
    testWidgets('"$text" opens $route', (tester) async {
      await pumpScreen(tester, const PracticeScreen());
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
      expect(find.text('route:$route'), findsOneWidget);
    });
  }

  Future<void> open(WidgetTester tester, String text) async {
    await pumpScreen(tester, const PracticeScreen());
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('each drill opens its own setup', (tester) async {
    for (final id in DrillId.values) {
      await open(tester, id.title);
      final args = routeArguments(tester, '/drill')! as DrillArgs;
      expect((args.id, args.level), (id, null));
    }
  });

  testWidgets('each stage opens the table for it', (tester) async {
    for (final preset in TablePreset.values) {
      if (preset == TablePreset.custom) continue;
      await open(tester, preset.title);
      expect(routeArguments(tester, '/table'), preset);
    }
    await open(tester, 'Go to the table');
    expect(routeArguments(tester, '/table'), isNull);
  });

  testWidgets('a finished run without a best says what was missing', (
    tester,
  ) async {
    for (final (result, words) in [
      (
        _result(DrillId.deckCountdown, 1, correct: 0, attempts: 1),
        'No exact count yet',
      ),
      (_result(DrillId.cardFlash, 1, correct: 0), 'No right answers yet'),
      (
        _result(DrillId.runningCount, 0, correct: 9, attempts: 10),
        'No level finished yet',
      ),
      (_result(DrillId.cardFlash, 1, completed: false), 'No full run yet'),
    ]) {
      final services = await pumpScreen(tester, const PracticeScreen());
      services.stats.addDrill(result);
      await tester.pump();
      expect(find.text(words), findsOneWidget);
      expect(find.text('Not tried yet'), findsNWidgets(5));
    }
  });

  testWidgets('a drill whose runs have left the history was still tried', (
    tester,
  ) async {
    // As saved by 1.0.0: every run was ended early.
    final store = MemoryKeyValueStore({
      'ace_count.stats':
          '{"v":1,"data":{"drills":[],'
          '"skills":{"runningCount/hiLo/1":{"best":null,"days":[]}}}}',
    });
    await pumpScreen(tester, const PracticeScreen(), store: store);
    expect(find.text('No best result yet'), findsOneWidget);
    expect(find.text('Not tried yet'), findsNWidgets(5));
  });

  testWidgets('tap targets are labelled and large enough', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, const PracticeScreen());
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  testLayouts('practice screen', () => const PracticeScreen());
}
