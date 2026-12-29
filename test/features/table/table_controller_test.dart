import 'dart:math';

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/features/table/table_controller.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'table_support.dart';

void main() {
  group('count', () {
    test('follows the cards that are face up', () async {
      // Player 10,6; dealer 5 up, 6 down; then a hit.
      final (table, _) = await newTable('Tc 5d 6h 6s 2c Td');
      table.deal();
      expect(table.running, 1); // -1 +1 +1, the hole card is not counted
      expect(table.cardsRemaining, 308);
      table.act(PlayerAction.hit);
      expect(table.running, 2);
      table.act(PlayerAction.stand);
      expect(table.running, 2 + 1 - 1); // hole 6, then the ten
      expect(table.resultHeading, 'You lose 10');
      expect(table.resultDetail, '21 beats your 18.');
    });

    test('moves one card at a time and a tap finishes the replay', () async {
      final (table, _) = await newTable('2c 3d 4h 9s', instant: false);
      table.deal();
      expect(table.busy, isTrue);
      expect(table.running, 1);
      expect(table.legalActions, isEmpty);
      table.act(PlayerAction.hit); // ignored
      table.finishReplay();
      expect(table.busy, isFalse);
      expect(table.running, 3);
      expect(table.legalActions, contains(PlayerAction.hit));
      table.dispose();
    });

    test('KO starts at its own count and has no true count', () async {
      final (table, _) = await newTable(
        '7c 3d 4h 9s',
        settings: const AppSettings(system: CountingSystem.ko),
      );
      expect(table.running, -20);
      expect(table.trueCountNow, isNull);
      table.deal();
      expect(table.running, -17);
    });
  });

  group('chips', () {
    test('double and split leave the bankroll when they are placed', () async {
      final (table, services) = await newTable(
        '8c 6d 8d Th 3h 9s Tc 5c',
        options: const TableOptions(checkEvery: 1),
      );
      table.setBetUnits(2);
      table.deal();
      expect(table.bankroll, startingBankroll - 2000);
      table.act(PlayerAction.split);
      expect(table.hands, hasLength(2));
      expect(table.bankroll, startingBankroll - 4000);
      table.act(PlayerAction.doubleDown); // 8,3 and a 9 is 20
      expect(table.activeHand, 1);
      expect(table.bankroll, startingBankroll - 6000);
      table.act(PlayerAction.stand); // 8,10 against 6,10,5 = 21
      expect(table.hands.map((h) => h.outcome), everyElement(HandOutcome.lose));
      expect(table.bankroll, startingBankroll - 6000);
      expect(table.resultHeading, 'You lose 60');
      final saved = services.stats.table;
      expect(saved.bankroll, table.bankroll);
      expect((saved.rounds, saved.hands, saved.decisions), (1, 2, 3));
      expect(saved.correct, 3);
      expect(table.log.net, -6000);
    });

    test('blackjack pays by the rules', () async {
      for (final (payout, won) in [
        (BlackjackPayout.threeToTwo, 1500),
        (BlackjackPayout.sixToFive, 1200),
      ]) {
        final (table, _) = await newTable(
          'Ac 5d Kh 9s',
          settings: AppSettings(rules: GameRules(payout: payout)),
        );
        table.deal();
        expect(table.showsResult, isTrue);
        expect(table.roundNet, won);
        expect(table.resultDetail, 'Blackjack pays ${payout.label}.');
      }
    });

    test('going broke, then fresh chips on the same shoe', () async {
      final (table, services) = await newTable('Tc Td 9h Ts', bankroll: 1000);
      table.deal();
      expect(table.legalActions, isNot(contains(PlayerAction.doubleDown)));
      table.act(PlayerAction.stand);
      expect(table.broke, isTrue);
      final count = table.running, left = table.cardsRemaining;
      table.nextRound();
      expect(table.canDeal, isFalse);
      table.resetChips();
      expect(table.bankroll, startingBankroll);
      expect(services.stats.table.bankroll, startingBankroll);
      expect(table.canDeal, isTrue);
      expect((table.running, table.cardsRemaining), (count, left));
    });

    test(
      'chips that could not be read at launch are not overwritten',
      () async {
        final kv = MemoryKeyValueStore();
        final before = await AppServices.load(kv);
        before.stats.addRound(hands: 1, decisions: 0, correct: 0, net: 400000);
        await before.stats.retrySave();

        kv.failReads = true;
        final services = await AppServices.load(kv);
        final table = TableController(
          settings: const AppSettings(),
          options: const TableOptions(),
          stats: services.stats,
          random: Random(1),
          createShoe: stacked('Tc 9d Th 9s Tc 9d Th 9s'),
        )..instant = true;
        expect(table.bankroll, startingBankroll);
        kv.failReads = false;
        table.deal();
        table.act(PlayerAction.stand); // wins 10
        await pumpEventQueue();
        expect(services.stats.table.rounds, 2);
        expect(services.stats.table.bankroll, 501000);
        expect(table.bankroll, 501000);
        table.nextRound();
        table.deal();
        table.act(PlayerAction.stand);
        expect(services.stats.table.bankroll, 502000);
        expect(table.bankroll, 502000);
      },
    );

    test('a bet the chips no longer cover is lowered', () async {
      final (table, _) = await newTable('Tc Td 9h Ts', bankroll: 5000);
      table.setBetUnits(4);
      table.deal();
      table.act(PlayerAction.stand);
      table.nextRound();
      expect(table.betFits, isFalse);
      expect(table.betUnits, 1);
    });
  });

  group('coach', () {
    test('a basic strategy mistake is explained at once', () async {
      final (table, _) = await newTable('5c 6d 6h Ts 2c Td');
      table.deal();
      table.act(PlayerAction.hit); // 11 against 6
      expect(table.lastPlayRight, isFalse);
      expect(table.note!.title, 'Basic strategy says double');
      expect(table.note!.message, startsWith('11 against 6.'));
      expect(table.log.slips, ['11 against 6: double, not hit']);
      expect(table.log.cells, {'h11v6'});
      table.dismissNote();
      expect(table.note, isNull);
    });

    test('a right play that loses is still right', () async {
      final (table, _) = await newTable('Tc Td 9h Ts');
      table.deal();
      table.act(PlayerAction.stand);
      expect(table.roundNet, lessThan(0));
      expect(table.lastPlayRight, isTrue);
      expect(table.log.correct, 1);
    });

    test('after the hand: silent first, then every slip', () async {
      final (table, _) = await newTable(
        '5c 6d 6h Ts 2c Td',
        options: const TableOptions(coach: CoachMode.afterHand),
      );
      table.deal();
      table.act(PlayerAction.hit);
      expect(table.note, isNull);
      expect(table.lastPlayRight, isNull);
      table.act(PlayerAction.stand);
      expect(table.note!.title, '1 play to look at');
      expect(table.note!.message, '11 against 6: double, not hit.');
    });

    test('off: nothing at the table, all in the shoe log', () async {
      final (table, _) = await newTable(
        '5c 6d 6h Ts 2c Td',
        options: const TableOptions(coach: CoachMode.off),
      );
      table.deal();
      expect(table.canHint, isFalse);
      table.act(PlayerAction.hit);
      table.act(PlayerAction.stand);
      expect(table.note, isNull);
      expect(table.log.slips, hasLength(1));
    });

    // Half a deck in one round: the low cards make the true count high.
    const low = '2c 3c 2d 3d 4c 4d 5c 5d 6c';
    Future<bool?> sixteenAgainstTen({
      required bool deviations,
      required PlayerAction play,
    }) async {
      // Round 1: 2,2 against 3,3; hits 4,4,5 = 17; dealer 5,6 = 17.
      final (table, _) = await newTable(
        '$low Tc Td 6h 9s',
        settings: const AppSettings(rules: GameRules(decks: 1)),
        options: TableOptions(coachDeviations: deviations),
        shoe: stacked('$low Tc Td 6h 9s', size: 52),
      );
      table.deal();
      while (table.midHand && table.hands.first.hand.total < 17) {
        table.act(PlayerAction.hit);
      }
      table.act(PlayerAction.stand);
      expect(table.trueCountNow, greaterThan(3));
      table.nextRound();
      table.deal();
      expect(table.hands.first.hand.total, 16);
      final before = table.log.missedDeviations;
      table.act(play);
      if (deviations && play == PlayerAction.hit) {
        expect(table.note!.title, 'Missed deviation');
        expect(table.note!.message, contains('stand on 16 against 10'));
        expect(table.log.missedDeviations, before + 1);
      }
      return table.lastPlayRight;
    }

    test('deviations use the count now', () async {
      expect(
        await sixteenAgainstTen(deviations: true, play: PlayerAction.stand),
        isTrue,
      );
      expect(
        await sixteenAgainstTen(deviations: true, play: PlayerAction.hit),
        isFalse,
      );
    });

    test('without deviations both basic and count plays are right', () async {
      for (final play in [PlayerAction.stand, PlayerAction.hit]) {
        expect(await sixteenAgainstTen(deviations: false, play: play), isTrue);
      }
    });

    test('a hinted play is not scored', () async {
      final (table, services) = await newTable('5c 6d 6h Ts 9c Td');
      table.deal();
      table.hint();
      expect(table.note!.title, 'Hint: double');
      table.act(PlayerAction.doubleDown);
      expect(table.log.hints, 1);
      expect(table.log.decisions, 0);
      expect(services.stats.table.decisions, 0);
    });
  });

  group('insurance', () {
    test('taken and won cancels the lost bet', () async {
      final (table, _) = await newTable('Tc Ad 9h Ks');
      table.setBetUnits(2);
      table.deal();
      expect(table.phase, RoundPhase.insurance);
      expect(table.insuranceStake, 1000);
      table.resolveInsurance(take: true);
      expect(table.roundNet, 0);
      expect(table.resultHeading, 'You break even');
      expect(table.resultDetail, contains('Insurance won 20.'));
      expect(table.bankroll, startingBankroll);
      expect(table.log.net, 0);
      expect(table.lastPlayRight, isFalse); // the count was -2
    });

    test('declined at a low count is right and play goes on', () async {
      final (table, _) = await newTable('Tc Ad 9h 7s');
      table.deal();
      table.resolveInsurance(take: false);
      expect(table.lastPlayRight, isTrue);
      expect(table.phase, RoundPhase.playerTurn);
    });
  });

  test('insurance follows the count of every system', () async {
    for (final (system, index) in [
      (CountingSystem.hiLo, 3),
      (CountingSystem.hiOptI, 3),
      (CountingSystem.omegaII, 5),
      (CountingSystem.zen, 5),
    ]) {
      final (table, _) = await newTable(
        'Tc Ad 9h 7s',
        settings: AppSettings(system: system),
      );
      expect(table.insuranceThreshold, 'true +$index or higher');
    }
  });

  group('insurance without the chips or with a hint', () {
    /// A push that leaves only low cards behind, then an ace for the dealer.
    Future<TableController> offered({
      Cents bankroll = 100000,
      bool hint = false,
    }) async {
      const cards = '5c 5d 6c 6d 5h 4c 5s 4d Tc Ad 9h 7s';
      final (table, _) = await newTable(
        cards,
        shoe: stacked(cards, size: 52),
        settings: const AppSettings(rules: GameRules(decks: 1)),
        options: const TableOptions(coachDeviations: true),
        bankroll: bankroll,
      );
      table.deal();
      table
        ..act(PlayerAction.hit)
        ..act(PlayerAction.hit)
        ..act(PlayerAction.stand);
      expect(table.bankroll, bankroll);
      table.nextRound();
      table.deal();
      expect(table.phase, RoundPhase.insurance);
      expect(table.playCount, greaterThanOrEqualTo(3));
      if (hint) table.hint();
      return table;
    }

    test('declining what you cannot afford is not scored', () async {
      final table = await offered(bankroll: 1000, hint: false);
      expect(table.canInsure, isFalse);
      final before = table.log.decisions;
      table.resolveInsurance(take: false);
      expect(table.note, isNull);
      expect(table.log.decisions, before);
      expect(table.log.missedDeviations, 0);
    });

    test('the hint does not suggest what you cannot afford', () async {
      final table = await offered(bankroll: 1000, hint: true);
      expect(table.note!.title, 'Hint: no insurance');
    });

    test('a hinted refusal is no missed deviation', () async {
      final hinted = await offered(hint: true);
      expect(hinted.note!.title, 'Hint: insure');
      hinted.resolveInsurance(take: false);
      expect(hinted.log.missedDeviations, 0);
      final alone = await offered();
      alone.resolveInsurance(take: false);
      expect(alone.log.missedDeviations, 1);
    });
  });

  group('resets from Settings while the table is open', () {
    test('between hands', () async {
      final (table, services) = await newTable('Tc Td 9h Ts', bankroll: 5000);
      await services.stats.resetBankroll();
      expect(table.bankroll, startingBankroll);
      table.deal();
      table.act(PlayerAction.stand);
      expect(services.stats.table.bankroll, startingBankroll - 1000);
    });

    test('in the middle of a hand the hand ends first', () async {
      final (table, services) = await newTable('Tc Td 9h Ts', bankroll: 5000);
      table.deal();
      await services.stats.resetBankroll();
      table.act(PlayerAction.stand);
      expect(services.stats.table.bankroll, startingBankroll);
      expect(table.bankroll, startingBankroll);
      table.nextRound();
      expect(table.canDeal, isTrue);
    });

    test('statistics start again, with this shoe', () async {
      final (table, services) = await newTable('Tc Td 9h Ts 8c 8d 8h 8s');
      table.deal();
      table.act(PlayerAction.stand);
      await services.stats.clear();
      expect(table.log.decisions, 0);
      expect(services.stats.table.rounds, 0);
      expect(table.bankroll, startingBankroll);
    });
  });

  test(
    'index plays use the count rounded down, whatever the setting',
    () async {
      // 16 against 10 with the count just below zero: truncating gives 0, but
      // the index of 0 is not reached.
      final (table, _) = await newTable(
        'Tc Td 6h 9s 5c',
        settings: const AppSettings(rounding: TrueCountRounding.truncate),
        options: const TableOptions(coachDeviations: true),
      );
      table.deal();
      expect(table.trueCountNow, 0);
      expect(table.playCount, -1);
      table.act(PlayerAction.hit);
      expect(table.lastPlayRight, isTrue);
    },
  );

  group('bets', () {
    test('are graded on the count before the deal', () async {
      final (table, services) = await newTable(
        '2c 3d 4h 5s',
        options: const TableOptions(betAdvice: BetAdviceMode.after),
      );
      table.setBetUnits(8);
      table.deal();
      expect(table.log.bets, 1);
      expect(table.log.betsGood, 0);
      expect(table.note!.message, 'The count suggested 1 unit and you bet 8.');
      table.act(PlayerAction.stand);
      expect(services.stats.table.bets, 1);
      expect(services.stats.table.betsGood, 0);
    });

    test('are left alone when nothing is asked about the count', () async {
      final (table, services) = await newTable(
        'Ac 5d Kh 9s',
        options: const TableOptions(betAdvice: BetAdviceMode.off),
      );
      table.setBetUnits(8);
      table.deal();
      expect(services.stats.table.bets, 0);
    });
  });

  group('shoe', () {
    test('a shuffle stops at the bet with a fresh count', () async {
      final (table, _) = await newTable(
        '',
        shoe: stacked('Tc 5d Th 9s Td', penetration: 0.01),
      );
      table.deal();
      table.act(PlayerAction.stand);
      expect(table.shuffleNext, isTrue);
      expect(table.suggestedBet, isNull);
      expect(table.running, isNot(0));
      expect(table.nextRound(), isTrue);
      expect(table.phase, RoundPhase.betting);
      expect(table.justShuffled, isTrue);
      expect(table.running, 0);
      expect(table.cardsRemaining, 312);
      expect(table.lastShoe!.rounds, 1);
      expect(table.log.rounds, 0);
    });

    test('new rules wait for the next shoe once this one is in use', () async {
      final (table, _) = await newTable('Tc 5d Th 9s Td');
      const two = AppSettings(rules: GameRules(decks: 2));
      table.applySettings(two);
      expect(table.rules.decks, 2); // unused shoe: at once
      table.deal();
      table.applySettings(const AppSettings(system: CountingSystem.ko));
      expect(table.newRulesWaiting, isTrue);
      table.newShoe(); // not in the middle of a hand
      expect(table.rules.decks, 2);
      table.act(PlayerAction.stand);
      table.newShoe();
      expect(table.newRulesWaiting, isFalse);
      expect(table.system, CountingSystem.ko);
      expect(table.running, -20);
    });

    test('the summary points at the weakest part', () async {
      final (table, _) = await newTable('5c 6d 6h Ts 2c Td');
      table.deal();
      table.act(PlayerAction.hit);
      table.act(PlayerAction.stand);
      expect(table.log.weakest, DrillId.basicStrategy);
    });
  });

  test('count checks: due after n rounds, exact, close and hints', () async {
    final (table, services) = await newTable(
      'Tc 5d Ah 9s',
      options: const TableOptions(checkEvery: 1),
    );
    table.deal(); // blackjack; running -1 +1 -1 = -1
    expect(table.checkDue, isTrue);
    table.beginCheck();
    expect(table.countVisible, isFalse);
    expect(table.checkRunning(-1).exact, isTrue);
    final off = table.checkRunning(1);
    expect((off.exact, off.within1), (false, false));
    expect(off.hint, contains('wrong side of zero'));
    expect(table.checkTrue(-1).exact, isTrue);
    expect(table.checkTrue(0).within1, isTrue);
    table.endCheck([table.checkRunning(-1), table.checkTrue(0)]);
    expect(services.stats.table.checks, 1);
    expect(services.stats.table.checksExact, 0);
    expect(services.stats.table.checksClose, 1);
    expect(table.checkDue, isFalse);
  });

  test('peeks are counted and end with the next deal', () async {
    final (table, _) = await newTable(
      'Ac 5d Kh 9s 2c 3c 4c 5c',
      options: const TableOptions(countDisplay: CountDisplay.peek),
    );
    expect(table.countVisible, isFalse);
    table.setPeeking(true);
    table.setPeeking(true);
    expect(table.countVisible, isTrue);
    expect(table.log.peeks, 1);
    table.deal();
    expect(table.countVisible, isFalse);
  });

  test('says one plain sentence for each event', () async {
    final (table, _) = await newTable('Tc 5d 6h Ts 2c 9d');
    table.deal();
    expect(
      table.spoken,
      'You have 10 of clubs and 6 of hearts, hard 16. '
      'Dealer shows 5 of diamonds.',
    );
    table.act(PlayerAction.hit);
    expect(table.spoken, 'You drew 2 of clubs. Hard 18.');
    table.act(PlayerAction.stand);
    expect(table.spoken, 'Dealer has 24, bust. You win 10.');
  });

  group('the shoe summary', () {
    test('keeps the system the shoe was counted with', () async {
      final (table, _) = await newTable('Tc 9d Th 9s');
      table.deal();
      table.act(PlayerAction.stand);
      final log = table.log;
      table.applySettings(const AppSettings(system: CountingSystem.ko));
      table.newShoe();
      expect(log.system, CountingSystem.hiLo);
      expect(table.log.system, CountingSystem.ko);
    });

    test('offers the index drill for Hi-Lo only', () {
      ShoeLog missed(CountingSystem system) => ShoeLog(system)
        ..decisions = 4
        ..correct = 3
        ..missedDeviations = 1;
      expect(missed(CountingSystem.hiLo).weakest, DrillId.deviations);
      for (final system in CountingSystem.values) {
        if (system == CountingSystem.hiLo) continue;
        expect(missed(system).weakest, isNot(DrillId.deviations));
      }
      expect(missed(CountingSystem.zen).weakest, DrillId.trueCount);
      expect(missed(CountingSystem.ko).weakest, DrillId.runningCount);
    });
  });

  test('the tick stays with the hand that was played', () async {
    final (table, _) = await newTable('8h 6d 8s Tc Td 5c');
    table.deal();
    table.act(PlayerAction.split);
    table.act(PlayerAction.stand);
    expect(table.activeHand, 1);
    expect(table.tickedHand, 0);
  });

  test('a mistake and its reason are one announcement', () async {
    final (table, _) = await newTable('Tc 5d 6h Ts 2c 9d');
    table.deal();
    expect(table.announcement, table.spoken);
    table.act(PlayerAction.hit);
    expect(table.announcement, startsWith('${table.spoken} Basic strategy '));
    final said = table.announcement;
    table.hint();
    expect(table.announcement, said);
  });

  group('hints do not contradict the count lessons', () {
    // A round of low cards, so that the count is high for [hand].
    Future<TableController> rich(String hand) async {
      final (table, _) = await newTable(
        '',
        settings: const AppSettings(rules: GameRules(decks: 1)),
        options: TableOptions.forPreset(
          TablePreset.followAlong,
          const TableOptions(),
        ),
        shoe: stacked('5c 6d 5s 4d 2c 5h $hand', size: 52),
      );
      table.deal();
      table.act(PlayerAction.stand);
      table.nextRound();
      table.deal();
      expect(table.playCount, greaterThanOrEqualTo(3));
      table.hint();
      return table;
    }

    test('about a play that the count changes', () async {
      final table = await rich('9c Td 7s 8h');
      expect(table.note!.title, 'Hint: stand, by the count');
      expect(table.note!.message, endsWith('Basic strategy alone says hit.'));
    });

    test('about insurance', () async {
      final table = await rich('9c Ah 7s 8h');
      expect(table.phase, RoundPhase.insurance);
      expect(table.note!.title, 'Hint: insure, by the count');
      expect(table.note!.message, contains(table.insuranceThreshold));
    });
  });
}
