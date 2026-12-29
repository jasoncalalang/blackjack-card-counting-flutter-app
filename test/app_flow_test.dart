import 'dart:math';

import 'package:ace_count/app/app.dart';
import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/strategy/advisor.dart';
import 'package:ace_count/features/drills/drill_results.dart';
import 'package:ace_count/features/drills/drill_screen.dart';
import 'package:ace_count/features/learn/content/lessons.dart';
import 'package:ace_count/features/onboarding/onboarding_screen.dart';
import 'package:ace_count/features/table/table_felt.dart';
import 'package:ace_count/features/table/table_screen.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'features/learn/lesson_driver.dart';

void main() {
  testWidgets('a learner starts, leaves, comes back and passes a lesson', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    const id = 'card_values';
    final lesson = lessons.singleWhere((l) => l.id == id);
    final store = MemoryKeyValueStore();
    final driver = LessonDriver(tester);

    /// Starts the app from what [store] holds, as after closing it.
    Future<AppServices> launch() async {
      await tester.pumpWidget(const SizedBox.shrink());
      final services = await AppServices.load(store);
      await tester.pumpWidget(AceCountApp(services: services));
      await tester.pumpAndSettle();
      return services;
    }

    await launch();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I know blackjack, not counting'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I understand'));
    await tester.pumpAndSettle();
    expect(driver.step.id, lesson.steps.first.id);
    await driver.play();
    await driver.play();
    await tester.pumpAndSettle();

    var services = await launch();
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(services.settings.value.start, StartPoint.player);
    expect(services.progress.of(id).stepId, lesson.steps[2].id);
    final resume = find.textContaining('Step 3 of ${lesson.steps.length}');
    expect(resume, findsWidgets);
    await driver.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pumpAndSettle();
    expect(driver.step.id, lesson.steps[2].id);
    await driver.finish(steps: lesson.steps.length - 2);
    await tester.pumpAndSettle();

    services = await launch();
    expect(services.progress.of(id).completed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one visit: onboarding, a lesson, its drill, then the table', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final store = MemoryKeyValueStore();
    final driver = LessonDriver(tester);
    var services = await AppServices.load(
      store,
      newRandom: () => Random(4),
      now: tester.binding.clock.now,
    );
    await tester.pumpWidget(AceCountApp(services: services));
    await tester.pumpAndSettle();

    // Onboarding opens the card values lesson.
    for (final label in [
      'Continue',
      'I know blackjack, not counting',
      'Continue',
      'I understand',
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    final lesson = lessonById('card_values')!;
    await driver.finish(steps: lesson.steps.length);
    await tester.pumpAndSettle();
    expect(find.text('5 of 5'), findsOneWidget);
    expect(services.progress.of(lesson.id).completed, isTrue);

    // The lesson sends the learner to its drill.
    await driver.tapText(lesson.links.single.label);
    await tester.pumpAndSettle();
    expect(find.byType(DrillScreen), findsOneWidget);
    await tester.pump(settleTime);
    final level = drillLevels[DrillId.cardFlash]!.first;
    for (var i = 0; i < level.items; i++) {
      final card = tester
          .widget<PlayingCardView>(find.byType(PlayingCardView))
          .card!;
      await tester.tap(
        find.descendant(
          of: find.byType(SignedChoiceBar),
          matching: find.text(signed(CountingSystem.hiLo.tag(card.rank))),
        ),
      );
      await tester.pump();
      await tester.pump(Motion.advance);
    }
    await tester.pumpAndSettle();
    expect(find.byType(DrillResults), findsOneWidget);
    expect(find.text('${level.items} of ${level.items}'), findsOneWidget);
    expect(
      services.stats.status(DrillId.cardFlash, 'hiLo', 1),
      SkillStatus.proficient,
    );
    await tester.pump(settleTime);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await driver.tapText('Back to lessons');
    await tester.pumpAndSettle();

    // A round at the table, played as the charts say.
    Future<void> visit(String destination) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(destination),
        ),
      );
      await tester.pumpAndSettle();
    }

    await visit('Practice');
    await tester.tap(find.text('Follow along'));
    await tester.pumpAndSettle();
    expect(find.byType(TableScreen), findsOneWidget);
    await tester.tap(find.text('Deal'));
    final rules = services.settings.value.rules;
    var plays = 0;
    for (var turn = 0; turn < 20; turn++) {
      // Dealing runs on timers, one card at a time.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      if (find.text('Next hand').evaluate().isNotEmpty) break;
      if (find.text('No insurance').evaluate().isNotEmpty) {
        await tester.tap(find.text('No insurance'));
        plays++;
        continue;
      }
      final table = tester.widget<TableFelt>(find.byType(TableFelt)).table;
      final advice = StrategyAdvisor(rules).advise(
        hand: BlackjackHand(
          table.hands[table.activeHand].cards,
          fromSplit: table.hands.length > 1,
        ),
        dealerUp: table.dealer.first.rank,
        legal: table.legalActions,
      );
      await driver.tapText(advice.action.label);
      plays++;
    }
    expect(find.text('Next hand'), findsOneWidget);
    expect(plays, greaterThan(0), reason: 'this seed deals no blackjack');
    final played = services.stats.table;
    expect((played.rounds, played.decisions), (1, plays));
    expect(played.correct, plays);
    // The count on show is the count of every card on the table.
    final table = tester.widget<TableFelt>(find.byType(TableFelt)).table;
    expect(
      table.running,
      [
        ...table.dealer,
        for (final hand in table.hands) ...hand.cards,
      ].fold<int>(0, (sum, c) => sum + CountingSystem.hiLo.tag(c.rank)),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(TableScreen), findsNothing);

    // The results are on the progress page, and still there next time.
    await visit('Reference');
    await visit('Progress');
    expect(find.text('$plays of $plays right'), findsOneWidget);
    expect(find.text('Passed level 1 of 4'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    services = await AppServices.load(store);
    expect(services.stats.table.rounds, 1);
    expect(services.stats.table.bankroll, played.bankroll);
    expect(services.progress.of(lesson.id).completed, isTrue);
    expect(tester.takeException(), isNull);
  });
}
