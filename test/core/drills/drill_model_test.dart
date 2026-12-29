import 'dart:convert';

import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/rules.dart';
import 'package:flutter_test/flutter_test.dart';

DrillResult _play(
  DrillId id,
  int level, {
  required int right,
  int wrong = 0,
  Duration each = const Duration(seconds: 1),
  Duration elapsed = const Duration(seconds: 10),
  bool completed = true,
}) {
  final session = DrillSession(
    id: id,
    level: drillLevels[id]![level - 1],
    variant: 'hiLo',
  );
  for (var i = 0; i < right; i++) {
    session.record(true, each);
  }
  for (var i = 0; i < wrong; i++) {
    session.record(false, each);
  }
  return session.finish(
    at: DateTime(2026, 3, 1),
    elapsed: elapsed,
    completed: completed,
  );
}

void main() {
  test('levels are numbered from 1 and can be passed', () {
    expect(drillLevels.keys, DrillId.values);
    expect(
      {for (final e in drillLevels.entries) e.key: e.value.length},
      {
        DrillId.cardFlash: 4,
        DrillId.runningCount: 5,
        DrillId.deckCountdown: 4,
        DrillId.trueCount: 5,
        DrillId.basicStrategy: 5,
        DrillId.deviations: 5,
      },
    );
    for (final levels in drillLevels.values) {
      for (final (i, level) in levels.indexed) {
        expect(level.number, i + 1);
        expect(level.pass, inInclusiveRange(1, level.items));
        expect(level.cardsPerItem % level.perFlash, 0);
      }
    }
  });

  test('streaks, accuracy and median', () {
    final session = DrillSession(
      id: DrillId.cardFlash,
      level: drillLevels[DrillId.cardFlash]!.first,
      variant: 'hiLo',
    );
    DrillResult finish() => session.finish(
      at: DateTime(2026),
      elapsed: Duration.zero,
      completed: false,
    );
    expect(finish().accuracy, 0);
    expect(finish().median, isNull);
    for (final (ok, ms) in [(true, 900), (true, 100), (false, 500)]) {
      session.record(ok, Duration(milliseconds: ms));
    }
    expect(finish().median, const Duration(milliseconds: 500));
    session.record(true, const Duration(milliseconds: 700));
    expect(session.streak, 1);
    expect(session.bestStreak, 2);
    // Two of the four took this long or less.
    expect(finish().median, const Duration(milliseconds: 500));
    expect(finish().accuracy, 0.75);
  });

  test('a run qualifies on correct answers, median and target', () {
    const flash = DrillId.cardFlash, countdown = DrillId.deckCountdown;
    expect(_play(flash, 1, right: 27, wrong: 3).qualified, isTrue);
    expect(_play(flash, 1, right: 26, wrong: 4).qualified, isFalse);
    expect(_play(flash, 1, right: 30, completed: false).qualified, isFalse);
    const slow = Duration(milliseconds: 1201);
    expect(_play(flash, 2, right: 40).qualified, isTrue);
    expect(_play(flash, 2, right: 40, each: slow).qualified, isFalse);
    const limit = Duration(seconds: 30);
    expect(_play(countdown, 4, right: 1, elapsed: limit).qualified, isTrue);
    expect(
      _play(
        countdown,
        4,
        right: 1,
        elapsed: limit + const Duration(milliseconds: 1),
      ).qualified,
      isFalse,
    );
    expect(_play(countdown, 1, right: 0, wrong: 1).qualified, isFalse);
  });

  test('half of the answers in time is enough, as the goal says', () {
    DrillResult run({required int fast}) {
      final session = DrillSession(
        id: DrillId.cardFlash,
        level: drillLevels[DrillId.cardFlash]![1],
        variant: 'hiLo',
      );
      for (var i = 0; i < 40; i++) {
        session.record(true, Duration(milliseconds: i < fast ? 1200 : 1500));
      }
      return session.finish(
        at: DateTime(2026),
        elapsed: Duration.zero,
        completed: true,
      );
    }

    expect(run(fast: 20).qualified, isTrue);
    expect(formatSeconds(run(fast: 20).median!), '1.2 s');
    expect(run(fast: 19).qualified, isFalse);
    expect(formatSeconds(run(fast: 19).median!), '1.5 s');
  });

  test('a time over its goal never reads as the goal', () {
    String time(int ms, {bool short = false}) =>
        formatSeconds(Duration(milliseconds: ms), short: short);
    expect(time(0), '0.0 s');
    expect(time(1200), '1.2 s');
    expect(time(1201), '1.3 s');
    expect(time(1250), '1.3 s');
    expect(time(30060), '30.1 s');
    expect(time(59960), '60.0 s');
    expect(time(30000, short: true), '30 s');
    expect(time(1500, short: true), '1.5 s');
    // Less than a millisecond is neither kept nor shown, so it fails nobody.
    final result = _play(
      DrillId.deckCountdown,
      4,
      right: 1,
      elapsed: const Duration(seconds: 30, microseconds: 900),
    );
    expect(formatSeconds(result.elapsed), '30.0 s');
    expect(result.qualified, isTrue);
  });

  test('a custom run never qualifies', () {
    final session = DrillSession(
      id: DrillId.cardFlash,
      level: const DrillLevel(0, 'Custom', items: 1, pass: 1),
      variant: 'hiLo',
    )..record(true, Duration.zero);
    expect(
      session
          .finish(at: DateTime(2026), elapsed: Duration.zero, completed: true)
          .qualified,
      isFalse,
    );
  });

  test('results survive JSON; unusable ones are null', () {
    final result = _play(DrillId.trueCount, 1, right: 18, wrong: 2);
    final json =
        jsonDecode(jsonEncode(result.toJson())) as Map<String, Object?>;
    expect(DrillResult.fromJson(json)!.toJson(), result.toJson());
    expect(DrillResult.fromJson({...json, 'medianMs': 'x'})!.median, isNull);
    for (final bad in <Object?>[
      null,
      'x',
      {...json, 'id': 'gone'},
      {...json, 'at': 'yesterday'},
      {...json, 'variant': 1},
      {...json, 'correct': 21},
      {...json, 'attempts': -1},
      {...json, 'elapsedMs': null},
    ]) {
      expect(DrillResult.fromJson(bad), isNull, reason: '$bad');
    }
  });

  test('Fab 4 results are kept under rules with surrender', () {
    String variant(int level, {bool surrender = false}) => drillVariant(
      DrillId.deviations,
      system: CountingSystem.hiLo,
      rules: GameRules(lateSurrender: surrender),
      level: drillLevels[DrillId.deviations]![level - 1],
    );
    expect(variant(2), 'S17-DAS-NS');
    expect(variant(3), 'S17-DAS-LS');
    expect(variant(3, surrender: true), variant(3));
  });

  test('variants separate systems, strategy rules and self-paced runs', () {
    String variant(DrillId id, {bool selfPaced = false}) => drillVariant(
      id,
      system: CountingSystem.ko,
      rules: const GameRules(hitSoft17: true),
      selfPaced: selfPaced,
    );
    expect(variant(DrillId.runningCount), 'ko');
    expect(variant(DrillId.runningCount, selfPaced: true), 'ko-self');
    expect(variant(DrillId.deviations), 'H17-DAS-NS');
    expect(variant(DrillId.trueCount), 'hiLo', reason: 'KO has no true count');
  });
}
