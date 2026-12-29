import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/learn/content/lessons.dart';
import 'package:ace_count/features/learn/lesson_screen.dart';
import 'package:ace_count/features/learn/player/lesson_player.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';
import 'lesson_driver.dart';

void main() {
  for (final lesson in lessons) {
    testWidgets('${lesson.id} can be finished', (tester) async {
      final services = await pumpScreen(
        tester,
        LessonScreen(args: LessonArgs(lesson.id)),
      );
      await LessonDriver(tester).finish(steps: lesson.steps.length);
      expect(find.text('5 of 5'), findsOneWidget);
      expect(services.progress.of(lesson.id).completed, isTrue);
      expect(tester.takeException(), isNull);
    });

    // The hardest shapes: small and large text, short and wide.
    for (final (size, scale) in const [
      (Size(320, 568), 2.0),
      (Size(568, 320), 2.0),
      (Size(844, 390), 1.0),
      (Size(1180, 820), 1.0),
    ]) {
      testWidgets(
        '${lesson.id} fits ${size.width.toInt()}x${size.height.toInt()} at $scale',
        (tester) async {
          await pumpScreen(
            tester,
            LessonScreen(args: LessonArgs(lesson.id)),
            size: size,
            textScale: scale,
            brightness: scale == 1 ? Brightness.light : Brightness.dark,
          );
          await LessonDriver(tester)
              .finish(steps: lesson.steps.length, wrong: {0, 1, 2, 3, 4});
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('works with animations on', (tester) async {
    await pumpScreen(
      tester,
      const LessonScreen(args: LessonArgs('why_it_works')),
      reduceMotion: false,
    );
    final driver = LessonDriver(tester);
    for (var i = 0; i < 3; i++) {
      await driver.play();
      await tester.pumpAndSettle();
    }
    expect(find.text('4 of 8'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every step has labelled, large enough controls', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final id in ['card_values', 'cancelling', 'true_count']) {
      await pumpScreen(tester, LessonScreen(args: LessonArgs(id)));
      final driver = LessonDriver(tester);
      final count = lessonById(id)!.steps.length;
      for (var i = 0; i < count; i++) {
        final step = driver.step.id;
        await expectLater(
          tester,
          meetsGuideline(labeledTapTargetGuideline),
          reason: step,
        );
        await expectLater(
          tester,
          meetsGuideline(androidTapTargetGuideline),
          reason: step,
        );
        await driver.play();
      }
      await tester.pumpWidget(const SizedBox());
    }
    semantics.dispose();
  });

  testWidgets('the step title is a header', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(
      tester,
      const LessonScreen(args: LessonArgs('why_it_works')),
    );
    final node = tester.getSemantics(find.text('Cards have a memory'));
    expect(node.flagsCollection.isHeader, isTrue);
    semantics.dispose();
  });

  testWidgets('an unknown lesson offers the way back', (tester) async {
    await pumpScreen(tester, const LessonScreen(args: LessonArgs('nope')));
    expect(find.text('This lesson is not available.'), findsOneWidget);
    expect(find.text('Back to lessons'), findsOneWidget);
  });

  testWidgets('resumes a real lesson, and quizOnly goes to the quiz', (
    tester,
  ) async {
    final store = MemoryKeyValueStore();
    final before = await AppServices.load(store);
    before.progress.setStep('running_count', 'running_count.carry');
    await tester.pump();
    await pumpScreen(
      tester,
      const LessonScreen(args: LessonArgs('running_count')),
      store: store,
    );
    expect(find.text('7 of 11'), findsOneWidget);
    expect(find.text('New hand, same count'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await pumpScreen(
      tester,
      const LessonScreen(args: LessonArgs('running_count', quizOnly: true)),
      store: store,
    );
    expect(find.text('Quiz, 1 of 5'), findsOneWidget);
    expect(find.byType(LessonPlayer), findsOneWidget);
  });
}
