import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/content/lessons.dart';
import 'package:ace_count/features/learn/player/decision_steps.dart';
import 'package:ace_count/features/learn/player/lesson_player.dart';
import 'package:ace_count/features/learn/player/quiz_results.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/pump.dart';
import '../fake_lessons.dart';
import '../lesson_driver.dart';

LessonStep _step(String id) => [
  for (final lesson in lessons) ...[
    ...lesson.steps,
    for (final item in lesson.quiz) item.step,
  ],
].firstWhere((s) => s.id == id);

/// A lesson with [step] first, then a page, or a quiz that starts with it.
Lesson _with(LessonStep step, {bool quiz = false}) => Lesson(
  id: 'one',
  number: 1,
  title: 'One',
  summary: '',
  minutes: 1,
  outcome: '',
  steps: [step, const ExplainStep('one.end', 'End', 'Done.')],
  quiz: [if (quiz) QuizItem(step, review: step.id)],
);

const _small = [Size(390, 844), Size(320, 568), Size(844, 390)];

void main() {
  Future<LessonDriver> play(
    WidgetTester tester,
    Lesson lesson, {
    bool quizOnly = false,
    bool openSteps = false,
    MemoryKeyValueStore? store,
    Size size = const Size(390, 844),
    bool screenReader = false,
  }) async {
    await pumpScreen(
      tester,
      LessonPlayer(
        key: UniqueKey(),
        lesson: lesson,
        quizOnly: quizOnly,
        openSteps: openSteps,
      ),
      store: store,
      size: size,
      screenReader: screenReader,
    );
    await tester.pump();
    return LessonDriver(tester);
  }

  group('with only the quiz left', () {
    Future<MemoryKeyValueStore> atQuiz() async {
      final store = MemoryKeyValueStore();
      final before = await AppServices.load(store);
      before.progress.setStep('one', quizStepId);
      await before.progress.retrySave();
      return store;
    }

    testWidgets('the steps can be opened from the quiz', (tester) async {
      final driver = await play(tester, fakeLesson(), store: await atQuiz());
      expect(find.textContaining('Quiz, 1 of 5'), findsOneWidget);
      await driver.tapText('Go through the lesson');
      expect(find.text('1 of 4'), findsOneWidget);
    });

    testWidgets('and from a failed result', (tester) async {
      final driver = await play(tester, fakeLesson(), store: await atQuiz());
      await driver.finish(wrong: {0, 1});
      expect(find.text('Not there yet'), findsOneWidget);
      await driver.tapText('Go through the lesson');
      expect(driver.step.id, 'one.hello');
    });

    testWidgets('and straight away', (tester) async {
      final driver = await play(
        tester,
        fakeLesson(),
        store: await atQuiz(),
        openSteps: true,
      );
      expect(driver.step.id, 'one.hello');
    });
  });

  testWidgets('a double tap does not skip a page or the feedback', (
    tester,
  ) async {
    Future<void> twice(Finder target) async {
      await tester.pump(settleTime);
      final at = tester.getCenter(target);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(at);
      await tester.pump();
    }

    var driver = await play(tester, fakeLesson());
    await twice(driver.primary);
    expect(driver.step.id, 'one.tags');

    driver = await play(tester, _with(_step('true_count.tc_a')));
    await driver.setRail(2);
    await twice(driver.primary);
    expect(driver.step.id, 'true_count.tc_a');
    expect(find.byType(FeedbackPanel), findsOneWidget);

    // Twice the same wrong answer is one try.
    driver = await play(tester, _with(_step('blackjack_basics.dealer_play')));
    await twice(find.text('You, with 20'));
    expect(find.textContaining('The answer is'), findsNothing);
  });

  group('the numbers to work with are on screen', () {
    for (final size in _small) {
      for (final id in [
        'true_count.tc_a',
        'true_count.tc_b',
        'true_count.q1',
        'bet_sizing.q3',
      ]) {
        testWidgets('$id at ${size.width.toInt()}x${size.height.toInt()}', (
          tester,
        ) async {
          await play(
            tester,
            _with(_step(id), quiz: true),
            size: size,
            quizOnly: true,
          );
          await tester.pump(settleTime);
          for (final label in ['Running count', 'Decks left']) {
            expect(find.text(label).hitTestable(), findsOneWidget);
          }
        });
      }

      testWidgets('the rail hint is not cut off at '
          '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        final driver = await play(
          tester,
          _with(_step('true_count.tc_a')),
          size: size,
        );
        final hint = tester.getRect(find.textContaining('Move the bead'));
        expect(
          hint.bottom,
          lessThanOrEqualTo(tester.getRect(driver.primary).top),
        );
      });
    }
  });

  group('the chart exercise', () {
    final step = _step('basic_strategy.find_cell');
    for (final size in _small) {
      testWidgets('keeps the question in view, ${size.width.toInt()}x'
          '${size.height.toInt()}', (tester) async {
        final driver = await play(tester, _with(step), size: size);
        tester.widget<StrategyGrid>(find.byType(StrategyGrid)).onTap!(5, 2);
        await tester.pump();
        expect(find.byType(FeedbackPanel), findsNothing, reason: 'only picked');
        await driver.next();
        await tester.pumpAndSettle();
        await tester.pump(settleTime);
        expect(find.textContaining('That is hard 5'), findsOneWidget);
        expect(
          find.text('Find: Hard 9 against 2').hitTestable(),
          findsOneWidget,
        );
        expect(driver.primary.hitTestable(), findsOneWidget);
      });
    }

    testWidgets('can be answered from the menus', (tester) async {
      final driver = await play(tester, _with(step));
      final menus = find.byType(DropdownButton<int>);
      for (final (i, choice) in ['9', '2'].indexed) {
        await tester.pump(settleTime);
        expect(tester.getSize(menus.at(i)).height, greaterThanOrEqualTo(48));
        await tester.tap(menus.at(i));
        await tester.pumpAndSettle();
        await tester.tap(find.text(choice).last);
        await tester.pumpAndSettle();
      }
      await driver.next();
      expect(
        tester.widget<FeedbackPanel>(find.byType(FeedbackPanel)).correct,
        isTrue,
      );
    });
  });

  testWidgets('the tray question starts as a question', (tester) async {
    final driver = await play(tester, _with(_step('true_count.tray_a')));
    expect(find.text('?'), findsOneWidget);
    expect(find.textContaining('Set your answer'), findsOneWidget);
    expect(driver.canGoOn, isFalse);
    await driver.tapText('?');
    expect(find.text('3'), findsOneWidget);
    expect(driver.canGoOn, isTrue);
  });

  testWidgets('new cards are read out', (tester) async {
    final semantics = tester.ensureSemantics();
    Future<void> expectLive(String id, String words, {int next = 0}) async {
      final driver = await play(tester, _with(_step(id)), screenReader: true);
      for (var i = 0; i < next; i++) {
        await driver.next();
      }
      expect(liveLabels(tester), contains(contains(words)), reason: id);
    }

    await expectLive('card_values.tag_low', ' of ');
    await expectLive('running_count.negative', '10 of diamonds', next: 1);
    await expectLive('deviations.twelves', 'True count plus 1');
    await expectLive('deviations.insurance_when', 'one card face down');
    await expectLive('at_the_table.hand_1', '5 of diamonds', next: 1);

    final driver = await play(
      tester,
      _with(_step('blackjack_basics.values')),
      screenReader: true,
    );
    await driver.tap(find.byType(AcePanel).first);
    expect(liveLabels(tester), contains(contains('This is 7.')));
    semantics.dispose();
  });

  test('feedback names the index when the count decides the hand', () {
    final reasons = [
      for (final c in (_step('deviations.twelves') as DecisionStep).cases)
        judge(c).reason,
    ];
    expect(reasons, [
      'Below true +2, hit 12 against 3.',
      'At true +2 or higher, stand on 12 against 3.',
      'Below true +3, hit 12 against 2.',
      'At true +3 or higher, stand on 12 against 2.',
    ]);
  });

  test('missed questions say which count is which', () {
    expect(
      inWords(_step('true_count.q3')).question,
      'Running count \u22127, 4 decks left: what is the true count?',
    );
    expect(inWords(_step('other_systems.q4')).question, endsWith('in Zen'));
  });

  testWidgets('a question that is also the title is shown once', (
    tester,
  ) async {
    const step = TrueCountStep('t.a', 'What is the true count?', 7, 2);
    await play(tester, _with(step));
    expect(find.text('What is the true count?'), findsOneWidget);
  });

  test('a question about another system cannot be answered with Hi-Lo', () {
    for (final lesson in lessons) {
      for (final step in [for (final q in lesson.quiz) q.step]) {
        if (step is! CountStep || step.system == CountingSystem.hiLo) continue;
        final hiLo = CountStep('x', '', step.groups, start: step.start);
        expect(countAnswer(step), isNot(countAnswer(hiLo)), reason: step.id);
      }
    }
  });

  test('count tables opened from a lesson use Hi-Lo', () {
    for (final lesson in lessons.where((l) => l.id != 'blackjack_basics')) {
      for (final link in [
        ...lesson.links,
        for (final s in lesson.steps)
          if (s is LaunchStep) s.target,
      ]) {
        if (link.table case final table?) {
          expect(table.system, CountingSystem.hiLo, reason: link.label);
        }
      }
    }
  });
}
