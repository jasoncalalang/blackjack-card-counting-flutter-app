import 'package:ace_count/core/bet_advice.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/rules.dart';
import 'package:flutter_test/flutter_test.dart';

BetAdvice _hiLo(int? tc, {GameRules rules = const GameRules(), int max = 8}) =>
    adviseBet(
      system: CountingSystem.hiLo,
      rules: rules,
      trueCount: tc,
      maxUnits: max,
    );

BetAdvice _ko(int? running, int decks) => adviseBet(
  system: CountingSystem.ko,
  rules: GameRules(decks: decks),
  running: running,
);

void main() {
  test('Hi-Lo ramp from lesson 8', () {
    for (final (tc, units) in [
      (-2, 1), (-1, 1), (0, 1), (1, 1), (2, 2), //
      (3, 4), (4, 6), (5, 8), (6, 8), (7, 8),
    ]) {
      final advice = _hiLo(tc);
      expect(advice.units, units, reason: 'true $tc');
      expect(advice.approximate, isFalse);
      expect(advice.reason, contains(signed(tc)));
    }
    expect(_hiLo(3).reason, endsWith('bet 4 units.'));
    expect(_hiLo(5, max: 6).units, 6);
    expect(_hiLo(5, max: 1).reason, endsWith('bet 1 unit.'));
  });

  test('edge estimate', () {
    expect(_hiLo(0).approxEdge, closeTo(-0.005, 1e-9));
    expect(_hiLo(1).approxEdge, closeTo(0, 1e-9));
    expect(_hiLo(4).approxEdge, closeTo(0.015, 1e-9));
    const sixToFive = GameRules(payout: BlackjackPayout.sixToFive);
    expect(_hiLo(0, rules: sixToFive).approxEdge, closeTo(-0.019, 1e-9));
    expect(_hiLo(2, rules: sixToFive).approxEdge, closeTo(-0.009, 1e-9));
  });

  test('6:5 needs three more true counts before a raise', () {
    const sixToFive = GameRules(payout: BlackjackPayout.sixToFive);
    for (final (tc, units) in [
      (2, 1), (3, 1), (4, 1), (5, 2), (6, 4), (7, 6), (8, 8), //
    ]) {
      final advice = _hiLo(tc, rules: sixToFive);
      expect(advice.units, units, reason: 'true $tc');
      if (units > 1) expect(advice.approxEdge, greaterThan(0));
      expect(advice.caution, contains('6:5'));
      expect(advice.caution, contains('+5'));
    }
    expect(_hiLo(5).caution, isNull);

    BetAdvice ko(int running) => adviseBet(
      system: CountingSystem.ko,
      rules: sixToFive,
      running: running,
    );
    expect(ko(3).units, 1);
    expect(ko(4).units, 2);
    expect(ko(4 + 2 * 6).units, 8);
    expect(ko(4).caution, contains('6:5'));
  });

  test('other balanced systems are scaled to Hi-Lo', () {
    BetAdvice at(CountingSystem system, int tc) =>
        adviseBet(system: system, rules: const GameRules(), trueCount: tc);
    expect(at(CountingSystem.omegaII, 3).units, 1); // 1.67
    expect(at(CountingSystem.omegaII, 4).units, 2); // 2.2
    expect(at(CountingSystem.zen, 9).units, 8); // exactly 5
    expect(at(CountingSystem.zen, -1).approxEdge, closeTo(-0.01, 1e-9));
    expect(at(CountingSystem.hiOptI, 2).units, 2);
    expect(at(CountingSystem.omegaII, 4).approximate, isTrue);
  });

  test('KO key counts and ramp', () {
    const keys = {1: 2, 2: 1, 4: -1, 6: -4, 8: -6};
    expect(keys.keys, GameRules.allowedDecks);
    keys.forEach((decks, key) {
      expect(_ko(key - 1, decks).units, 1);
      expect(_ko(key, decks).units, 2);
      expect(_ko(4, decks).units, 8);
      expect(_ko(20, decks).units, 8);
      var last = 1;
      for (var running = -30; running <= 20; running++) {
        final advice = _ko(running, decks);
        expect(betRamp, contains(advice.units));
        expect(advice.units, greaterThanOrEqualTo(last));
        expect(advice.approximate, isTrue);
        expect(advice.approxEdge, isNull);
        last = advice.units;
      }
    });
    expect(
      [for (var r = -4; r <= 4; r++) _ko(r, 6).units],
      [
        2, 2, 2, 4, 4, 4, 6, 6, 8, //
      ],
    );
  });

  test('no count means the smallest bet', () {
    expect(_hiLo(null).units, 1);
    expect(_hiLo(null).approxEdge, isNull);
    expect(_ko(null, 6).units, 1);
  });

  test('grading allows one ramp step either side', () {
    BetGrade grade(int units, int best) => gradeBet(
      units: units,
      advice: BetAdvice(units: best, reason: ''),
    );
    expect(
      [for (var u = 1; u <= 10; u++) grade(u, 4)],
      [
        BetGrade.off, BetGrade.fine, BetGrade.fine, BetGrade.right, //
        BetGrade.fine, BetGrade.fine, BetGrade.off, BetGrade.off,
        BetGrade.off, BetGrade.off,
      ],
    );
    expect(grade(1, 1), BetGrade.right);
    expect(grade(2, 1), BetGrade.fine);
    expect(grade(3, 1), BetGrade.off);
    expect(grade(6, 8), BetGrade.fine);
    expect(grade(10, 8), BetGrade.off);
  });
}
