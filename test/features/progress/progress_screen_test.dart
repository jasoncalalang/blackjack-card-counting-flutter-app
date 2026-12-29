import 'dart:convert';

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/features/progress/drill_record.dart';
import 'package:ace_count/features/progress/progress_screen.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/state/stores.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';

DrillResult result(
  DrillId id, {
  String? variant,
  int level = 1,
  int correct = 9,
  int attempts = 10,
  int secs = 40,
  bool completed = true,
  bool qualified = false,
}) => DrillResult(
  id: id,
  variant:
      variant ??
      drillVariant(id, system: CountingSystem.hiLo, rules: const GameRules()),
  level: level,
  correct: correct,
  attempts: attempts,
  bestStreak: 0,
  elapsed: Duration(seconds: secs),
  completed: completed,
  qualified: qualified,
  at: DateTime(2026, 12),
);

void fill(StatsStore stats) {
  for (final correct in [6, 7, 7, 8, 9]) {
    stats.addDrill(
      result(DrillId.cardFlash, correct: correct, qualified: correct == 9),
    );
  }
  final key = const GameRules().statKey;
  stats
    ..recordCell(key, 'h16v10', false)
    ..recordCell(key, 'h16v10', false)
    ..recordCell(key, 'h12v3', false)
    ..recordCell(key, 'h12v3', true)
    ..recordCell(key, 'h11v6', true)
    ..addRound(hands: 12, decisions: 20, correct: 18, net: 24000)
    ..addCountCheck(exact: true, close: false)
    ..addCountCheck(exact: false, close: true);
}

void main() {
  DrillRecord read(StatsStore stats, DrillId id, [AppSettings? settings]) =>
      DrillRecord.read(stats, settings ?? const AppSettings(), id);

  group('drill record', () {
    late StatsStore stats;
    setUp(() => stats = StatsStore(MemoryKeyValueStore()));

    test('untried', () {
      final r = read(stats, DrillId.trueCount);
      expect(
        (r.tried, r.bestText, r.lastText, r.trend),
        (false, null, null, null),
      );
    });

    test('best is from the highest finished level, last may be partial', () {
      stats
        ..addDrill(result(DrillId.runningCount, correct: 10, qualified: true))
        ..addDrill(result(DrillId.runningCount, level: 2, correct: 7))
        ..addDrill(
          result(
            DrillId.runningCount,
            level: 3,
            correct: 1,
            attempts: 2,
            completed: false,
          ),
        )
        ..addDrill(
          result(
            DrillId.runningCount,
            attempts: 0,
            correct: 0,
            completed: false,
          ),
        );
      final r = read(stats, DrillId.runningCount);
      expect(r.bestText, '70%, level 2');
      expect(r.lastText, '50%, level 3, ended early');
      expect(r.levelText, 'Passed level 1 of 5');
      expect(r.runs, hasLength(3));
    });

    test('keeps systems and rules apart, joins self-paced runs', () {
      stats
        ..addDrill(result(DrillId.cardFlash, variant: 'ko'))
        ..addDrill(result(DrillId.cardFlash, variant: 'hiLo-self'));
      expect(read(stats, DrillId.cardFlash).runs, hasLength(1));
      stats.addDrill(result(DrillId.basicStrategy));
      expect(
        read(
          stats,
          DrillId.basicStrategy,
          const AppSettings(rules: GameRules(hitSoft17: true)),
        ).tried,
        isFalse,
      );
    });

    test('finds results kept under other rules or another system', () {
      stats
        ..addDrill(
          result(
            DrillId.deviations,
            variant: 'S17-DAS-LS',
            level: 3,
            qualified: true,
          ),
        )
        ..addDrill(result(DrillId.deviations, variant: 'S17-DAS-LS', level: 2))
        ..addDrill(result(DrillId.trueCount));
      final fab4 = read(stats, DrillId.deviations);
      expect(fab4.runs, hasLength(1), reason: 'only level 3 adds surrender');
      expect(fab4.levelText, 'Passed level 3 of 5');
      const ko = AppSettings(system: CountingSystem.ko);
      expect(read(stats, DrillId.trueCount, ko).runs, hasLength(1));
    });

    test('the better of a timed and a self-paced run is the best', () {
      for (final (timed, own, best) in [(5, 10, '100%'), (9, 5, '90%')]) {
        final both = StatsStore(MemoryKeyValueStore())
          ..addDrill(result(DrillId.cardFlash, correct: timed))
          ..addDrill(
            result(DrillId.cardFlash, variant: 'hiLo-self', correct: own),
          );
        expect(read(both, DrillId.cardFlash).bestText, '$best, level 1');
      }
      // A higher level still comes first.
      stats
        ..addDrill(result(DrillId.cardFlash, level: 2, correct: 6))
        ..addDrill(
          result(DrillId.cardFlash, variant: 'hiLo-self', correct: 10),
        );
      expect(read(stats, DrillId.cardFlash).bestText, '60%, level 2');
    });

    test('other drills do not take away runs', () {
      for (var i = 0; i < 20; i++) {
        stats
          ..addDrill(result(DrillId.trueCount))
          ..addDrill(result(DrillId.runningCount, completed: false));
      }
      for (var i = 0; i < 300; i++) {
        stats.addDrill(result(DrillId.cardFlash));
      }
      final trueCount = read(stats, DrillId.trueCount);
      expect((trueCount.count, trueCount.lastText), (20, '90%, level 1'));
      expect(trueCount.trend, isNotNull);
      final running = read(stats, DrillId.runningCount);
      expect((running.count, running.tried), (20, true));
      expect(read(stats, DrillId.cardFlash).count, 300);
    });

    test('runs that left the history of 1.0.0 still count as one', () async {
      final best = jsonEncode(result(DrillId.trueCount).toJson());
      stats = StatsStore(
        MemoryKeyValueStore({
          'ace_count.stats':
              '{"v":1,"data":{"drills":[],"skills":{'
              '"trueCount/hiLo/1":{"best":$best,"days":[]},'
              '"runningCount/hiLo/1":{"best":null,"days":[]}}}}',
        }),
      );
      await stats.load();
      final trueCount = read(stats, DrillId.trueCount);
      expect((trueCount.count, trueCount.bestText), (1, '90%, level 1'));
      final running = read(stats, DrillId.runningCount);
      expect((running.count, running.tried), (1, true));
      stats.addDrill(result(DrillId.trueCount));
      expect(read(stats, DrillId.trueCount).count, 2);
    });

    test('trend needs five runs and keeps the last twenty', () {
      for (var i = 0; i < 4; i++) {
        stats.addDrill(result(DrillId.cardFlash, correct: 5));
      }
      expect(read(stats, DrillId.cardFlash).trend, isNull);
      stats.addDrill(result(DrillId.cardFlash));
      expect(
        read(stats, DrillId.cardFlash).trend!.summary,
        'Accuracy over 5 runs, from 50% to 90%',
      );
      for (var i = 0; i < 30; i++) {
        stats.addDrill(result(DrillId.cardFlash, correct: 8));
      }
      expect(read(stats, DrillId.cardFlash).trend!.values, hasLength(20));
    });

    test('countdown shows time, and only for exact counts', () {
      stats.addDrill(
        result(DrillId.deckCountdown, correct: 0, attempts: 1, secs: 10),
      );
      expect(read(stats, DrillId.deckCountdown).bestText, isNull);
      for (final secs in [80, 70, 60, 50, 40]) {
        stats.addDrill(
          result(DrillId.deckCountdown, correct: 1, attempts: 1, secs: secs),
        );
      }
      final r = read(stats, DrillId.deckCountdown);
      expect(r.bestText, '40.0 s, level 1');
      expect(r.trend!.values, [1, 0.875, 0.75, 0.625, 0.5]);
      expect(r.trend!.summary, contains('from 80.0 s to 40.0 s'));
    });
  });

  testWidgets('empty state offers a drill', (tester) async {
    await pumpScreen(tester, const ProgressScreen());
    expect(find.textContaining('No results yet'), findsOneWidget);
    await tester.tap(find.text('Try a drill'));
    await tester.pumpAndSettle();
    expect(find.text('route:/drill'), findsOneWidget);
  });

  testWidgets('shows figures as they come in, chart included', (tester) async {
    final handle = tester.ensureSemantics();
    final services = await pumpScreen(tester, const ProgressScreen());
    fill(services.stats);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Hands played, 12'), findsOneWidget);
    expect(find.bySemanticsLabel('Decisions right, 90%'), findsOneWidget);
    expect(find.bySemanticsLabel('Count checks exact, 50%'), findsOneWidget);
    expect(find.text('18 of 20 right'), findsOneWidget);
    expect(find.text('Count checks within 1'), findsOneWidget);
    expect(find.text('1,240'), findsOneWidget);
    expect(find.text('Short-run results are mostly luck.'), findsOneWidget);
    expect(find.byType(Sparkline), findsOneWidget);
    expect(find.text('Accuracy over 5 runs, from 60% to 90%'), findsOneWidget);
    expect(find.text('Not tried yet'), findsNWidgets(5));
    handle.dispose();
  });

  group('review', () {
    late DrillArgs? opened;

    Future<AppServices> open(WidgetTester tester) async {
      opened = null;
      final services = await pumpScreen(
        tester,
        Navigator(
          onGenerateRoute: (s) {
            if (s.arguments case final DrillArgs args) opened = args;
            return MaterialPageRoute<void>(
              builder: (_) =>
                  opened == null ? const ProgressScreen() : const SizedBox(),
            );
          },
        ),
      );
      fill(services.stats);
      await tester.pumpAndSettle();
      return services;
    }

    testWidgets('one hand', (tester) async {
      await open(tester);
      final row = find.text('12 against 3');
      await tester.ensureVisible(row);
      await tester.tap(row);
      expect(opened!.id, DrillId.basicStrategy);
      expect(opened!.focus, ['h12v3']);
    });

    testWidgets('all of them, worst first', (tester) async {
      await open(tester);
      expect(find.text('Missed 2 of 2 times'), findsOneWidget);
      final button = find.text('Practise these');
      await tester.ensureVisible(button);
      await tester.tap(button);
      expect(opened!.focus, ['h16v10', 'h12v3']);
    });

    testWidgets('follows the rules in use', (tester) async {
      final services = await open(tester);
      services.settings.update(
        (s) => s.copyWith(rules: const GameRules(hitSoft17: true)),
      );
      await tester.pumpAndSettle();
      expect(find.text('No mistakes to review.'), findsOneWidget);
      expect(find.text('Practise these'), findsNothing);
    });
  });

  Future<void> filled(WidgetTester tester) async {
    final context = tester.element(find.byType(ProgressScreen));
    fill(AppScope.of(context).stats);
    await tester.pumpAndSettle();
  }

  testWidgets('labelled tap targets and contrast', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(
      tester,
      const ProgressScreen(),
      size: const Size(390, 3000),
    );
    await filled(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testLayouts('progress, empty', () => const ProgressScreen());
  testLayouts('progress', () => const ProgressScreen(), after: filled);
}
