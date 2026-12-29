import 'dart:convert';

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const changed = AppSettings(
    rules: GameRules(
      decks: 2,
      hitSoft17: true,
      payout: BlackjackPayout.sixToFive,
      doubleAfterSplit: false,
      lateSurrender: true,
      penetration: 0.6,
    ),
    system: CountingSystem.ko,
    rounding: TrueCountRounding.truncate,
    estimate: DeckEstimate.exact,
    table: TableOptions(
      countDisplay: CountDisplay.peek,
      showTrueCount: false,
      coach: CoachMode.afterHand,
      coachDeviations: true,
      betAdvice: BetAdviceMode.after,
      checkEvery: 5,
      trayInsteadOfNumber: true,
      dealSpeed: 1.5,
    ),
    theme: AppThemeMode.dark,
    start: StartPoint.counter,
    onboarded: true,
    fourColourSuits: true,
    reduceMotion: true,
    haptics: false,
  );

  test('every setting survives JSON', () {
    final defaults = const AppSettings().toJson();
    for (final MapEntry(:key, :value) in changed.toJson().entries) {
      expect(value, isNot(equals(defaults[key])), reason: '$key is changed');
    }
    final copy = AppSettings.fromJson(jsonDecode(jsonEncode(changed.toJson())));
    expect(copy.toJson(), changed.toJson());
    expect(changed.copyWith().toJson(), changed.toJson());
  });

  test('anything unusable becomes that default', () {
    final defaults = const AppSettings().toJson();
    for (final json in [null, 3, 'x', <Object?>[], <String, Object?>{}]) {
      expect(AppSettings.fromJson(json).toJson(), defaults);
    }
    for (final bad in ['nope', 99, -1, null, <Object?>[]]) {
      final json = {
        for (final key in defaults.keys) key: bad,
        'table': {
          for (final key in const TableOptions().toJson().keys) key: bad,
        },
      };
      expect(AppSettings.fromJson(json).toJson(), defaults, reason: '$bad');
    }
  });

  test('one bad field leaves the others alone', () {
    final json = changed.toJson()..['system'] = 'martingale';
    final s = AppSettings.fromJson(json);
    expect(s.system, CountingSystem.hiLo);
    expect(s.theme, AppThemeMode.dark);
    expect(s.rules, changed.rules);
  });

  test('presets keep personal table choices', () {
    final saved = changed.table;
    for (final preset in TablePreset.values) {
      final options = TableOptions.forPreset(preset, saved);
      expect(options.dealSpeed, 1.5);
      expect(options.trayInsteadOfNumber, isTrue);
    }
    expect(TableOptions.forPreset(TablePreset.custom, saved), same(saved));
    final full = TableOptions.forPreset(TablePreset.full, saved);
    expect(full.countDisplay, CountDisplay.hidden);
    expect(full.coach, CoachMode.off);
    expect(full.checkEvery, 6);
  });

  test('each stage switches on what it is for', () {
    Map<String, Object?> stage(
      String count, {
      required bool trueCount,
      required String coach,
      required bool deviations,
      required String bets,
      required int check,
    }) => {
      'countDisplay': count,
      'showTrueCount': trueCount,
      'coach': coach,
      'coachDeviations': deviations,
      'betAdvice': bets,
      'checkEvery': check,
      'trayInsteadOfNumber': true,
      'dealSpeed': 1.5,
    };
    final expected = {
      TablePreset.playOnly: stage(
        'hidden',
        trueCount: false,
        coach: 'rightAway',
        deviations: false,
        bets: 'off',
        check: 0,
      ),
      TablePreset.followAlong: stage(
        'always',
        trueCount: true,
        coach: 'rightAway',
        deviations: false,
        bets: 'before',
        check: 0,
      ),
      TablePreset.count: stage(
        'peek',
        trueCount: false,
        coach: 'rightAway',
        deviations: false,
        bets: 'before',
        check: 3,
      ),
      TablePreset.bet: stage(
        'hidden',
        trueCount: false,
        coach: 'rightAway',
        deviations: false,
        bets: 'after',
        check: 4,
      ),
      TablePreset.full: stage(
        'hidden',
        trueCount: false,
        coach: 'off',
        deviations: true,
        bets: 'off',
        check: 6,
      ),
    };
    for (final preset in TablePreset.values) {
      if (preset == TablePreset.custom) continue;
      expect(
        TableOptions.forPreset(preset, changed.table).toJson(),
        expected[preset],
        reason: preset.name,
      );
    }
  });
}
