import 'package:ace_count/core/rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('defaults and labels', () {
    const rules = GameRules();
    expect(rules.summary, '6 decks, S17, 3:2, DAS, no surrender');
    expect(rules.statKey, 'S17-DAS-NS');
    expect(GameRules.lesson, rules);
    const other = GameRules(
      decks: 1,
      hitSoft17: true,
      payout: BlackjackPayout.sixToFive,
      doubleAfterSplit: false,
      lateSurrender: true,
    );
    expect(other.summary, '1 deck, H17, 6:5, no DAS, late surrender');
    expect(other.statKey, 'H17-NDAS-LS');
  });

  test('payouts are exact in cents', () {
    expect(BlackjackPayout.threeToTwo.winnings(1000), 1500);
    expect(BlackjackPayout.sixToFive.winnings(1000), 1200);
  });

  test('chip text', () {
    expect(formatChips(124000), '1,240');
    expect(formatChips(1250), '12.50');
    expect(formatChips(1205), '12.05');
    expect(formatChips(-500), '\u22125');
    expect(formatChips(100000000), '1,000,000');
    expect(formatChips(0), '0');
  });

  test('copyWith changes only what is given', () {
    const rules = GameRules(decks: 8, lateSurrender: true);
    expect(rules.copyWith(), rules);
    expect(rules.copyWith().hashCode, rules.hashCode);
    final changed = rules.copyWith(hitSoft17: true, penetration: 0.6);
    expect(changed.decks, 8);
    expect(changed.hitSoft17, isTrue);
    expect(changed.lateSurrender, isTrue);
    expect(changed.penetration, 0.6);
    expect(changed, isNot(rules));
  });

  test('JSON round trip', () {
    for (final decks in GameRules.allowedDecks) {
      for (final payout in BlackjackPayout.values) {
        for (final flag in [false, true]) {
          final rules = GameRules(
            decks: decks,
            payout: payout,
            hitSoft17: flag,
            doubleAfterSplit: !flag,
            lateSurrender: flag,
            penetration: 0.7,
          );
          expect(GameRules.fromJson(rules.toJson()), rules);
        }
      }
    }
  });

  test('bad JSON falls back field by field', () {
    for (final bad in [null, 3, 'x', <Object>[], <String, Object?>{}]) {
      expect(GameRules.fromJson(bad), const GameRules());
    }
    expect(
      GameRules.fromJson({
        'decks': 5,
        'hitSoft17': true,
        'payout': 'even',
        'doubleAfterSplit': 'no',
        'lateSurrender': null,
        'penetration': 3,
      }),
      const GameRules(hitSoft17: true),
    );
    expect(
      GameRules.fromJson({'decks': 2, 'penetration': 0.85}).penetration,
      0.75,
    );
    expect(GameRules.fromJson({'penetration': double.nan}).penetration, 0.75);
  });
}
