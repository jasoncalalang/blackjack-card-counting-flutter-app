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
}
