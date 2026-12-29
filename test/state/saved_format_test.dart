import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';

// What version 1.0.0 leaves on a phone, with no value at its default. These
// texts are written out on purpose. When this test fails, people who update
// lose something: read the old form as well, and do not edit the text.

const _settings = '''
{"v":1,"data":{
  "rules":{"decks":2,"hitSoft17":true,"payout":"sixToFive",
    "doubleAfterSplit":false,"lateSurrender":true,"penetration":0.6},
  "system":"zen","rounding":"truncate","estimate":"exact",
  "table":{"countDisplay":"peek","showTrueCount":false,"coach":"afterHand",
    "coachDeviations":true,"betAdvice":"after","checkEvery":5,
    "trayInsteadOfNumber":true,"dealSpeed":1.5},
  "theme":"dark","start":"counter","onboarded":true,"fourColourSuits":true,
  "reduceMotion":true,"haptics":false}}''';

const _progress = '''
{"v":1,"data":{
  "card_values":{"step":"card_values.low","furthest":"quiz","quizBest":4,
    "attempts":3,"completedAt":"2026-05-04T10:30:00.000"},
  "running_count":{"step":"running_count.carry",
    "furthest":"running_count.longer","quizBest":0,"attempts":0,
    "completedAt":null}}}''';

const _stats = '''
{"v":1,"data":{
  "drills":[
    {"id":"cardFlash","variant":"hiLo","level":2,"correct":39,"attempts":40,
      "bestStreak":21,"elapsedMs":61000,"medianMs":1100,"completed":true,
      "qualified":true,"at":"2026-05-05T09:00:00.000"},
    {"id":"cardFlash","variant":"hiLo","level":2,"correct":5,"attempts":9,
      "bestStreak":3,"elapsedMs":12000,"medianMs":1300,"completed":false,
      "qualified":false,"at":"2026-05-04T09:00:00.000"}],
  "skills":{
    "cardFlash/hiLo/2":{
      "best":{"id":"cardFlash","variant":"hiLo","level":2,"correct":40,
        "attempts":40,"bestStreak":40,"elapsedMs":50000,"medianMs":900,
        "completed":true,"qualified":true,"at":"2026-05-03T09:00:00.000"},
      "days":["2026-5-3","2026-5-5"]},
    "runningCount/hiLo/1":{"best":null,"days":[]}},
  "cells":{"S17-DAS-NS":{"h16v10":{"right":3,"wrong":2,"recent":"10110"}}},
  "table":{"rounds":11,"hands":12,"decisions":30,"correct":27,"checks":9,
    "checksExact":6,"checksClose":2,"bets":8,"betsGood":7,
    "bankroll":98500}}}''';

void main() {
  late AppServices services;

  setUp(() async {
    services = await AppServices.load(
      MemoryKeyValueStore({
        'ace_count.settings': _settings,
        'ace_count.progress': _progress,
        'ace_count.stats': _stats,
      }),
    );
  });

  test('settings', () {
    expect(services.settings.recovered, isFalse);
    final s = services.settings.value;
    expect(
      s.rules,
      const GameRules(
        decks: 2,
        hitSoft17: true,
        payout: BlackjackPayout.sixToFive,
        doubleAfterSplit: false,
        lateSurrender: true,
        penetration: 0.6,
      ),
    );
    expect(s.system, CountingSystem.zen);
    expect(s.rounding, TrueCountRounding.truncate);
    expect(s.estimate, DeckEstimate.exact);
    expect(s.table.countDisplay, CountDisplay.peek);
    expect(s.table.showTrueCount, isFalse);
    expect(s.table.coach, CoachMode.afterHand);
    expect(s.table.coachDeviations, isTrue);
    expect(s.table.betAdvice, BetAdviceMode.after);
    expect(s.table.checkEvery, 5);
    expect(s.table.trayInsteadOfNumber, isTrue);
    expect(s.table.dealSpeed, 1.5);
    expect(s.theme, AppThemeMode.dark);
    expect(s.start, StartPoint.counter);
    expect(s.onboarded, isTrue);
    expect(s.fourColourSuits, isTrue);
    expect(s.reduceMotion, isTrue);
    expect(s.haptics, isFalse);
  });

  test('progress', () {
    expect(services.progress.recovered, isFalse);
    final done = services.progress.of('card_values');
    expect((done.stepId, done.furthest), ('card_values.low', 'quiz'));
    expect((done.quizBest, done.attempts), (4, 3));
    expect(done.completedAt, DateTime(2026, 5, 4, 10, 30));
    final open = services.progress.of('running_count');
    expect(open.stepId, 'running_count.carry');
    expect(open.furthest, 'running_count.longer');
    expect(open.completed, isFalse);
  });

  test('statistics', () {
    final stats = services.stats;
    expect(stats.recovered, isFalse);
    final [last, early] = stats.history();
    expect((last.id, last.variant), (DrillId.cardFlash, 'hiLo'));
    expect((last.level, last.correct, last.attempts), (2, 39, 40));
    expect(last.bestStreak, 21);
    expect(last.elapsed, const Duration(seconds: 61));
    expect(last.median, const Duration(milliseconds: 1100));
    expect((last.completed, last.qualified), (true, true));
    expect(last.at, DateTime(2026, 5, 5, 9));
    expect((early.completed, early.qualified), (false, false));

    final best = stats.best(DrillId.cardFlash, 'hiLo', 2)!;
    expect((best.correct, best.at), (40, DateTime(2026, 5, 3, 9)));
    expect(stats.status(DrillId.cardFlash, 'hiLo', 2), SkillStatus.mastered);
    // 1.0.0 did not count runs, so the count starts from the history.
    expect(stats.runs(DrillId.cardFlash, 'hiLo', 2), 2);
    // Its runs have left the history, but there was one.
    expect(stats.runs(DrillId.runningCount, 'hiLo', 1), 1);
    expect(stats.runs(DrillId.trueCount, 'hiLo', 1), 0);

    final cell = stats.mostMissed('S17-DAS-NS').single;
    expect((cell.cell, cell.right, cell.wrong), ('h16v10', 3, 2));
    expect(cell.recent, '10110');

    final t = stats.table;
    expect((t.rounds, t.hands, t.decisions, t.correct), (11, 12, 30, 27));
    expect((t.checks, t.checksExact, t.checksClose), (9, 6, 2));
    expect((t.bets, t.betsGood, t.bankroll), (8, 7, 98500));
  });
}
