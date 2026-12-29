import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/learn/content/lessons.dart';
import 'package:ace_count/features/learn/learn_screen.dart';
import 'package:ace_count/features/learn/lesson_screen.dart';
import 'package:ace_count/features/learn/player/lesson_player.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/stores.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';
import 'fake_lessons.dart';

void main() {
  final course = [
    fakeLesson(),
    fakeLesson(
      id: 'two',
      number: 2,
      title: 'Lesson two',
      bestAfter: const ['one'],
    ),
  ];

  Future<AppServices> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) => pumpScreen(tester, LearnScreen(course: course), size: size);

  void pass(AppServices services, String id) =>
      services.progress.recordQuiz(id, correct: 5, passed: true);

  testWidgets('a new learner starts here', (tester) async {
    await open(tester);
    expect(find.text('Start here'), findsOneWidget);
    expect(find.text('Builds on lesson 1'), findsOneWidget);
    expect(find.text('Next up'), findsNothing);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('route:/lesson'), findsOneWidget);
  });

  testWidgets('shows the place in a started lesson, as it changes', (
    tester,
  ) async {
    final services = await open(tester);
    services.progress.setStep('one', 'one.count');
    await tester.pump();
    expect(find.text('Step 3 of 4'), findsWidgets);
    expect(find.widgetWithText(FilledButton, 'Continue'), findsOneWidget);

    services.progress.setStep('one', quizStepId);
    await tester.pump();
    expect(find.text('Quiz to do'), findsWidgets);
  });

  testWidgets('suggests the drill for the lesson just finished', (
    tester,
  ) async {
    final services = await open(tester);
    pass(services, 'one');
    await tester.pump();
    expect(find.textContaining('Done', findRichText: true), findsOneWidget);
    expect(find.text('Builds on lesson 1'), findsNothing);
    expect(find.text('Next up'), findsOneWidget);
    await tester.tap(find.text('Card flash, level 1'));
    await tester.pumpAndSettle();
    expect(find.text('route:/drill'), findsOneWidget);
  });

  testWidgets('a finished course points to the table', (tester) async {
    final services = await open(tester);
    pass(services, 'one');
    pass(services, 'two');
    await tester.pump();
    expect(find.text('You have finished the course'), findsOneWidget);
    await tester.tap(find.text('Go to the table'));
    await tester.pumpAndSettle();
    // The table lesson 11 describes and opens.
    final args = routeArguments(tester, '/table')! as TableArgs;
    final taught = lessons
        .firstWhere((l) => l.id == 'at_the_table')
        .links
        .map((link) => link.table)
        .nonNulls
        .first;
    for (final table in [args, taught]) {
      expect(
        (table.preset, table.system, table.deviations),
        (TablePreset.followAlong, CountingSystem.hiLo, true),
      );
    }
  });

  testWidgets('a lesson row opens it, and its quiz can be taken directly', (
    tester,
  ) async {
    LessonArgs? opened;
    final services = await open(tester);
    await tester.pumpWidget(
      AppScope(
        services: services,
        child: MaterialApp(
          theme: aceTheme(Brightness.light),
          home: LearnScreen(course: course),
          onGenerateRoute: (s) {
            opened = s.arguments as LessonArgs?;
            return MaterialPageRoute<void>(builder: (_) => const SizedBox());
          },
        ),
      ),
    );
    await tester.tap(find.byTooltip('I know Lesson two: take the quiz'));
    await tester.pumpAndSettle();
    expect((opened!.lessonId, opened!.quizOnly), ('two', true));
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lesson two'));
    await tester.pumpAndSettle();
    expect((opened!.lessonId, opened!.quizOnly), ('two', false));
  });

  testWidgets('wide screens show the chosen lesson beside the list', (
    tester,
  ) async {
    await open(tester, size: const Size(1180, 820));
    expect(find.text('Lesson 1: Lesson one'), findsOneWidget);
    await tester.tap(find.text('Lesson two'));
    await tester.pump();
    expect(find.text('Lesson 2: Lesson two'), findsOneWidget);
    expect(find.text('You can do Lesson two.'), findsOneWidget);
    await tester.tap(find.text('Start lesson'));
    await tester.pumpAndSettle();
    expect(find.text('route:/lesson'), findsOneWidget);
  });

  testWidgets('the wide pane opens the quiz or the steps as it says', (
    tester,
  ) async {
    Future<LessonArgs> press(String label, {String? at}) async {
      final services = await open(tester, size: const Size(1180, 820));
      if (at != null) services.progress.setStep('one', at);
      await tester.pump();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      return routeArguments(tester, '/lesson')! as LessonArgs;
    }

    for (final (label, at, quizOnly, steps) in [
      ('Start lesson', null, false, false),
      ('I know this: take the quiz', null, true, false),
      ('Carry on', 'one.tags', false, false),
      ('Take the quiz', quizStepId, false, false),
      ('Go through the lesson', quizStepId, false, true),
    ]) {
      final args = await press(label, at: at);
      expect(
        (args.lessonId, args.quizOnly, args.steps),
        ('one', quizOnly, steps),
        reason: label,
      );
    }
  });

  test('lessonState covers every case', () {
    String? state(LessonProgress p) => lessonState(course.first, p);
    expect(state(const LessonProgress()), isNull);
    expect(state(const LessonProgress(stepId: 'one.tags')), 'Step 2 of 4');
    expect(state(const LessonProgress(stepId: 'gone')), 'Step 1 of 4');
    expect(state(LessonProgress(completedAt: DateTime(2026))), 'Done');
  });

  testWidgets('controls are labelled and large enough', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester, const LearnScreen());
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    semantics.dispose();
  });

  testLayouts(
    'learn',
    () => const LearnScreen(),
    after: (tester) async {
      await tester.scrollUntilVisible(
        find.text(lessons.last.title),
        300,
        scrollable: find.byType(Scrollable).first,
      );
    },
  );
  testLayouts(
    'lesson',
    () => const LessonScreen(args: LessonArgs('running_count')),
  );
}
