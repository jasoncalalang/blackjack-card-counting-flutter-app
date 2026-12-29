import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/bet_advice.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/next_up.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_lessons.dart';

void main() {
  final course = [
    fakeLesson(),
    fakeLesson(id: 'two', number: 2, title: 'Lesson two', links: const []),
    fakeLesson(id: 'three', number: 3, title: 'Lesson three'),
    fakeLesson(id: 'extra', number: 4, title: 'Extra', optional: true),
  ];
  const settings = AppSettings();
  late AppServices services;

  late DateTime now;

  setUp(() async {
    now = DateTime(2026);
    services = await AppServices.load(MemoryKeyValueStore(), now: () => now);
  });

  NextUp suggest([AppSettings s = settings]) => nextUp(
    lessons: course,
    progress: services.progress,
    stats: services.stats,
    settings: s,
  );
  void pass(String id) =>
      services.progress.recordQuiz(id, correct: 5, passed: true);
  void finishCore() => ['one', 'two', 'three'].forEach(pass);
  void qualify(
    DrillId id,
    int level, {
    AppSettings s = settings,
    bool selfPaced = false,
  }) => services.stats.addDrill(
    DrillResult(
      id: id,
      variant: drillVariant(
        id,
        system: s.system,
        rules: s.rules,
        level: drillLevels[id]![level - 1],
        selfPaced: selfPaced,
      ),
      level: level,
      correct: 1,
      attempts: 1,
      bestStreak: 1,
      elapsed: Duration.zero,
      completed: true,
      qualified: true,
      at: DateTime(2026),
    ),
  );
  Matcher lesson(String id) =>
      isA<NextLesson>().having((n) => n.lesson.id, 'lesson', id);
  Matcher drill(DrillId id, int? level) => isA<NextDrill>()
      .having((n) => n.args.id, 'drill', id)
      .having((n) => n.args.level, 'level', level);

  test('starts with the first lesson', () {
    expect(suggest(), lesson('one'));
  });

  test('a started lesson comes before everything else', () {
    services.progress.setStep('three', 'one.tags');
    expect(suggest(), lesson('three'));
  });

  test('of two started lessons, the one used last comes first', () {
    void move(String id, String step) {
      now = now.add(const Duration(minutes: 1));
      services.progress.setStep(id, step);
    }

    move('one', 'one.tags');
    move('three', 'one.tags');
    expect(suggest(), lesson('three'));
    move('one', 'one.count');
    expect(suggest(), lesson('one'));
  });

  test('a lesson that was only opened is not under way', () {
    void look(String id) =>
        services.progress.setStep(id, 'one.hello', opening: true);
    look('one');
    services.progress.setStep('three', 'one.tags');
    expect(suggest(), lesson('three'));
    ['one', 'three'].forEach(pass);
    qualify(DrillId.cardFlash, 1);
    look('extra');
    expect(suggest(), lesson('two'));
    expect(startedLesson(course, services.progress), isNull);
    // One step on, it is.
    services.progress.setStep('extra', 'one.tags');
    expect(suggest(), lesson('extra'));
  });

  test('without times, as saved by 1.0.0, the course order decides', () async {
    services = await AppServices.load(
      MemoryKeyValueStore({
        'ace_count.progress':
            '{"v":1,"data":{"two":{"step":"one.tags"},'
            '"three":{"step":"one.tags"}}}',
      }),
      now: () => now,
    );
    expect(suggest(), lesson('two'));
    services.progress.setStep('three', 'one.count');
    expect(suggest(), lesson('three'));
  });

  test('the drill linked from a finished lesson comes first', () {
    pass('one');
    expect(
      suggest(),
      isA<NextDrill>()
          .having((n) => n.args.id, 'drill', DrillId.cardFlash)
          .having((n) => n.after?.id, 'after', 'one'),
    );
    qualify(DrillId.cardFlash, 1);
    expect(suggest(), lesson('two'));
  });

  test('lessons after the furthest finished one come before skipped ones', () {
    pass('two');
    expect(suggest(), lesson('three'));
    pass('three');
    expect(suggest(), lesson('one'));
  });

  test('then the lowest drill level, in teaching order', () {
    finishCore();
    expect(suggest(), drill(DrillId.cardFlash, 1));
    qualify(DrillId.cardFlash, 1);
    expect(suggest(), drill(DrillId.runningCount, 1));
    for (final id in [
      DrillId.runningCount,
      DrillId.trueCount,
      DrillId.basicStrategy,
      DrillId.deviations,
    ]) {
      qualify(id, 1);
    }
    expect(suggest(), drill(DrillId.cardFlash, 2));
  });

  test('self-paced runs count as practice', () {
    pass('one');
    qualify(DrillId.cardFlash, 1, selfPaced: true);
    expect(suggest(), lesson('two'));
    finishCore();
    expect(suggest(), drill(DrillId.runningCount, 1));
  });

  test('KO is never sent to true count or deviation drills', () {
    finishCore();
    const ko = AppSettings(system: CountingSystem.ko);
    for (final id in [
      DrillId.cardFlash,
      DrillId.runningCount,
      DrillId.basicStrategy,
    ]) {
      qualify(id, 1, s: ko);
    }
    expect(suggest(ko), drill(DrillId.cardFlash, 2));
  });

  test('a drill that brings its own system is offered whatever is set', () {
    const link = DrillArgs(
      DrillId.trueCount,
      level: 1,
      system: CountingSystem.hiLo,
    );
    services.progress.recordQuiz('one', correct: 5, passed: true);
    final next = nextUp(
      lessons: [
        fakeLesson(links: const [LaunchTarget.drill('Practise it', link)]),
        fakeLesson(id: 'two', number: 2),
      ],
      progress: services.progress,
      stats: services.stats,
      settings: const AppSettings(system: CountingSystem.ko),
    );
    expect(next, isA<NextDrill>().having((n) => n.args, 'args', link));
  });

  test('last comes the table, stage by stage', () {
    finishCore();
    for (final id in DrillId.values) {
      for (final level in drillLevels[id]!) {
        qualify(id, level.number);
      }
    }
    Matcher stage(TablePreset p) =>
        isA<NextTable>().having((n) => n.preset, 'preset', p);
    void rounds(int n, {BetGrade? bet}) {
      for (var i = 0; i < n; i++) {
        services.stats.addRound(
          hands: 1,
          decisions: 1,
          correct: 1,
          net: 0,
          bet: bet,
        );
      }
    }

    expect(suggest(), stage(TablePreset.followAlong));
    rounds(10);
    expect(suggest(), stage(TablePreset.count));
    for (var i = 0; i < 10; i++) {
      services.stats.addCountCheck(exact: true, close: false);
    }
    expect(suggest(), stage(TablePreset.bet));
    rounds(30, bet: BetGrade.right);
    expect(suggest(), stage(TablePreset.full));
  });

  test('no core lesson is left once all are done', () {
    finishCore();
    expect(nextCoreLesson(course, services.progress), isNull);
    expect(startedLesson(course, services.progress), isNull);
  });
}
