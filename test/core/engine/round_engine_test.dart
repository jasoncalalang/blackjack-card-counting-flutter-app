import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/engine/round_engine.dart';
import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/shoe.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'engine_support.dart';

const hit = PlayerAction.hit;
const stand = PlayerAction.stand;
const dbl = PlayerAction.doubleDown;
const split = PlayerAction.split;
const surrender = PlayerAction.surrender;

/// Cards are dealt player, dealer up, player, dealer hole, then as drawn.
RoundEngine table(
  String cards, {
  GameRules rules = const GameRules(),
  Cents bankroll = 100000,
  double penetration = 1,
  Random? random,
}) => RoundEngine(
  rules: rules,
  shoe: Shoe.stacked(
    PlayingCard.parseAll(cards),
    decks: rules.decks,
    penetration: penetration,
    random: random,
  ),
  bankroll: bankroll,
);

List<String> play(
  RoundEngine engine,
  List<PlayerAction> actions, {
  Cents bet = 1000,
  bool? insure,
}) => [
  ...engine.placeBet(bet),
  if (insure != null) ...engine.resolveInsurance(take: insure),
  for (final action in actions) ...engine.act(action),
].map(describe).toList();

/// Everything a caller can see, to prove that a rejected call changed nothing.
String snapshot(RoundEngine e) => [
  e.phase,
  e.bankroll,
  e.activeHand,
  e.dealerCards,
  e.holeHidden,
  e.legalActions,
  e.shoe.cardsRemaining,
  for (final h in e.hands) [h.hand.cards, h.bet, h.status, h.outcome, h.net],
].join('|');

void rejects(RoundEngine e, void Function() call, Matcher error) {
  final before = snapshot(e);
  expect(call, throwsA(error));
  expect(snapshot(e), before);
}

void main() {
  group('payouts', () {
    void pays(
      String name,
      String cards,
      List<PlayerAction> actions,
      HandOutcome outcome,
      Cents net, {
      GameRules rules = const GameRules(),
      Cents bet = 1000,
      bool? insure,
      Cents? handNet,
    }) {
      test(name, () {
        final e = table(cards, rules: rules);
        final events = play(e, actions, bet: bet, insure: insure);
        expect(e.phase, RoundPhase.settled);
        expect(e.hands.single.outcome, outcome);
        expect(e.hands.single.net, handNet ?? net);
        expect(events.last, 'end $net');
        expect(e.bankroll, 100000 + net);
      });
    }

    const win = HandOutcome.win;
    const lose = HandOutcome.lose;
    const push = HandOutcome.push;
    const bj = HandOutcome.blackjack;
    const late = GameRules(lateSurrender: true);
    const sixToFive = GameRules(payout: BlackjackPayout.sixToFive);

    pays('higher total wins 1:1', 'Ts 7d Td Tc', [stand], win, 1000);
    pays('lower total loses', 'Ts 9d 8d Tc', [stand], lose, -1000);
    pays('equal totals push', 'Ts 8d 8d Tc', [stand], push, 0);
    pays('dealer bust pays', 'Ts 6d 3d Tc Tc', [stand], win, 1000);
    pays('player bust loses', 'Ts 6d 6d Tc Tc', [hit], HandOutcome.bust, -1000);
    pays('natural pays 3:2', 'As 7d Kd Tc', [], bj, 1500);
    pays('one chip natural 3:2', 'As 7d Kd Tc', [], bj, 150, bet: 100);
    pays('natural pays 6:5', 'As 7d Kd Tc', [], bj, 1200, rules: sixToFive);
    pays(
      'one chip natural 6:5',
      'As 7d Kd Tc',
      [],
      bj,
      120,
      bet: 100,
      rules: sixToFive,
    );
    pays('natural against a ten up', 'As Td Kd 9c', [], bj, 1500);
    pays('both naturals push', 'As Td Kd Ac', [], push, 0);
    pays('dealer natural, ten up', 'Ts Td 9d Ac', [], lose, -1000);
    pays(
      'dealer natural beats 20',
      'Ts Ad Td Kc',
      [],
      lose,
      -1000,
      insure: false,
    );
    pays(
      'insurance won',
      'Ts Ad 9d Kc',
      [],
      lose,
      0,
      insure: true,
      handNet: -1000,
    );
    pays(
      'insurance lost, hand won',
      'Ts Ad Td 8c',
      [stand],
      win,
      500,
      insure: true,
      handNet: 1000,
    );
    pays(
      'insurance lost, hand lost',
      'Ts Ad 8d 8c',
      [stand],
      lose,
      -1500,
      insure: true,
      handNet: -1000,
    );
    pays(
      'even money, dealer natural',
      'As Ad Kd Kc',
      [],
      push,
      1000,
      insure: true,
      handNet: 0,
    );
    pays(
      'even money, no dealer natural',
      'As Ad Kd 9c',
      [],
      bj,
      1000,
      insure: true,
      handNet: 1500,
    );
    pays(
      'natural, insurance declined, push',
      'As Ad Kd Kc',
      [],
      push,
      0,
      insure: false,
    );
    pays(
      'one chip insurance is half a chip',
      'Ts Ad 9d 9c',
      [stand],
      lose,
      -150,
      bet: 100,
      insure: true,
      handNet: -100,
    );
    pays('double won', '6s 6d 5d Tc Td Tc', [dbl], win, 2000);
    pays('double lost', '6s 9d 5d Tc 2d', [dbl], lose, -2000);
    pays('double pushed', '6s 9d 5d Tc 8d', [dbl], push, 0);
    pays('double bust', 'Ts 9d 5d Tc 8d', [dbl], HandOutcome.bust, -2000);
    pays(
      'surrender',
      'Ts Td 6d 9c',
      [surrender],
      HandOutcome.surrender,
      -500,
      rules: late,
    );
    pays(
      'one chip surrender',
      'Ts Td 6d 9c',
      [surrender],
      HandOutcome.surrender,
      -50,
      rules: late,
      bet: 100,
    );
    pays('three card 21 is not a natural', '7s 9d 7d Tc 7c', [hit], win, 1000);
  });

  group('event order', () {
    test('plain round: hole card stays out of the count until revealed', () {
      final e = table('5s 6d 6d Tc 9c 5h');
      expect(e.placeBet(1000).map(describe), [
        'player0 5s',
        'dealer 6d',
        'player0 6d',
        'hole',
        'hand0',
      ]);
      expect(e.holeHidden, isTrue);
      expect(e.dealerUp, PlayingCard.parse('6d'));
      expect(e.bankroll, 99000);
      expect(e.act(hit).map(describe), ['hit0', 'player0 9c']);
      expect(e.act(stand).map(describe), [
        'stand0',
        'reveal Tc',
        'dealer 5h',
        'settle0 lose -1000',
        'end -1000',
      ]);
      expect(e.holeHidden, isFalse);
    });

    test('a hidden hole card never moves the count', () {
      final e = table('5s 6d 6d Tc 9c 5h');
      final counter = RunningCounter(system: CountingSystem.hiLo, decks: 6);
      follow(counter, e.placeBet(1000));
      expect((counter.running, counter.cardsSeen), (3, 3));
      follow(counter, e.act(hit));
      expect((counter.running, counter.cardsSeen), (3, 4));
      follow(counter, e.act(stand));
      expect((counter.running, counter.cardsSeen), (3, 6));
    });

    test('ten up peeks, other cards do not', () {
      expect(play(table('Ts Td 9d 9c'), []), contains('peek false'));
      expect(play(table('Ts Td 9d Ac'), []).sublist(4), [
        'peek true',
        'reveal Ac',
        'settle0 lose -1000',
        'end -1000',
      ]);
      expect(
        play(table('Ts 9d 9d 9c'), []).where((e) => e.startsWith('peek')),
        isEmpty,
      );
    });

    test('ace up stops for insurance before the peek', () {
      final e = table('Ts Ad 9d Kc');
      expect(e.placeBet(1000).map(describe).last, 'insurance?');
      expect(e.phase, RoundPhase.insurance);
      expect(e.legalActions, isEmpty);
      expect(e.canInsure, isTrue);
      expect(e.holeHidden, isTrue);
      expect(e.resolveInsurance(take: true).map(describe), [
        'peek true',
        'reveal Kc',
        'insurance won 1000',
        'settle0 lose -1000',
        'end 0',
      ]);
    });

    test('no dealer natural: insurance is lost and play goes on', () {
      final e = table('Ts Ad 9d 9c')..placeBet(1000);
      expect(e.resolveInsurance(take: true).map(describe), [
        'peek false',
        'insurance lost -500',
        'hand0',
      ]);
      expect(e.bankroll, 98500);
      expect(e.phase, RoundPhase.playerTurn);
      expect(e.holeHidden, isTrue);
    });

    test('player natural is also offered insurance', () {
      final e = table('As Ad Kd 9c')..placeBet(1000);
      expect(e.phase, RoundPhase.insurance);
      expect(e.hands.single.status, HandStatus.blackjack);
      expect(e.resolveInsurance(take: false).map(describe), [
        'peek false',
        'insurance declined 0',
        'reveal 9c',
        'settle0 blackjack 1500',
        'end 1500',
      ]);
    });
  });

  group('dealer', () {
    test('stands on soft 17 under S17', () {
      final e = table('Ts 6d 8d Ac 5c');
      play(e, [stand]);
      expect(e.dealerCards, hasLength(2));
      expect(e.bankroll, 101000);
    });

    test('hits soft 17 under H17', () {
      final e = table(
        'Ts 6d 8d Ac 3c',
        rules: const GameRules(hitSoft17: true),
      );
      play(e, [stand]);
      expect(e.dealerCards, hasLength(3));
      expect(e.bankroll, 99000);
    });

    test('stands on hard 17 and soft 18 under H17', () {
      for (final cards in ['Ts 7d 8d Tc 3c', 'Ts 7d 8d Ac 3c']) {
        final e = table(cards, rules: const GameRules(hitSoft17: true));
        play(e, [stand]);
        expect(e.dealerCards, hasLength(2));
      }
    });

    test('soft 17 that turns hard 17 stands under H17', () {
      final e = table(
        'Ts 6d 8d Ac Tc 4c',
        rules: const GameRules(hitSoft17: true),
      );
      play(e, [stand]);
      expect(e.dealerCards, hasLength(3));
    });

    test('draws through a multi-card hand to 17 or more', () {
      final e = table('Ts 2d 8d 2c 2h 3h Ac 6c');
      expect(play(e, [stand]).sublist(6), [
        'reveal 2c',
        'dealer 2h',
        'dealer 3h',
        'dealer Ac',
        'settle0 lose -1000',
        'end -1000',
      ]);
    });

    test('turns the hole card but does not draw when the player busts', () {
      final e = table('Ts 6d 6d Tc Th 5h');
      expect(play(e, [hit]).sublist(5), [
        'hit0',
        'player0 Th',
        'reveal Tc',
        'settle0 bust -1000',
        'end -1000',
      ]);
      expect(e.shoe.cardsRemaining, 1);
    });

    test('does not draw when every split hand busts', () {
      final e = table('8s 6d 8d Tc 6c Kc 7c Kd 5h');
      final events = play(e, [split, hit, hit]);
      expect(events.sublist(events.length - 4), [
        'reveal Tc',
        'settle0 bust -1000',
        'settle1 bust -1000',
        'end -2000',
      ]);
      expect(e.dealerCards, hasLength(2));
      expect(e.shoe.cardsRemaining, 1);
    });

    test('draws when one of several hands is still live', () {
      final e = table('8s 6d 8d Tc 6c Kc 9c Kd');
      play(e, [split, hit, stand]);
      expect(e.dealerCards, hasLength(3));
      expect(e.hands.map((h) => h.outcome), [
        HandOutcome.bust,
        HandOutcome.win,
      ]);
      expect(e.bankroll, 100000);
    });

    test('does not draw after a surrender', () {
      final e = table(
        'Ts 6d 6d Tc 5h',
        rules: const GameRules(lateSurrender: true),
      );
      play(e, [surrender]);
      expect(e.dealerCards, hasLength(2));
    });
  });

  group('splits', () {
    test('the second hand gets its card when it is activated', () {
      final e = table('8s 6d 8d Tc 3c Ts 2c 9h Th');
      expect(play(e, [split]).sublist(5), ['split0', 'player0 3c']);
      expect(e.bankroll, 98000);
      expect(e.hands[1].hand.cards, hasLength(1));
      expect(e.act(hit).map(describe), [
        'hit0',
        'player0 Ts',
        'hand1',
        'player1 2c',
      ]);
      expect(e.activeHand, 1);
      expect(e.act(dbl).map(describe), [
        'doubleDown1',
        'player1 9h',
        'reveal Tc',
        'dealer Th',
        'settle0 win 1000',
        'settle1 win 2000',
        'end 3000',
      ]);
      expect(e.bankroll, 103000);
    });

    test('re-splits to four hands and no further', () {
      final four = table('8s 6d 8d Tc 8c 8h 8s 8d Td Th Ts Tc');
      play(four, [split, split, split]);
      expect(four.hands[0].hand.isPair, isTrue);
      expect(four.legalActions, isNot(contains(split)));
      for (var i = 0; i < 4; i++) {
        expect(four.activeHand, i);
        four.act(stand);
      }
      expect(four.hands.map((h) => h.net), everyElement(1000));
      expect(four.bankroll, 104000);
    });

    test('splitting a later hand keeps the finished ones in place', () {
      final e = table('8s 6d 8d Tc Tc 8h Td Th Tc');
      play(e, [split, stand]);
      expect(e.activeHand, 1);
      expect(e.act(split).map(describe), ['split1', 'player1 Td']);
      expect(e.act(stand).map(describe), ['stand1', 'hand2', 'player2 Th']);
      e.act(stand);
      expect(e.bankroll, 103000);
    });

    test('ten-value cards of different rank can be split', () {
      final e = table('Ts 6d Kd Tc')..placeBet(1000);
      expect(e.legalActions, contains(split));
    });

    test('split aces get one card each, with no decision', () {
      final e = table('As 6d Ad Tc 5c Ah 2h');
      expect(play(e, [split]).sublist(5), [
        'split0',
        'player0 5c',
        'hand1',
        'player1 Ah',
        'reveal Tc',
        'dealer 2h',
        'settle0 lose -1000',
        'settle1 lose -1000',
        'end -2000',
      ]);
      expect(e.hands.map((h) => h.status), everyElement(HandStatus.stood));
    });

    test('21 after a split is not a natural and pays 1:1', () {
      final e = table('As 6d Ad Tc Kc Kh Th');
      play(e, [split]);
      expect(e.hands.map((h) => h.hand.total), [21, 21]);
      expect(e.hands.map((h) => h.outcome), everyElement(HandOutcome.win));
      expect(e.bankroll, 102000);
    });

    test('21 after splitting tens stands by itself, pays 1:1 and can push', () {
      final e = table('Ts 6d Kd 5c Ac 9c Th');
      play(e, [split]);
      expect(e.activeHand, 1);
      expect(e.hands.first.status, HandStatus.stood);
      e.act(stand);
      expect(e.hands.first.outcome, HandOutcome.push);
      expect(e.hands.last.outcome, HandOutcome.lose);
      expect(e.bankroll, 99000);
    });

    test('no double after a split when the rules forbid it', () {
      const cards = '8s 6d 8d Tc 3c 4c Th';
      final e = table(cards, rules: const GameRules(doubleAfterSplit: false));
      play(e, [split]);
      expect(e.legalActions, {hit, stand});
      final das = table(cards);
      play(das, [split]);
      expect(das.legalActions, {hit, stand, dbl});
    });

    test('no surrender after a split', () {
      final e = table(
        '8s 6d 8d Tc 3c',
        rules: const GameRules(lateSurrender: true),
      )..placeBet(1000);
      expect(e.legalActions, {hit, stand, dbl, split, surrender});
      e.act(split);
      expect(e.legalActions, isNot(contains(surrender)));
    });
  });

  group('dealer natural takes only the original bet', () {
    test('a pair or a double hand never gets to add money', () {
      for (final cards in ['8s Td 8d Ac', '6s Td 5d Ac']) {
        final e = table(cards);
        play(e, []);
        expect(e.phase, RoundPhase.settled);
        expect(e.bankroll, 99000);
        expect(() => e.act(split), throwsStateError);
        expect(() => e.act(dbl), throwsStateError);
      }
    });

    test('with an ace up, insurance exactly covers the lost bet', () {
      for (final cards in ['8s Ad 8d Kc', '6s Ad 5d Kc']) {
        final e = table(cards);
        play(e, [], insure: true);
        expect(e.phase, RoundPhase.settled);
        expect(e.bankroll, 100000);
      }
    });

    test('late surrender is not possible against a natural', () {
      final e = table(
        'Ts Td 6d Ac',
        rules: const GameRules(lateSurrender: true),
      );
      play(e, []);
      expect(e.legalActions, isEmpty);
      expect(e.bankroll, 99000);
    });

    test('insurance lost before a double and a split settles separately', () {
      final d = table('6s Ad 5d 6c Td');
      expect(play(d, [dbl], insure: true).last, 'end 1500');
      final s = table('8s Ad 8d 6c Tc Td');
      expect(play(s, [split, stand, stand], insure: true).last, 'end 1500');
      expect(s.bankroll, 101500);
    });

    test('a drawn dealer 21 is not a natural', () {
      final e = table('7s 6d 7d 5c 7c Th');
      play(e, [hit]);
      expect(e.hands.single.outcome, HandOutcome.push);
    });
  });

  group('bankroll limits', () {
    test('no double or split without the money for it', () {
      final e = table('8s 6d 8d Tc 3c', bankroll: 1900)..placeBet(1000);
      expect(e.legalActions, {hit, stand});
      rejects(e, () => e.act(split), isStateError);
      rejects(e, () => e.act(dbl), isStateError);
    });

    test('exactly enough is enough, once', () {
      final e = table('8s 6d 8d Tc 3c Tc Td', bankroll: 2000)..placeBet(1000);
      expect(e.legalActions, containsAll([dbl, split]));
      e.act(split);
      expect(e.bankroll, 0);
      expect(e.legalActions, {hit, stand});
    });

    test('insurance needs half the bet', () {
      final poor = table('Ts Ad 9d 9c', bankroll: 1499)..placeBet(1000);
      expect(poor.canInsure, isFalse);
      rejects(poor, () => poor.resolveInsurance(take: true), isStateError);
      poor.resolveInsurance(take: false);
      expect(poor.phase, RoundPhase.playerTurn);
      final enough = table('Ts Ad 9d 9c', bankroll: 1500)..placeBet(1000);
      expect(enough.canInsure, isTrue);
      enough.resolveInsurance(take: true);
      expect(enough.bankroll, 0);
    });

    test('the whole bankroll can be bet, more cannot', () {
      final e = table('Ts 7d 9d Tc', bankroll: 1000);
      rejects(e, () => e.placeBet(1100), isArgumentError);
      e.placeBet(1000);
      expect(e.bankroll, 0);
    });

    test('bets are whole chips', () {
      final e = table('Ts 7d 9d Tc');
      for (final bet in [0, -100, 50, 150]) {
        rejects(e, () => e.placeBet(bet), isArgumentError);
      }
    });
  });

  test('calls in the wrong phase change nothing', () {
    final e = table('Ts Ad 5d 9c 2c', random: Random(1));
    void only(RoundPhase phase) {
      expect(e.phase, phase);
      if (phase != RoundPhase.betting) {
        rejects(e, () => e.placeBet(1000), isStateError);
      }
      if (phase != RoundPhase.insurance) {
        expect(e.canInsure, isFalse);
        rejects(e, () => e.resolveInsurance(take: false), isStateError);
      }
      if (phase != RoundPhase.playerTurn) {
        expect(e.legalActions, isEmpty);
        rejects(e, () => e.act(stand), isStateError);
      }
      if (phase != RoundPhase.settled) {
        rejects(e, e.prepareNextRound, isStateError);
      }
    }

    only(RoundPhase.betting);
    e.placeBet(1000);
    only(RoundPhase.insurance);
    e.resolveInsurance(take: false);
    only(RoundPhase.playerTurn);
    rejects(e, () => e.act(surrender), isStateError);
    e
      ..act(hit)
      ..act(stand);
    only(RoundPhase.settled);
    e.prepareNextRound();
    only(RoundPhase.betting);
  });

  test('the lists handed out cannot change the table', () {
    final e = table('Ts 7d 9d Tc')..placeBet(1000);
    expect(() => e.hands.clear(), throwsUnsupportedError);
    expect(() => e.dealerCards.clear(), throwsUnsupportedError);
  });

  group('shuffling', () {
    test('no shuffle before the cut card; the table is cleared', () {
      final e = table('Ts 7d 9d Tc 2c 2d 2h 2s', penetration: 0.75);
      play(e, [stand]);
      expect(e.prepareNextRound(), isEmpty);
      expect(e.phase, RoundPhase.betting);
      expect(e.hands, isEmpty);
      expect(e.dealerCards, isEmpty);
      expect(e.dealerUp, isNull);
      expect(e.shoe.cardsRemaining, 4);
    });

    test(
      'the cut card lets the round finish, then shuffles before the bet',
      () {
        final e = table(
          'Ts 7d 6d Tc 2c 2d 2h 2s',
          penetration: 0.5,
          random: Random(1),
        );
        final events = play(e, [hit, stand]);
        expect(e.shoe.cutCardReached, isTrue);
        expect(events.where((x) => x.startsWith('shuffle')), isEmpty);
        expect(e.prepareNextRound().map(describe), ['shuffle[]']);
        expect(e.shoe.cardsRemaining, 312);
        expect(e.placeBet(1000).whereType<ShoeShuffled>(), isEmpty);
      },
    );

    test('an empty shoe mid-round is refilled without the cards in play', () {
      final e = table(
        '2s 6d 2d Tc 3c',
        rules: const GameRules(decks: 1),
        random: Random(4),
      );
      play(e, [hit]);
      final counter = RunningCounter(system: CountingSystem.hiLo, decks: 1);
      final events = e.act(hit);
      expect(describe(events[1]), 'shuffle[2s 2d 3c 6d]');
      follow(counter, events);
      // The hole card and the new card are out of the shoe; only one was seen.
      expect(e.shoe.cardsRemaining, 52 - 6);
      expect(e.holeHidden, isTrue);
      expect(counter.cardsSeen, 5);
      final rest = [
        for (var i = e.shoe.cardsRemaining; i > 0; i--) e.shoe.draw(),
      ];
      final onTable = [...e.hands.single.hand.cards, ...e.dealerCards];
      expect({...rest, ...onTable}, hasLength(52));
    });
  });
}
