import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/lesson_player.dart';
import 'package:ace_count/features/learn/player/step_view.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/pump.dart';
import '../fake_lessons.dart';
import '../lesson_driver.dart';

Lesson _one(LessonStep step) => Lesson(
  id: step.id.split('.').first,
  number: 1,
  title: 'One step',
  summary: '',
  minutes: 1,
  outcome: '',
  steps: [step],
  quiz: const [],
);

void main() {
  Future<(AppServices, LessonDriver)> open(
    WidgetTester tester, {
    Lesson? lesson,
    Lesson? next,
    bool quizOnly = false,
    MemoryKeyValueStore? store,
    AppSettings? settings,
    String? at,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool reduceMotion = true,
  }) async {
    final shown = lesson ?? fakeLesson();
    final memory = store ?? MemoryKeyValueStore();
    if (at != null) {
      final before = await AppServices.load(memory);
      before.progress.setStep(shown.id, at);
      await tester.pump();
    }
    final services = await pumpScreen(
      tester,
      LessonPlayer(lesson: shown, next: next, quizOnly: quizOnly),
      store: memory,
      settings: settings,
      size: size,
      textScale: textScale,
      reduceMotion: reduceMotion,
    );
    await tester.pump();
    return (services, LessonDriver(tester));
  }

  group('whole lesson', () {
    testWidgets('is finished by answering everything', (tester) async {
      final (services, driver) = await open(
        tester,
        next: fakeLesson(id: 'two', number: 2, title: 'Lesson two'),
      );
      expect(find.text('1 of 4'), findsOneWidget);
      await driver.finish(steps: 4);

      expect(find.text('Lesson done'), findsOneWidget);
      expect(find.text('5 of 5'), findsOneWidget);
      expect(find.text('You can do Lesson one.'), findsOneWidget);
      final saved = services.progress.of('one');
      expect(saved.completed, isTrue);
      expect(saved.quizBest, 5);

      await driver.tapText('Next lesson: Lesson two');
      await tester.pumpAndSettle();
      expect(find.text('route:/lesson'), findsOneWidget);
    });

    testWidgets('going through it again keeps it finished', (tester) async {
      final store = MemoryKeyValueStore();
      final (first, driver) = await open(tester, store: store);
      await driver.finish(steps: 4);
      final when = first.progress.of('one').completedAt;
      await tester.pumpWidget(const SizedBox());

      final (again, second) = await open(tester, store: store);
      expect(find.text('1 of 4'), findsOneWidget);
      expect(find.text('I know this: take the quiz'), findsNothing);
      await second.finish(steps: 4, wrong: {0, 1, 2});
      expect(find.text('2 of 5'), findsOneWidget);
      final saved = again.progress.of('one');
      expect(saved.completedAt, when);
      expect(saved.quizBest, 5);
    });
  });

  group('resume', () {
    testWidgets('opens at the saved step', (tester) async {
      final store = MemoryKeyValueStore();
      final (_, driver) = await open(tester, store: store);
      await driver.play();
      await driver.play();
      expect(find.text('3 of 4'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      final (services, _) = await open(tester, store: store);
      expect(find.text('3 of 4'), findsOneWidget);
      expect(find.text('Count them'), findsOneWidget);
      expect(services.progress.of('one').stepId, 'one.count');
    });

    testWidgets('an unknown step id starts at the first step', (tester) async {
      final (services, _) = await open(tester, at: 'one.removed');
      expect(find.text('1 of 4'), findsOneWidget);
      expect(services.progress.of('one').stepId, 'one.hello');
    });

    testWidgets('leaving during the quiz restarts only the quiz', (
      tester,
    ) async {
      final store = MemoryKeyValueStore();
      final (_, driver) = await open(tester, store: store);
      for (var i = 0; i < 6; i++) {
        await driver.play();
      }
      expect(find.text('Quiz, 3 of 5'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await open(tester, store: store);
      expect(find.text('Quiz, 1 of 5'), findsOneWidget);
    });

    testWidgets('Back returns, and a finished step can be skipped', (
      tester,
    ) async {
      final (_, driver) = await open(tester, at: 'one.count');
      await driver.tapText('Back');
      expect(find.text('Three cards'), findsOneWidget);
      await driver.tapText('Skip');
      expect(find.text('Count them'), findsOneWidget);
      expect(find.text('Skip'), findsNothing);
    });
  });

  group('two tries', () {
    testWidgets('a hint, then the worked answer', (tester) async {
      final (_, driver) = await open(tester, at: 'one.count');
      while (find.byType(AnswerRail).evaluate().isEmpty) {
        await driver.next();
      }
      await driver.setRail(-1);
      await driver.next();
      expect(find.text('Not quite'), findsOneWidget);
      expect(find.textContaining('wrong side of zero'), findsOneWidget);
      expect(find.textContaining('The count is +1'), findsNothing);
      expect(driver.primaryLabel, 'Check');

      await driver.setRail(-2);
      await driver.next();
      expect(find.textContaining('The count is +1'), findsOneWidget);
      expect(find.byType(CardStrip), findsOneWidget);
      expect(driver.primaryLabel, 'Continue');
      await driver.next();
      expect(find.text('Now drill it'), findsOneWidget);
    });

    testWidgets('a wrong value shakes the card, a right one moves it on', (
      tester,
    ) async {
      final (_, driver) = await open(
        tester,
        at: 'one.tags',
        reduceMotion: false,
      );
      await tester.pumpAndSettle();
      final card = find.descendant(
        of: find.byType(CardSwap),
        matching: find.byType(PlayingCardView),
      );
      final middle = tester.getCenter(card).dx;
      Finder tag(String text) => find.descendant(
        of: find.byType(SignedChoiceBar),
        matching: find.text(text),
      );
      await driver.tap(tag('0'));
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.getCenter(card).dx, isNot(closeTo(middle, 1)));
      await tester.pumpAndSettle();
      expect(tester.getCenter(card).dx, middle);

      await driver.tap(tag('+1'));
      await tester.pump(const Duration(milliseconds: 40));
      expect(card, findsNWidgets(2)); // one on its way out, one coming in
      await tester.pumpAndSettle();
      expect(tester.getCenter(card).dx, middle);

      await driver.tap(tag('\u22121'));
      await tester.pumpAndSettle();
      await driver.tap(tag('0')); // the last card has no next one
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.getCenter(card).dx, middle);
      }
    });

    testWidgets('the second try can be right', (tester) async {
      final (_, driver) = await open(tester, at: 'one.tags');
      Finder tag(String text) => find.descendant(
        of: find.byType(SignedChoiceBar),
        matching: find.text(text),
      );
      await driver.tap(tag('0'));
      expect(find.text('Not quite'), findsOneWidget);
      expect(find.textContaining('Card 1 of 3'), findsOneWidget);
      await driver.tap(tag('+1'));
      expect(find.textContaining('Card 2 of 3'), findsOneWidget);
      expect(find.text('Not quite'), findsNothing);

      await driver.tap(tag('+1'));
      expect(find.textContaining('an ace is a high card'), findsOneWidget);
      await driver.tap(tag('0'));
      expect(find.textContaining('ace of hearts is \u22121'), findsOneWidget);
      expect(driver.primaryLabel, 'Next card');
      await driver.next();
      await driver.tap(tag('0'));
      expect(find.text('All three groups.'), findsOneWidget);
      expect(driver.canGoOn, isTrue);
    });
  });

  group('quiz', () {
    testWidgets('one try, with the explanation at once', (tester) async {
      final (_, driver) = await open(tester, at: quizStepId);
      await driver.tapText('Wrong one');
      expect(find.text('Not quite'), findsWidgets);
      expect(find.textContaining('The answer is: Right one.'), findsOneWidget);
      expect(find.textContaining('Because of reason'), findsOneWidget);
      expect(
        tester.widget<OptionList>(find.byType(OptionList)).onChosen,
        isNull,
      );
      expect(driver.canGoOn, isTrue);
    });

    testWidgets('four of five passes', (tester) async {
      final (services, driver) = await open(tester, at: quizStepId);
      await driver.finish(wrong: {2});
      expect(find.text('Lesson done'), findsOneWidget);
      expect(find.text('4 of 5'), findsOneWidget);
      expect(find.text('Worth another look'), findsOneWidget);
      expect(services.progress.of('one').completed, isTrue);
    });

    testWidgets('three of five does not, and links to the step to review', (
      tester,
    ) async {
      final (services, driver) = await open(tester, at: quizStepId);
      await driver.finish(wrong: {0, 4});
      expect(find.text('3 of 5'), findsOneWidget);
      expect(find.text('You can retake this any time.'), findsOneWidget);
      expect(services.progress.of('one').completed, isFalse);
      expect(services.progress.of('one').quizBest, 3);
      expect(find.text('Review: Three cards'), findsNWidgets(2));

      await driver.tap(find.text('Review: Three cards').first);
      expect(driver.step.id, 'one.tags');
      await driver.tapText('Skip');
      expect(find.text('3 of 5'), findsOneWidget);

      await driver.tapText('Try again');
      expect(find.text('Quiz, 1 of 5'), findsOneWidget);
      await driver.finish();
      expect(find.text('5 of 5'), findsOneWidget);
      expect(services.progress.of('one').completed, isTrue);
      expect(services.progress.of('one').attempts, 2);
    });

    testWidgets('quizUntilRight asks missed questions again', (tester) async {
      final (services, driver) = await open(
        tester,
        lesson: fakeLesson(quizUntilRight: true),
        at: quizStepId,
      );
      for (var i = 0; i < 5; i++) {
        await driver.play(right: i > 1);
      }
      expect(find.text('Quiz, again'), findsOneWidget);
      await driver.play(right: false);
      await driver.play();
      expect(driver.atResults, isFalse);
      await driver.play();
      expect(find.text('Lesson done'), findsOneWidget);
      expect(find.text('3 of 5'), findsOneWidget);
      expect(services.progress.of('one').completed, isTrue);
    });

    testWidgets('taken directly, it keeps the place unless it is passed', (
      tester,
    ) async {
      final (services, driver) = await open(
        tester,
        quizOnly: true,
        at: 'one.count',
      );
      expect(find.text('Quiz, 1 of 5'), findsOneWidget);
      await driver.finish(wrong: {0, 1});
      expect(services.progress.of('one').stepId, 'one.count');
      await driver.tapText('Try again');
      await driver.finish();
      expect(services.progress.of('one').completed, isTrue);
    });

    testWidgets('can be taken from the first step', (tester) async {
      final (_, driver) = await open(tester);
      await driver.tapText('I know this: take the quiz');
      expect(find.text('Quiz, 1 of 5'), findsOneWidget);
    });
  });

  testWidgets('a drill can be opened or skipped', (tester) async {
    final (_, driver) = await open(tester, at: 'one.go');
    expect(driver.primaryLabel, 'Skip for now');
    await driver.tapText('Open drill');
    await tester.pumpAndSettle();
    expect(find.text('route:/drill'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(driver.primaryLabel, 'Take the quiz');
  });

  testWidgets('a lesson says it rounds down when the setting truncates', (
    tester,
  ) async {
    const lesson = Lesson(
      id: 'tc',
      number: 1,
      title: 'True count',
      summary: '',
      minutes: 1,
      outcome: '',
      steps: [TrueCountStep('tc.a', 'Divide', -5, 2)],
      quiz: [],
    );
    final (_, driver) = await open(
      tester,
      lesson: lesson,
      settings: const AppSettings(rounding: TrueCountRounding.truncate),
    );
    expect(find.text('Lessons round down'), findsOneWidget);
    await driver.setRail(-2);
    await driver.next();
    expect(find.textContaining('Close.'), findsOneWidget);
    await driver.setRail(-3);
    await driver.next();
    expect(
      find.textContaining(
        '\u22125 divided by 2 is \u22122.5. Round down to \u22123.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('cancelling needs one low and one high card', (tester) async {
    const lesson = Lesson(
      id: 'c',
      number: 1,
      title: 'Cancel',
      summary: '',
      minutes: 1,
      outcome: '',
      steps: [CancelStep('c.a', 'Clear the pairs', '5c Kh 3d 9s')],
      quiz: [],
    );
    final (_, driver) = await open(tester, lesson: lesson);
    Finder card(int i) => find.byType(PlayingCardView).at(i);
    expect(driver.canGoOn, isFalse);
    await driver.tap(card(3));
    expect(find.textContaining('is worth 0'), findsOneWidget);
    await driver.tap(card(0));
    await driver.tap(card(2));
    expect(find.textContaining('both low'), findsOneWidget);
    await driver.tap(card(1));
    expect(find.textContaining('No more pairs'), findsOneWidget);
    await driver.setRail(1);
    await driver.next();
    expect(find.text('+1 is left.'), findsOneWidget);
  });

  group('leaving the quiz', () {
    testWidgets('part-way asks first', (tester) async {
      final (_, driver) = await open(tester, at: quizStepId);
      await driver.tapText('Right one');
      for (final leave in [
        () => tester.tap(find.byTooltip('Close')),
        tester.binding.handlePopRoute,
      ]) {
        await leave();
        await tester.pumpAndSettle();
        expect(find.text('Leave the quiz?'), findsOneWidget);
        await tester.tap(find.text('Keep going'));
        await tester.pumpAndSettle();
        expect(find.text('Quiz, 1 of 5'), findsOneWidget);
      }
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave quiz'));
      await tester.pumpAndSettle();
      expect(find.byType(LessonPlayer), findsNothing);
    });

    testWidgets('reviewing a missed question goes back to the results', (
      tester,
    ) async {
      final (_, driver) = await open(tester, at: quizStepId);
      await driver.finish(wrong: {0, 4});
      for (final leave in [
        () => tester.tap(find.byTooltip('Close')),
        tester.binding.handlePopRoute,
      ]) {
        await driver.tap(find.text('Review: Three cards').first);
        expect(driver.step.id, 'one.tags');
        await leave();
        await tester.pumpAndSettle();
        expect(find.text('3 of 5'), findsOneWidget);
      }
    });
  });

  testWidgets('a count needs an answer before Check, even the start value', (
    tester,
  ) async {
    final (_, driver) = await open(
      tester,
      lesson: _one(const CountStep('c.a', 'Zero', ['5h Kd'], note: 'Even.')),
    );
    while (find.byType(AnswerRail).evaluate().isEmpty) {
      await driver.next();
    }
    expect(driver.primaryLabel, 'Check');
    expect(driver.canGoOn, isFalse);
    expect(find.text('?'), findsOneWidget);
    // The bead waits in the middle, on 0, which is the answer.
    await tester.pump(settleTime);
    await tester.tap(find.text('?'));
    await tester.pump();
    expect(find.text('?'), findsNothing);
    expect(driver.canGoOn, isTrue);
    await driver.next();
    expect(find.textContaining('Even.'), findsOneWidget);
    expect(find.text('Not quite'), findsNothing);
  });

  testWidgets('a lesson shows its rule before the hand, a quiz after it', (
    tester,
  ) async {
    const step = DecisionStep('d.a', 'Pairs', [
      DecisionCase('8h 8d', '8s'),
    ], rule: 'Always split aces and 8s.');
    final (_, driver) = await open(tester, lesson: _one(step));
    final rule = find.textContaining('Always split aces and 8s.');
    expect(rule, findsOneWidget);
    await driver.tapText('Hit');
    expect(
      find.textContaining('You have a pair of 8s against an 8.'),
      findsOneWidget,
    );
    await driver.tapText('Split');
    expect(rule, findsOneWidget);

    final (_, quiz) = await open(
      tester,
      lesson: Lesson(
        id: 'd',
        number: 1,
        title: 'Pairs',
        summary: '',
        minutes: 1,
        outcome: '',
        steps: const [step],
        quiz: const [QuizItem(step, review: 'd.a')],
      ),
      quizOnly: true,
    );
    expect(rule, findsNothing);
    await quiz.tapText('Hit');
    expect(rule, findsOneWidget);
  });

  group('small screens', () {
    // The main button and the answer control are both on screen, before the
    // first try and again after a wrong one.
    for (final (size, scale) in const [
      (Size(844, 390), 1.0),
      (Size(390, 844), 1.0),
      (Size(320, 568), 1.0),
    ]) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()} keeps the '
          'answer and Check in view', (tester) async {
        final (_, driver) = await open(
          tester,
          size: size,
          textScale: scale,
          lesson: _one(
            const TrueCountStep(
              't.a',
              'Divide by what is left',
              7,
              2,
              totalDecks: 6,
              note: '4 decks are in the tray, so 2 are left.',
            ),
          ),
        );
        Future<void> inView() async {
          await tester.pump(settleTime);
          for (final finder in [driver.primary, find.byType(AnswerRail)]) {
            final box = tester.getRect(finder);
            expect(box.top, greaterThanOrEqualTo(0));
            expect(box.bottom, lessThanOrEqualTo(size.height));
            expect(finder.hitTestable(), findsOneWidget);
          }
        }

        await inView();
        expect(find.text('+7').hitTestable(), findsOneWidget);
        await driver.setRail(1);
        await driver.next();
        expect(find.text('Not quite'), findsOneWidget);
        await inView();
      });
    }
  });

  testWidgets('closing leaves the lesson', (tester) async {
    final services = await AppServices.load(MemoryKeyValueStore());
    await tester.pumpWidget(
      AppScope(
        services: services,
        child: MaterialApp(
          theme: aceTheme(Brightness.light),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => LessonPlayer(lesson: fakeLesson()),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(StepView), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(services.progress.of('one').stepId, 'one.hello');
  });
}
