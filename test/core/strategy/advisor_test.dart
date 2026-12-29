import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/advisor.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/strategy/deviations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'computed_strategy.dart';

const _h = PlayerAction.hit;
const _s = PlayerAction.stand;
const _d = PlayerAction.doubleDown;
const _p = PlayerAction.split;
const _r = PlayerAction.surrender;

const _all = {_h, _s, _d, _p, _r};
const _noSurrender = {_h, _s, _d, _p};
const _late = {_h, _s};

Rank _rank(int value) => Rank.values.firstWhere((r) => r.value == value);

BlackjackHand _hand(String cards) => BlackjackHand(PlayingCard.parseAll(cards));

PlayAdvice _advise(
  String cards,
  int up,
  Set<PlayerAction> legal, {
  int? tc,
  bool h17 = false,
  bool das = true,
}) => StrategyAdvisor(
  GameRules(
    hitSoft17: h17,
    doubleAfterSplit: das,
    lateSurrender: legal.contains(_r),
  ),
).advise(hand: _hand(cards), dealerUp: _rank(up), legal: legal, trueCount: tc);

/// Two cards that make the deviation's hand without being a pair, unless the
/// deviation is about a pair.
String _cardsFor(Deviation d) => switch (d.total) {
  _ when d.pair != null => 'Ts Kh',
  >= 12 => 'Ts ${d.total - 10}h',
  11 => '6s 5h',
  _ => '${d.total - 4}s 4h',
};

void main() {
  group('spot checks, basic strategy', () {
    // cards, dealer, legal, H17, DAS, answer
    for (final (cards, up, legal, h17, das, want) in [
      ('6s 5h', 11, _all, false, true, _h),
      ('6s 5h', 11, _all, true, true, _d),
      ('Ts 5h', 11, _all, false, true, _h),
      ('Ts 5h', 11, _all, true, true, _r),
      ('Ts 7h', 11, _all, true, true, _r),
      ('Ts 7h', 11, _noSurrender, true, true, _s),
      ('8s 8h', 11, _all, true, true, _r),
      ('8s 8h', 11, _noSurrender, true, true, _p),
      ('8s 8h', 11, _all, false, true, _p),
      ('8s 8h', 10, _all, true, true, _p),
      ('As 7h', 2, _all, false, true, _s),
      ('As 7h', 2, _all, true, true, _d),
      ('As 7h', 2, _late, true, true, _s),
      ('As 8h', 6, _all, true, true, _d),
      ('As 8h', 6, _all, false, true, _s),
      ('2s 2h', 2, _all, false, true, _p),
      ('2s 2h', 2, _all, false, false, _h),
      ('6s 6h', 2, _all, false, false, _h),
      ('4s 4h', 5, _all, false, true, _p),
      ('4s 4h', 5, _all, false, false, _h),
      ('9s 9h', 7, _all, false, true, _s),
      ('5s 5h', 6, _all, false, true, _d),
      ('Ts Kh', 6, _all, false, true, _s),
      ('As Ah', 6, _late, false, true, _h),
      ('Ts 6h', 10, _late, false, true, _h),
    ]) {
      test('$cards v $up h17=$h17 das=$das ${legal.length} plays', () {
        final advice = _advise(cards, up, legal, h17: h17, das: das);
        expect(advice.action, want);
        expect(advice.basic, want);
        expect(advice.deviation, isNull);
        expect(advice.alsoFine, isEmpty);
      });
    }
  });

  group('spot checks, with the count', () {
    for (final (cards, up, legal, tc, h17, want) in [
      ('Ts 6h', 10, _noSurrender, 0, false, _s),
      ('Ts 6h', 10, _noSurrender, -1, false, _h),
      ('Ts 6h', 10, _all, 5, false, _r),
      ('Ts 5h', 10, _all, -1, false, _h),
      ('Ts 5h', 10, _all, 4, false, _r),
      ('Ts 5h', 10, _noSurrender, 4, false, _s),
      ('Ts 5h', 10, _noSurrender, 3, false, _h),
      ('Ts Kh', 6, _all, 4, false, _p),
      ('7s 6h 7d', 6, _late, 4, false, _s),
      ('6s 5h', 11, _all, 0, false, _h),
      ('6s 5h', 11, _all, 1, false, _d),
      ('6s 5h', 11, _all, -1, true, _d),
      ('6s 5h', 11, _all, -2, true, _h),
      ('6s 5h', 11, _all, -4, true, _h),
      ('5s 3h 3d', 11, _late, 1, false, _h),
      ('Ts 2h', 6, _all, -2, false, _h),
      ('Ts 2h', 6, _all, -2, true, _s),
      ('6s 4h', 11, _all, 3, true, _d),
      ('6s 4h', 11, _all, 3, false, _h),
      ('7s 7h', 10, _all, 3, false, _r),
      ('Ts 5h', 11, _all, 0, false, _h),
      ('Ts 5h', 11, _all, -1, true, _r),
      ('Ts 5h', 11, _all, -2, true, _h),
      ('8s 8h', 9, _all, 9, false, _p),
    ]) {
      test('$cards v $up at $tc h17=$h17 ${legal.length} plays', () {
        final advice = _advise(cards, up, legal, tc: tc, h17: h17);
        expect(advice.action, want);
        expect(advice.deviation != null, advice.action != advice.basic);
      });
    }
  });

  test('the deviation sets are complete', () {
    expect(illustrious18Plays, hasLength(17));
    expect(fab4, hasLength(4));
    expect({
      for (final d in [...illustrious18Plays, ...fab4]) d.id,
    }, computedCrossings.keys.toSet());
    expect(illustrious18Plays.first.handLabel, '16 vs 10');
    expect(illustrious18Plays[2].handLabel, '10,10 vs 5');
    expect(fab4.last.handLabel, '15 vs A');
  });

  test('indices agree with the calculated crossing points', () {
    for (final d in [...illustrious18Plays, ...fab4]) {
      final (s17, h17) = computedCrossings[d.id]!;
      expect(d.index(h17: false), closeTo(s17, 0.7), reason: d.id);
      expect(d.index(h17: true), closeTo(h17, 0.7), reason: d.id);
    }
  });

  test('H17 changes exactly four indices', () {
    expect(
      {
        for (final d in [...illustrious18Plays, ...fab4])
          if (d.indexS17 != d.indexH17) d.id: d.indexH17,
      },
      {'11vA': -1, '10vA': 3, '12v6': -3, 'R15vA': -1},
    );
  });

  test('each deviation switches exactly at its index', () {
    for (final h17 in [false, true]) {
      for (final (plays, legal) in [
        (illustrious18Plays, _noSurrender),
        (fab4, _all),
      ]) {
        for (final d in plays) {
          final index = d.index(h17: h17);
          for (final tc in [index - 3, index - 1, index, index + 3]) {
            final advice = _advise(_cardsFor(d), d.up, legal, tc: tc, h17: h17);
            final want = tc >= index ? d.atOrAbove : d.below;
            expect(advice.action, want, reason: '${d.id} h17=$h17 tc=$tc');
            expect(advice.deviation?.id, want == advice.basic ? null : d.id);
            if (advice.deviation != null) {
              expect(advice.reason, contains(signed(index)));
            }
          }
        }
      }
    }
  });

  test(
    'every hand, count and set of plays gives a legal, explained answer',
    () {
      final hands = [
        for (final a in Rank.values)
          for (final b in Rank.values)
            if (!(a.isAce && b.isTen) && !(a.isTen && b.isAce))
              BlackjackHand([
                PlayingCard(a, Suit.spades),
                PlayingCard(b, Suit.hearts),
              ]),
        _hand('2s 3h 4d'),
        _hand('5s 5h 6d'),
        _hand('As 2h 4d'),
        _hand('As 6h 9d'),
      ];
      final ids = {
        for (final d in [...illustrious18Plays, ...fab4]) d.id,
      };
      for (final h17 in [false, true]) {
        for (final das in [false, true]) {
          for (final ls in [false, true]) {
            final rules = GameRules(
              hitSoft17: h17,
              doubleAfterSplit: das,
              lateSurrender: ls,
            );
            final advisor = StrategyAdvisor(rules);
            for (final hand in hands) {
              for (final legal in [openingActions(hand, rules), _late]) {
                for (var up = 2; up <= 11; up++) {
                  for (final tc in [null, for (var i = -8; i <= 8; i++) i]) {
                    final advice = advisor.advise(
                      hand: hand,
                      dealerUp: _rank(up),
                      legal: legal,
                      trueCount: tc,
                    );
                    expect(legal, contains(advice.action));
                    expect(legal, contains(advice.basic));
                    expect(legal, containsAll(advice.alsoFine));
                    expect(advice.reason, endsWith('.'));
                    expect(
                      advice.deviation == null,
                      advice.action == advice.basic,
                    );
                    if (tc == null) expect(advice.deviation, isNull);
                    if (advice.deviation case final d?) {
                      expect(ids, contains(d.id));
                      expect(hand.isSoft, isFalse);
                      expect(advice.basic, isNot(_p));
                    }
                  }
                }
              }
            }
          }
        }
      }
    },
  );

  test('16 against 10 at exactly zero accepts either play', () {
    expect(_advise('Ts 6h', 10, _noSurrender, tc: 0).alsoFine, {_h});
    expect(_advise('5s 5h 6d', 10, _late, tc: 0).alsoFine, {_h});
    expect(_advise('Ts 6h', 10, _noSurrender, tc: 1).alsoFine, isEmpty);
    expect(_advise('Ts 6h', 10, _noSurrender, tc: -1).alsoFine, isEmpty);
    expect(_advise('Ts 6h', 10, _noSurrender).alsoFine, isEmpty);
    expect(_advise('Ts 6h', 10, _all, tc: 0).alsoFine, isEmpty);
    expect(_advise('Ts 6h', 9, _noSurrender, tc: 0).alsoFine, isEmpty);
  });

  test('reasons', () {
    expect(
      _advise('9s 6h', 10, _noSurrender, tc: 4).reason,
      'At true +4 or higher, stand on 15 against 10.',
    );
    expect(
      _advise('9s 6h', 10, _all, tc: -1).reason,
      'Below true 0, hit 15 against 10.',
    );
    expect(
      _advise('Ts Kh', 5, _noSurrender, tc: 5).reason,
      'At true +5 or higher, split a pair of 10s against 5.',
    );
    expect(
      _advise('6s 5h', 11, _noSurrender, tc: 1).reason,
      'At true +1 or higher, double 11 against ace.',
    );
    expect(
      _advise('Ts 2h', 3, _noSurrender).reason,
      'Stand on 12 only against 4, 5 or 6.',
    );
  });

  test('grading', () {
    const advisor = StrategyAdvisor(GameRules());
    final deviation = _advise('Ts 5h', 10, _noSurrender, tc: 4);
    PlayGrade grade(PlayAdvice a, PlayerAction chosen, bool deviations) =>
        advisor.grade(a, chosen, deviations: deviations);
    expect(grade(deviation, _s, true), PlayGrade.correct);
    expect(grade(deviation, _s, false), PlayGrade.correct);
    expect(grade(deviation, _h, true), PlayGrade.missedDeviation);
    expect(grade(deviation, _h, false), PlayGrade.correct);
    expect(grade(deviation, _d, true), PlayGrade.mistake);
    expect(grade(deviation, _d, false), PlayGrade.mistake);
    final close = _advise('Ts 6h', 10, _noSurrender, tc: 0);
    expect(grade(close, _h, true), PlayGrade.correct);
    final basic = _advise('Ts 5h', 10, _noSurrender);
    expect(grade(basic, _s, true), PlayGrade.mistake);
    expect(grade(basic, _h, true), PlayGrade.correct);
  });

  test('insurance indices match the tens left at that count', () {
    // At a true count of x, a deck of 52 is short of each rank in proportion
    // to its tag, so its tens number 16 + 32x / (sum of squared tags) for a
    // tag of -2, half that for -1. Insurance needs a third of the cards.
    for (final s in CountingSystem.values.where((s) => s.usesTrueCount)) {
      final squares = PlayingCard.deck()
          .map((c) => s.tag(c.rank) * s.tag(c.rank))
          .reduce((a, b) => a + b);
      double tens(double x) => 16 - 16 * x * s.tag(Rank.ten) / squares;
      final index = insuranceIndexFor(s);
      // Rounded down, a count of n means about n + a half.
      expect(tens(index + 0.5), greaterThan(52 / 3), reason: s.label);
      expect(tens(index - 0.5), lessThan(52 / 3), reason: s.label);
    }
  });

  test('insurance', () {
    const advisor = StrategyAdvisor(GameRules());
    bool take(CountingSystem s, {int? tc, int? rc}) =>
        advisor.takeInsurance(system: s, trueCount: tc, running: rc);
    expect(take(CountingSystem.hiLo, tc: 2, rc: 20), isFalse);
    expect(take(CountingSystem.hiLo, tc: 3), isTrue);
    expect(take(CountingSystem.hiLo, rc: 20), isFalse);
    expect(take(CountingSystem.ko, rc: 2, tc: 9), isFalse);
    expect(take(CountingSystem.ko, rc: 3), isTrue);
    expect(take(CountingSystem.ko), isFalse);
    for (final (s, index) in [
      (CountingSystem.hiOptI, 3),
      (CountingSystem.omegaII, 5),
      (CountingSystem.zen, 5),
    ]) {
      expect(take(s, tc: index - 1, rc: 30), isFalse, reason: s.label);
      expect(take(s, tc: index), isTrue, reason: s.label);
      expect(take(s, rc: 30), isFalse, reason: s.label);
    }
  });
}
