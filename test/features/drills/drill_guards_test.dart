import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/features/drills/card_flash_drill.dart';
import 'package:ace_count/features/drills/countdown_drill.dart';
import 'package:ace_count/features/drills/drill_screen.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/features/drills/running_count_drill.dart';
import 'package:ace_count/features/progress/drill_record.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';

DrillResult _result(DrillId id, int level, {int correct = 8}) => DrillResult(
  id: id,
  variant: drillVariant(
    id,
    system: CountingSystem.hiLo,
    rules: const GameRules(),
  ),
  level: level,
  correct: correct,
  attempts: 30,
  bestStreak: 1,
  elapsed: const Duration(seconds: 9),
  median: const Duration(seconds: 1),
  completed: true,
  qualified: false,
  at: DateTime(2026, 5, 4),
);

DrillRun _run(DrillId id, int level, {bool selfPaced = false}) => DrillRun(
  id: id,
  level: drillLevels[id]![level - 1],
  system: CountingSystem.hiLo,
  variant: 'hiLo${selfPaced ? '-self' : ''}',
);

void main() {
  testWidgets('every drill opens again after a run outside the levels', (
    tester,
  ) async {
    for (final id in DrillId.values) {
      final store = MemoryKeyValueStore();
      final before = await AppServices.load(store);
      before.stats.addDrill(_result(id, 0));
      await before.stats.retrySave();
      await pumpScreen(
        tester,
        DrillScreen(key: ValueKey(id), args: DrillArgs(id)),
        store: store,
      );
      expect(tester.takeException(), isNull, reason: id.name);
      expect(find.text('Start drill'), findsOneWidget, reason: id.name);
    }
  });

  testWidgets('overshooting the countdown does not answer it', (tester) async {
    await pumpScreen(
      tester,
      CountdownDrill(
        run: _run(DrillId.deckCountdown, 4),
        onFinished: (_, _) {},
      ),
    );
    await tester.pump(settleTime);
    final button = tester.getCenter(find.text('Turn the first card'));
    await tester.tapAt(button);
    await tester.pump();
    await tester.pump(settleTime);
    await tester.pump(const Duration(milliseconds: 100));
    // As fast as the level asks for, then a few taps too many.
    for (var i = 0; i < 50; i++) {
      await tester.tapAt(button);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Give the count'), findsOneWidget);
    for (var i = 0; i < 8; i++) {
      await tester.tapAt(button);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('What is the count?'), findsOneWidget);
    expect(find.text('?'), findsOneWidget);
    final check = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Check'),
    );
    expect(check.onPressed, isNull);
  });

  testWidgets('a double tap on Next leaves the next card alone', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      CardFlashDrill(run: _run(DrillId.cardFlash, 1), onFinished: (_, _) {}),
    );
    for (var i = 1; i <= 5; i++) {
      final card = tester
          .widget<PlayingCardView>(find.byType(PlayingCardView))
          .card!;
      final wrong = CountingSystem.hiLo.tag(card.rank) == 1 ? -1 : 1;
      await tester.pump(settleTime);
      await tester.tap(
        find.descendant(
          of: find.byType(SignedChoiceBar),
          matching: find.text(signed(wrong)),
        ),
      );
      await tester.pump();
      await tester.pump(settleTime);
      final next = tester.getCenter(find.text('Next'));
      await tester.tapAt(next);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(next);
      await tester.pump();
      expect(find.text('$i of 30'), findsOneWidget);
      expect(find.byType(FeedbackPanel), findsNothing);
    }
  });

  testWidgets('each new card is on the live node itself', (tester) async {
    final semantics = tester.ensureSemantics();
    Future<void> press(String label) async {
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, label))
          .onPressed!();
      await tester.pump();
    }

    String card() => tester
        .widget<PlayingCardView>(find.byType(PlayingCardView))
        .card!
        .spoken;

    await pumpScreen(
      tester,
      RunningCountDrill(
        run: _run(DrillId.runningCount, 1, selfPaced: true),
        onFinished: (_, _) {},
      ),
      screenReader: true,
    );
    await press('Show the cards');
    for (var i = 1; i <= 3; i++) {
      expect(liveLabels(tester), contains('${card()}. Card $i of 10'));
      await press('Next');
    }

    await pumpScreen(
      tester,
      CountdownDrill(
        run: _run(DrillId.deckCountdown, 1, selfPaced: true),
        onFinished: (_, _) {},
      ),
      screenReader: true,
    );
    await press('Turn the first card');
    expect(liveLabels(tester), contains(card()));
    await press('Next card');
    expect(liveLabels(tester), contains(card()));

    await pumpScreen(
      tester,
      CardFlashDrill(
        run: _run(DrillId.cardFlash, 1, selfPaced: true),
        onFinished: (_, _) {},
      ),
      screenReader: true,
    );
    expect(liveLabels(tester), contains(card()));
    semantics.dispose();
  });

  testWidgets('a best reads the same in Practice and Progress', (tester) async {
    final services = await pumpScreen(tester, const SizedBox());
    final result = _result(DrillId.cardFlash, 1);
    services.stats.addDrill(result);
    final record = DrillRecord.read(
      services.stats,
      services.settings.value,
      DrillId.cardFlash,
    );
    expect(bestLabel(result), startsWith('Best 26%'));
    expect(record.bestText, startsWith('26%'));
    // 59.96 s is close to a tenth either way.
    final slow = DrillResult(
      id: DrillId.deckCountdown,
      variant: 'hiLo',
      level: 2,
      correct: 1,
      attempts: 1,
      bestStreak: 1,
      elapsed: const Duration(milliseconds: 59960),
      completed: true,
      qualified: true,
      at: DateTime(2026),
    );
    services.stats.addDrill(slow);
    final countdown = DrillRecord.read(
      services.stats,
      services.settings.value,
      DrillId.deckCountdown,
    );
    expect(bestLabel(slow), 'Best 60.0 s');
    expect(countdown.bestText, '60.0 s, level 2');
    expect(countdown.lastText, '60.0 s, level 2');
    expect(percent(0.29), '29%');
    expect(percent(1), '100%');
  });
}
