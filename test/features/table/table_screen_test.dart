import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/features/table/table_screen.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';
import 'table_support.dart';

/// Lets the dealer finish.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 40; i++) {
    await t.pump(const Duration(milliseconds: 350));
  }
}

Future<void> press(WidgetTester t, String label) async {
  final target = find.text(label);
  await t.ensureVisible(target);
  await t.tap(target);
  await settle(t);
}

/// Eights split three times; every hand then draws small cards.
const fourEights =
    '8c 6d 8d Th 8h 8s 2c 2d 3h 2h 3c 2s 3d 4c 2c 3s 2d 2h 4d 5c 2s 3h';

void main() {
  testWidgets('a whole round: bet, hit, stand, result, next hand', (t) async {
    final services = await pumpScreen(
      t,
      TablePage(createShoe: stacked('5c 6d 4h Ts 7c Td 2c 3c 4c 5c')),
    );
    expect(find.text('Bet 10'), findsOneWidget);
    await t.tap(find.byTooltip('Bet one unit more'));
    await t.pump();
    expect(find.text('Bet 20'), findsOneWidget);
    await press(t, 'Deal');
    expect(find.text('Dealer 6'), findsOneWidget);
    expect(find.text('You 9 \u00b7 bet 20'), findsOneWidget);
    expect(find.text('980'), findsOneWidget);

    await press(t, 'Hit'); // 9 against 6 should double
    expect(find.text('Basic strategy says double'), findsOneWidget);
    await press(t, 'Stand');
    expect(find.text('You win 20'), findsOneWidget);
    expect(find.text('The dealer busts with 26.'), findsOneWidget);
    expect(find.text('1,020'), findsOneWidget);
    expect(services.stats.table.rounds, 1);
    expect(services.stats.table.bankroll, 102000);

    await press(t, 'Next hand'); // same bet again
    expect(find.text('You 6 \u00b7 bet 20'), findsOneWidget);
  });

  testWidgets('a double tap acts once', (t) async {
    // After one hit the hand is 11: a second tap must not hit again.
    final services = await pumpScreen(
      t,
      TablePage(createShoe: stacked('2c 6d 4h Ts 5c 2d 3c 4c')),
    );
    await press(t, 'Deal');
    final hit = t.getCenter(find.text('Hit'));
    await t.tapAt(hit);
    await t.pump(const Duration(milliseconds: 80));
    await t.tapAt(hit);
    await settle(t);
    expect(find.textContaining('You 11'), findsOneWidget);

    // The end of the hand puts Next hand under the finger.
    final stand = t.getCenter(find.text('Stand'));
    await t.tapAt(stand);
    while (find.text('Next hand').evaluate().isEmpty) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.tap(find.text('Next hand'));
    await settle(t);
    expect(find.text('Next hand'), findsOneWidget);
    expect(services.stats.table.rounds, 1);
  });

  testWidgets('6:5 says why the bet stays small', (t) async {
    await pumpScreen(
      t,
      TablePage(
        preset: TablePreset.followAlong,
        createShoe: stacked('Tc Td 9h 9s'),
      ),
      settings: const AppSettings(
        rules: GameRules(payout: BlackjackPayout.sixToFive),
      ),
    );
    expect(find.textContaining('Blackjack pays 6:5 here'), findsOneWidget);
    expect(find.textContaining('against you at this count'), findsOneWidget);
  });

  testWidgets('change bet stops at the bet', (t) async {
    await pumpScreen(t, TablePage(createShoe: stacked('Ac 5d Kh 9s')));
    await press(t, 'Deal');
    expect(find.text('You win 15'), findsOneWidget);
    await press(t, 'Change bet');
    expect(find.text('Deal'), findsOneWidget);
    expect(find.text('Dealer'), findsOneWidget);
  });

  testWidgets('cards arrive one by one and a tap shows the rest', (t) async {
    await pumpScreen(
      t,
      TablePage(createShoe: stacked('2c 3d 4h 9s')),
      reduceMotion: false,
    );
    await t.tap(find.text('Deal'));
    await t.pump();
    expect(find.text('You 2 \u00b7 bet 10'), findsOneWidget);
    expect(find.text('Dealer'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 310));
    expect(find.text('Dealer 3'), findsOneWidget);
    // The second half of a double tap on Deal is not meant for the cards.
    await t.tapAt(const Offset(195, 60));
    await t.pump();
    expect(find.text('You 6 \u00b7 bet 10'), findsNothing);
    await t.pump(const Duration(milliseconds: 60));
    await t.tapAt(const Offset(195, 60));
    await t.pump();
    expect(find.text('You 6 \u00b7 bet 10'), findsOneWidget);
    await settle(t);
  });

  testWidgets('dealing waits while the app is hidden', (t) async {
    await pumpScreen(t, TablePage(createShoe: stacked('2c 3d 4h 9s')));
    await t.tap(find.text('Deal'));
    await t.pump();
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(t);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump();
    expect(find.text('You 2 \u00b7 bet 10'), findsOneWidget);
    await settle(t);
    expect(find.text('You 6 \u00b7 bet 10'), findsOneWidget);
  });

  testWidgets('split hands show in a strip and can be looked at after', (
    t,
  ) async {
    await pumpScreen(t, TablePage(createShoe: stacked('8c 6d 8d Th 3h Tc 5c')));
    await press(t, 'Deal');
    await press(t, 'Split');
    expect(find.text('1 \u00b7 playing'), findsOneWidget);
    expect(find.text('2 \u00b7 8'), findsOneWidget);
    expect(find.text('Hand 1: 11 \u00b7 bet 10'), findsOneWidget);
    await press(t, 'Stand');
    expect(find.text('Hand 2: 18 \u00b7 bet 10'), findsOneWidget);
    await press(t, 'Stand');
    expect(find.text('You lose 20'), findsOneWidget);
    expect(find.text('Hand 2: 18 \u00b7 lost 10'), findsOneWidget);
    await press(t, '1 \u00b7 lost 10');
    expect(find.text('Hand 1: 11 \u00b7 lost 10'), findsOneWidget);
  });

  testWidgets('insurance is offered on an ace and settled at once', (t) async {
    await pumpScreen(t, TablePage(createShoe: stacked('Tc Ad 9h Ks')));
    await press(t, 'Deal');
    expect(find.text('Dealer shows an ace. Insurance?'), findsOneWidget);
    expect(find.text('Dealer ace'), findsOneWidget);
    expect(find.text('Worth it at true +3 or higher.'), findsOneWidget);
    await press(t, 'Insure 5');
    expect(find.text('You break even'), findsOneWidget);
    expect(
      find.text('The dealer has blackjack. Insurance won 10.'),
      findsOneWidget,
    );
    expect(find.text('Decline insurance here'), findsOneWidget);
  });

  testWidgets('surrender only appears when the rules allow it', (t) async {
    await pumpScreen(
      t,
      TablePage(createShoe: stacked('Tc Td 6h 9s')),
      settings: const AppSettings(rules: GameRules(lateSurrender: true)),
    );
    await press(t, 'Deal');
    await press(t, 'Surrender');
    expect(find.text('You lose 5'), findsOneWidget);
    expect(find.text('You gave up half the bet.'), findsOneWidget);
  });

  testWidgets('count check asks for both counts, then deals on', (t) async {
    final services = await pumpScreen(
      t,
      TablePage(createShoe: stacked('Ac 5d Kh 9s')),
      settings: const AppSettings(
        table: TableOptions(countDisplay: CountDisplay.hidden, checkEvery: 1),
      ),
    );
    await press(t, 'Deal'); // running -1, true -1
    await press(t, 'Next hand');
    expect(find.text('What is the running count?'), findsOneWidget);
    await t.tap(find.byTooltip('Running count, one less'));
    await t.pump();
    await press(t, 'Submit');
    expect(find.text('\u22121 is right.'), findsOneWidget);
    await press(t, 'Now the true count');
    await press(t, '?'); // 0 instead of -1
    await press(t, 'Submit');
    expect(find.text('Close'), findsOneWidget);
    expect(find.textContaining('It is \u22121. You said 0.'), findsOneWidget);
    await press(t, 'Continue');
    expect(services.stats.table.checks, 1);
    expect(services.stats.table.checksClose, 1);
    expect(find.text('Hit'), findsOneWidget);
  });

  testWidgets('a skipped check is not recorded', (t) async {
    final services = await pumpScreen(
      t,
      TablePage(createShoe: stacked('Ac 5d Kh 9s')),
      settings: const AppSettings(table: TableOptions(checkEvery: 1)),
    );
    await press(t, 'Deal');
    await press(t, 'Change bet');
    await press(t, 'Skip');
    expect(services.stats.table.checks, 0);
    expect(find.text('Deal'), findsOneWidget);
  });

  testWidgets('a shuffle shows the summary and stops at the bet', (t) async {
    await pumpScreen(
      t,
      TablePage(createShoe: stacked('5c 6d 6h Ts 2c Td', penetration: 0.01)),
    );
    await press(t, 'Deal');
    await press(t, 'Hit');
    await press(t, 'Stand');
    expect(
      find.text('The cut card is out. The shoe is shuffled next.'),
      findsOneWidget,
    );
    await press(t, 'Next hand');
    expect(find.text('Shoe summary'), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('11 against 6: double, not hit'), findsOneWidget);
    await press(t, 'Back to the table');
    expect(
      find.text('Shuffling. The count starts again at 0.'),
      findsOneWidget,
    );
    expect(find.text('Deal'), findsOneWidget);
  });

  testWidgets('the summary opens the suggested drill', (t) async {
    await pumpScreen(
      t,
      TablePage(createShoe: stacked('5c 6d 6h Ts 2c Td', penetration: 0.01)),
    );
    await press(t, 'Deal');
    await press(t, 'Hit');
    await press(t, 'Stand');
    await press(t, 'Next hand');
    await press(t, 'Practise basic strategy');
    expect(find.text('route:${AppRoutes.drill}'), findsOneWidget);
  });

  testWidgets('out of chips: reset and play on', (t) async {
    final store = MemoryKeyValueStore();
    final before = await AppServices.load(store);
    before.stats.addRound(hands: 0, decisions: 0, correct: 0, net: -99000);
    await before.stats.retrySave();
    final services = await pumpScreen(
      t,
      TablePage(createShoe: stacked('Tc Td 9h Ts')),
      store: store,
    );
    expect(find.text('10'), findsOneWidget);
    await press(t, 'Deal');
    await press(t, 'Stand');
    expect(find.text('You lose 10'), findsOneWidget);
    expect(find.text('You are out of practice chips.'), findsOneWidget);
    expect(find.text('Next hand'), findsNothing);
    await press(t, 'Reset to 1,000');
    expect(services.stats.table.bankroll, startingBankroll);
    expect(find.text('1,000'), findsOneWidget);
    await press(t, 'Deal');
    expect(find.text('Hit'), findsOneWidget);
  });

  testWidgets('a hidden count is nowhere in the semantics', (t) async {
    final semantics = t.ensureSemantics();
    await pumpScreen(
      t,
      TablePage(createShoe: stacked('2c 3d 4h 9s 5c')),
      settings: const AppSettings(
        table: TableOptions(
          countDisplay: CountDisplay.hidden,
          betAdvice: BetAdviceMode.after,
        ),
      ),
    );
    await press(t, 'Deal'); // running +3
    expect(find.text('Good bet'), findsOneWidget);
    await t.tap(find.byTooltip('Dismiss'));
    await t.pump();
    expect(find.bySemanticsLabel('Running count, hidden'), findsOneWidget);
    final said = <String>[];
    void walk(SemanticsNode node) {
      said.addAll([node.label, node.value, node.hint, node.tooltip]);
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    walk(t.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
    for (final leak in ['plus', 'minus', '+', '\u2212', 'True count']) {
      expect(said.where((s) => s.contains(leak)), isEmpty, reason: leak);
    }
    semantics.dispose();
  });

  testWidgets('peek shows the count on tap or while held', (t) async {
    await pumpScreen(
      t,
      TablePage(createShoe: stacked('2c 3d 4h 9s')),
      settings: const AppSettings(
        table: TableOptions(countDisplay: CountDisplay.peek),
      ),
    );
    await press(t, 'Deal');
    expect(find.text('+3'), findsNothing);
    final eye = find.byIcon(Icons.visibility_off_outlined).last;
    await t.tap(eye);
    await t.pump();
    expect(find.text('+3'), findsOneWidget);
    await t.tap(find.byIcon(Icons.visibility_outlined));
    await t.pump();
    expect(find.text('+3'), findsNothing);
    final hold = await t.startGesture(t.getCenter(eye));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('+3'), findsOneWidget);
    await hold.up();
    await t.pump();
    expect(find.text('+3'), findsNothing);

    // The system can take the finger away, for instance for a call.
    final lost = await t.startGesture(t.getCenter(eye));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('+3'), findsOneWidget);
    await lost.cancel();
    await t.pump();
    expect(find.text('+3'), findsNothing);

    // A sheet over the table ends a peek as well.
    await t.tap(eye);
    await t.pump();
    expect(find.text('+3'), findsOneWidget);
    await t.tap(find.byTooltip('Table options'));
    await t.pumpAndSettle();
    expect(find.text('+3'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('leaving in the middle of a hand asks first', (t) async {
    final services = await pumpScreen(
      t,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TablePage(createShoe: stacked('Tc 6d 6h 9s')),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await press(t, 'open');
    await press(t, 'Deal');
    await t.tap(find.byTooltip('Leave table'));
    await settle(t);
    expect(find.text('Leave this hand?'), findsOneWidget);
    await press(t, 'Keep playing');
    expect(find.text('Hit'), findsOneWidget);
    await t.tap(find.byTooltip('Leave table'));
    await settle(t);
    await press(t, 'Leave table');
    expect(find.text('open'), findsOneWidget);
    expect(services.stats.table.rounds, 0);
    expect(services.stats.table.bankroll, startingBankroll);
  });

  testWidgets('options: own setup is saved, a stage keeps only the speed', (
    t,
  ) async {
    for (final (preset, saved) in [
      (TablePreset.custom, CoachMode.off),
      (TablePreset.bet, CoachMode.rightAway),
    ]) {
      final services = await pumpScreen(
        t,
        TablePage(key: ValueKey(preset), preset: preset),
      );
      await t.tap(find.byTooltip('Table options'));
      await settle(t);
      await press(t, 'Fast');
      final coach = find.descendant(
        of: find.ancestor(
          of: find.text('After the hand'),
          matching: find.byType(Wrap),
        ),
        matching: find.text('Off'),
      );
      await t.ensureVisible(coach);
      await t.tap(coach);
      await settle(t);
      expect(services.settings.value.table.dealSpeed, 1.5);
      expect(services.settings.value.table.coach, saved);
      await t.ensureVisible(find.byTooltip('Close'));
      await t.tap(find.byTooltip('Close'));
      await settle(t);
      expect(find.text('Table options'), findsNothing);
      expect(find.byTooltip('Hint'), findsNothing); // the coach is off
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('few decks: the options say the chart is multi-deck', (t) async {
    for (final decks in [2, 6]) {
      await pumpScreen(
        t,
        const TablePage(),
        settings: AppSettings(rules: GameRules(decks: decks)),
      );
      await t.tap(find.byTooltip('Table options'));
      await settle(t);
      expect(
        find.textContaining('multi-deck chart'),
        decks == 2 ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('keys play a hand', (t) async {
    await pumpScreen(t, TablePage(createShoe: stacked('Tc 6d 6h Ts 9c')));
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(find.text('You 16 \u00b7 bet 10'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.keyS);
    await settle(t);
    expect(find.text('You lose 10'), findsNothing);
    expect(find.text('You win 10'), findsOneWidget);
  });

  testWidgets('with a screen reader the cards are all there at once', (
    t,
  ) async {
    await pumpScreen(
      t,
      TablePage(createShoe: stacked('Tc 6d 6h Ts')),
      screenReader: true,
    );
    await t.tap(find.text('Deal'));
    await t.pump();
    expect(find.text('You 16 \u00b7 bet 10'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Your hand, 10 of clubs, 6 of hearts, hard 16'),
      findsOneWidget,
    );
  });

  testWidgets('targets are labelled and large enough', (t) async {
    final semantics = t.ensureSemantics();
    await pumpScreen(t, TablePage(createShoe: stacked('8c 6d 8d Th')));
    for (final step in ['Deal', 'Split', 'Stand', 'Stand']) {
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await press(t, step);
    }
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  testLayouts(
    'bet and options',
    TableScreen.new,
    after: (t) async {
      await t.tap(find.byTooltip('Table options'));
      await settle(t);
      expect(find.text('Table options'), findsOneWidget);
    },
  );

  testLayouts(
    'four split hands of many cards',
    () => TablePage(createShoe: stacked(fourEights)),
    settings: const AppSettings(rules: GameRules(lateSurrender: true)),
    after: (t) async {
      await press(t, 'Deal');
      await press(t, 'Split');
      await press(t, 'Split');
      await press(t, 'Split');
      for (var i = 0; i < 40 && !t.any(find.text('Next hand')); i++) {
        expect(find.byType(ActionPad), findsOneWidget);
        await press(t, 'Hit');
        expect(t.takeException(), isNull);
      }
      expect(find.text('Next hand'), findsOneWidget);
      await press(t, 'Next hand');
    },
  );

  testLayouts(
    'count check',
    () => TablePage(createShoe: stacked('Ac 5d Kh 9s')),
    settings: const AppSettings(table: TableOptions(checkEvery: 1)),
    after: (t) async {
      await press(t, 'Deal');
      await press(t, 'Next hand');
      await press(t, '?');
      await press(t, 'Submit');
      await press(t, 'Now the true count');
      await press(t, '?');
      await press(t, 'Submit');
      await press(t, 'Continue');
    },
  );

  testWidgets('the count stays on screen beside a coach note', (t) async {
    await pumpScreen(
      t,
      TablePage(
        preset: TablePreset.followAlong,
        createShoe: stacked('Th 6d 5s 7c 5d 6c'),
      ),
      size: const Size(320, 568),
    );
    await press(t, 'Deal');
    await press(t, 'Hit');
    expect(find.text('Basic strategy says stand'), findsOneWidget);
    expect(find.byType(CountRail).hitTestable(), findsOneWidget);
  });

  testWidgets('a guided stage follows the shared options', (t) async {
    final services = await pumpScreen(
      t,
      TablePage(preset: TablePreset.followAlong, createShoe: stacked('')),
    );
    expect(find.text('6 decks left'), findsOneWidget);
    services.settings.update(
      (s) => s.copyWith(
        table: s.table.copyWith(dealSpeed: 2, trayInsteadOfNumber: true),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('6 decks left'), findsNothing);
    expect(services.settings.value.table.dealSpeed, 2);
  });

  testWidgets('every play has its key', (t) async {
    const rules = AppSettings(rules: GameRules(lateSurrender: true));
    for (final (key, cards, shown) in [
      (LogicalKeyboardKey.keyH, '2c 6d 3h Ts 4c', 'You 9 \u00b7 bet 10'),
      (LogicalKeyboardKey.keyD, '6c 6d 5h Ts 9c', 'You 20 \u00b7 bet 20'),
      (LogicalKeyboardKey.keyP, '8c 6d 8d Ts 2c', 'Hand 1: 10 \u00b7 bet 10'),
      (LogicalKeyboardKey.keyR, 'Tc Td 6h 9s', 'You lose 5'),
    ]) {
      await pumpScreen(
        t,
        TablePage(createShoe: stacked(cards)),
        settings: rules,
      );
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);
      await t.sendKeyEvent(key);
      await settle(t);
      expect(find.text(shown), findsOneWidget, reason: key.keyLabel);
    }
  });

  testWidgets('Enter goes on to the next hand', (t) async {
    final services = await pumpScreen(
      t,
      TablePage(createShoe: stacked('Tc Td 9h 7s 2c 6d 3h Ts')),
    );
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    await t.sendKeyEvent(LogicalKeyboardKey.keyS);
    await settle(t);
    expect(find.text('You win 10'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(find.text('You 5 \u00b7 bet 10'), findsOneWidget);
    expect(services.stats.table.rounds, 1);
  });

  group('table options', () {
    Future<void> choose(WidgetTester t, String label) async {
      await t.tap(find.byTooltip('Table options'));
      await settle(t);
      await press(t, label);
    }

    /// Stands on 16 against 10, which is a mistake.
    Future<void> play(WidgetTester t) async {
      await pumpScreen(t, TablePage(createShoe: stacked('Tc Td 6h 9s')));
      await press(t, 'Deal');
      await press(t, 'Stand');
    }

    CountRail rail(WidgetTester t) => t.widget(find.byType(CountRail));

    testWidgets('a new shoe starts the count again and sums up the last', (
      t,
    ) async {
      await play(t);
      expect(rail(t).value, -1);
      await choose(t, 'Start a new shoe');
      expect(find.text('Shoe summary'), findsOneWidget);
      expect(find.text('16 against 10: hit, not stand'), findsOneWidget);
      await press(t, 'Back to the table');
      expect(rail(t).value, 0);
      expect(find.text('Deal'), findsOneWidget);
      expect(find.text('6 decks left'), findsOneWidget);
      expect(find.textContaining('Shuffling.'), findsOneWidget);

      await choose(t, 'This shoe so far');
      expect(find.text('No hands from this shoe yet.'), findsOneWidget);
      await press(t, 'Back to the table');
      await choose(t, 'Last shoe');
      expect(find.text('16 against 10: hit, not stand'), findsOneWidget);
    });

    testWidgets('this shoe so far shows the shoe in play', (t) async {
      await play(t);
      await choose(t, 'This shoe so far');
      expect(find.text('Shoe summary'), findsNothing);
      expect(find.text('16 against 10: hit, not stand'), findsOneWidget);
      await press(t, 'Back to the table');
      expect(rail(t).value, -1, reason: 'the shoe goes on');
    });

    testWidgets('change rules opens the settings', (t) async {
      await pumpScreen(t, const TablePage());
      await choose(t, 'Change rules');
      expect(find.text('route:/settings'), findsOneWidget);
    });
  });
}
