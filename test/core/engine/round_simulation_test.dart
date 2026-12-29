import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/engine/round_engine.dart';
import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/shoe.dart';
import 'package:ace_count/core/strategy/advisor.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'engine_support.dart';

class Totals {
  int rounds = 0, naturals = 0, dealerPlayed = 0, dealerBusts = 0;
  int shuffles = 0, split4 = 0;
  Cents staked = 0, net = 0;
  double get edge => net / staked;
}

/// Plain [expect] is too slow to call millions of times.
void check(bool ok, String what, RoundEngine e) {
  if (!ok) {
    fail(
      '$what: ${e.phase} ${e.bankroll} ${e.dealerCards} '
      '${[for (final h in e.hands) '${h.hand.cards} ${h.bet} ${h.status}']}',
    );
  }
}

typedef Strategy = PlayerAction Function(
  BlackjackHand hand,
  int up,
  Set<PlayerAction> legal,
);

/// Plays [rounds] rounds and checks the invariants after every single call.
/// Without a [strategy], bets, plays and insurance are random.
Totals simulate(
  GameRules rules,
  int seed,
  int rounds, {
  Strategy? strategy,
  Cents bankroll = 1000000000,
}) {
  final totals = Totals();
  final choices = Random(seed + 1);
  final shoe = Shoe(
    decks: rules.decks,
    penetration: rules.penetration,
    random: Random(seed),
  );
  final counter = RunningCounter(system: CountingSystem.ko, decks: rules.decks);
  final size = rules.decks * 52;
  var engine = RoundEngine(rules: rules, shoe: shoe, bankroll: bankroll);

  for (var r = 0; r < rounds; r++) {
    if (engine.bankroll < 1000) {
      engine = RoundEngine(rules: rules, shoe: shoe, bankroll: bankroll);
    }
    final start = engine.bankroll;
    final bet = strategy != null ? 1000 : (1 + choices.nextInt(10)) * 100;
    final events = <RoundEvent>[];
    void take(List<RoundEvent> next) {
      follow(counter, next);
      events.addAll(next);
      final hidden = engine.holeHidden ? 1 : 0;
      check(
        shoe.cardsRemaining + counter.cardsSeen + hidden == size,
        'cards conserved and only visible cards counted',
        engine,
      );
      check(engine.bankroll >= 0, 'bankroll never negative', engine);
      if (engine.phase == RoundPhase.settled) return;
      final staked = engine.hands.fold(0, (sum, h) => sum + h.bet);
      final insurance = next.whereType<InsuranceResolved>().fold(
        0,
        (sum, x) => sum + x.net,
      );
      check(
        engine.bankroll + staked <= start && insurance <= 0,
        'stakes have left the bankroll',
        engine,
      );
    }

    take(engine.placeBet(bet));
    if (engine.phase == RoundPhase.insurance) {
      take(
        engine.resolveInsurance(
          take: strategy == null && engine.canInsure && choices.nextBool(),
        ),
      );
    }
    while (engine.phase == RoundPhase.playerTurn) {
      final legal = engine.legalActions;
      final hand = engine.hands[engine.activeHand].hand;
      check(hand.cards.length >= 2 && hand.total < 21, 'can decide', engine);
      take(
        engine.act(
          strategy?.call(hand, engine.dealerUp!.value, legal) ??
              legal.elementAt(choices.nextInt(legal.length)),
        ),
      );
    }

    final hands = engine.hands;
    final net = (events.last as RoundEnded).net;
    final insurance = events.whereType<InsuranceResolved>().fold(
      0,
      (sum, x) => sum + x.net,
    );
    final handNet = hands.fold(0, (sum, h) => sum + h.net!);
    check(engine.bankroll == start + net, 'bankroll moves by the net', engine);
    check(net == handNet + insurance, 'net is hands plus insurance', engine);
    check(
      hands.isNotEmpty && hands.length <= GameRules.maxHands,
      'one to four hands',
      engine,
    );
    final reveals = events.whereType<HoleCardRevealed>().length;
    check(!engine.holeHidden && reveals == 1, 'hole revealed once', engine);
    final dealt = events.whereType<CardDealt>().length;
    final onTable =
        engine.dealerCards.length +
        hands.fold(0, (sum, h) => sum + h.hand.cards.length);
    check(dealt == onTable, 'every card came from one event', engine);
    if (shoe.cutCardReached) totals.shuffles++;

    final dealer = BlackjackHand(engine.dealerCards);
    final live = hands.any(
      (h) => h.status == HandStatus.stood || h.status == HandStatus.doubled,
    );
    if (live && !dealer.isBlackjack) {
      totals.dealerPlayed++;
      if (dealer.isBust) totals.dealerBusts++;
      check(
        dealer.total >= 17 &&
            !(rules.hitSoft17 && dealer.isSoft && dealer.total == 17),
        'dealer finished the hand',
        engine,
      );
    } else {
      check(dealer.cards.length == 2, 'dealer did not draw', engine);
    }

    totals
      ..rounds += 1
      ..staked += bet
      ..net += net
      ..naturals += hands.first.status == HandStatus.blackjack ? 1 : 0
      ..split4 += hands.length == 4 ? 1 : 0;

    final due = shoe.cutCardReached;
    final prepared = engine.prepareNextRound();
    check(
      prepared.whereType<ShoeShuffled>().length == (due ? 1 : 0),
      'shuffle exactly when the cut card is out',
      engine,
    );
    follow(counter, prepared);
  }
  return totals;
}

Rank _rank(int up) => Rank.values.firstWhere((r) => r.value == up);

void main() {
  test('random legal play keeps every invariant, for many rule sets', () {
    var seed = 100;
    for (final decks in GameRules.allowedDecks) {
      for (final h17 in [false, true]) {
        final rules = GameRules(
          decks: decks,
          hitSoft17: h17,
          payout: h17 ? BlackjackPayout.sixToFive : BlackjackPayout.threeToTwo,
          doubleAfterSplit: !h17,
          lateSurrender: decks != 6,
          penetration: decks <= 2 ? 0.75 : 0.85,
        );
        // A small bankroll, so running short of chips happens often.
        final t = simulate(rules, seed++, 5000, bankroll: 5050);
        expect(t.shuffles, greaterThan(50), reason: rules.summary);
        expect(t.split4, greaterThan(0), reason: rules.summary);
      }
    }
  });

  test('the app\'s own charts agree with the separate S17 strategy', () {
    const advisor = StrategyAdvisor(GameRules());
    simulate(
      const GameRules(),
      3,
      20000,
      strategy: (hand, up, legal) {
        final action = advisor
            .advise(hand: hand, dealerUp: _rank(up), legal: legal)
            .action;
        if (action != basicPlay(hand, up, legal)) {
          fail('${hand.cards} against $up: $action from $legal');
        }
        return action;
      },
    );
  });

  test('the app\'s own charts play every rule set', () {
    var seed = 40;
    for (final decks in [1, 6]) {
      for (final h17 in [false, true]) {
        for (final das in [false, true]) {
          for (final surrender in [false, true]) {
            final rules = GameRules(
              decks: decks,
              hitSoft17: h17,
              doubleAfterSplit: das,
              lateSurrender: surrender,
            );
            final advisor = StrategyAdvisor(rules);
            final t = simulate(
              rules,
              seed++,
              20000,
              strategy: (hand, up, legal) => advisor
                  .advise(hand: hand, dealerUp: _rank(up), legal: legal)
                  .action,
            );
            // The standard error is about 0.8 points over so few rounds.
            expect(t.edge.abs(), lessThan(0.035), reason: rules.summary);
          }
        }
      }
    }
  });

  test('basic strategy over 400,000 rounds has a plausible house edge', () {
    final t = simulate(const GameRules(), 2024, 400000, strategy: basicPlay);
    printOnFailure('edge ${t.edge}, naturals ${t.naturals / t.rounds}');
    // About -0.4% in theory, with a standard error near 0.2 points here.
    expect(t.edge, inInclusiveRange(-0.015, 0));
    expect(t.naturals / t.rounds, closeTo(0.0475, 0.0015));
  });

  test('the dealer breaks as often as the published S17 figure', () {
    // About 28.2% of all rounds when no player ever busts. The dealer does not
    // draw against a player natural, so those rounds are left out by scaling.
    final t = simulate(
      const GameRules(),
      11,
      200000,
      strategy: (_, _, _) => PlayerAction.stand,
    );
    final bustRate = t.dealerBusts / (t.rounds - t.naturals);
    expect(bustRate, closeTo(0.282, 0.004));
  });

  test('6:5 costs about 1.4 points more than 3:2 on the same cards', () {
    final fair = simulate(const GameRules(), 7, 100000, strategy: basicPlay);
    final poor = simulate(
      const GameRules(payout: BlackjackPayout.sixToFive),
      7,
      100000,
      strategy: basicPlay,
    );
    expect(fair.edge - poor.edge, closeTo(0.0136, 0.001));
  });

  test('the same seed plays the same rounds', () {
    final a = simulate(const GameRules(), 5, 2000, strategy: basicPlay);
    final b = simulate(const GameRules(), 5, 2000, strategy: basicPlay);
    expect((a.net, a.naturals, a.shuffles), (b.net, b.naturals, b.shuffles));
  });
}
