import 'dart:convert';

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/features/settings/settings_screen.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';

void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String title, String label) async {
    await tap(tester, find.widgetWithText(ListTile, title));
    await tap(
      tester,
      find.descendant(of: find.byType(BottomSheet), matching: find.text(label)),
    );
    expect(find.byType(BottomSheet), findsNothing);
  }

  testWidgets('every choice and switch is stored', (tester) async {
    final store = MemoryKeyValueStore();
    final services = await pumpScreen(
      tester,
      const SettingsScreen(),
      store: store,
    );
    await choose(tester, 'Counting system', 'KO');
    await choose(tester, 'True count rounding', 'Drop the decimals');
    await choose(tester, 'Decks left', 'Exact card count');
    await choose(tester, 'Decks', '8 decks');
    await choose(tester, 'Cards dealt before a shuffle', '85% of the shoe');
    await choose(tester, 'Blackjack pays', '6:5');
    await choose(tester, 'Coach feedback', 'After the hand');
    await choose(tester, 'Dealing speed', 'Fast');
    await choose(tester, 'Theme', 'Dark');
    for (final title in [
      'Dealer hits soft 17',
      'Double after split',
      'Late surrender',
      'Four-colour suits',
      'Reduce motion',
      'Vibration',
    ]) {
      await tap(tester, find.widgetWithText(SwitchListTile, title));
    }
    expect(find.textContaining('about 1.4% more'), findsOneWidget);

    await services.settings.retrySave();
    final s = (await AppServices.load(store)).settings.value;
    expect(s.system, CountingSystem.ko);
    expect(s.rounding, TrueCountRounding.truncate);
    expect(s.estimate, DeckEstimate.exact);
    expect(
      s.rules,
      const GameRules(
        decks: 8,
        penetration: 0.85,
        payout: BlackjackPayout.sixToFive,
        hitSoft17: true,
        doubleAfterSplit: false,
        lateSurrender: true,
      ),
    );
    expect(s.table.coach, CoachMode.afterHand);
    expect(s.table.dealSpeed, 1.5);
    expect(s.theme, AppThemeMode.dark);
    expect((s.fourColourSuits, s.reduceMotion, s.haptics), (true, true, false));
  });

  testWidgets('two decks cap the penetration at 75%', (tester) async {
    final services = await pumpScreen(
      tester,
      const SettingsScreen(),
      settings: const AppSettings(rules: GameRules(penetration: 0.85)),
    );
    await choose(tester, 'Decks', '2 decks');
    expect(services.settings.value.rules.penetration, 0.75);
    await tap(
      tester,
      find.widgetWithText(ListTile, 'Cards dealt before a shuffle'),
    );
    expect(find.text('80% of the shoe'), findsNothing);
    expect(find.textContaining('75% is the most'), findsOneWidget);
  });

  testWidgets('choosing the current value closes and changes nothing', (
    tester,
  ) async {
    final services = await pumpScreen(tester, const SettingsScreen());
    final before = services.settings.value;
    await choose(tester, 'Counting system', 'Hi-Lo');
    expect(services.settings.value, same(before));
  });

  group('resets', () {
    late AppServices services;
    late MemoryKeyValueStore store;

    Future<void> open(WidgetTester tester) async {
      store = MemoryKeyValueStore();
      services = await pumpScreen(tester, const SettingsScreen(), store: store);
      services.settings.update(
        (s) => s.copyWith(onboarded: true, haptics: false),
      );
      services.progress.setStep('a', 'a.one');
      services.stats
        ..addRound(hands: 1, decisions: 2, correct: 2, bankroll: 5000)
        ..addDrill(
          DrillResult(
            id: DrillId.cardFlash,
            variant: 'hiLo',
            level: 1,
            correct: 30,
            attempts: 30,
            bestStreak: 30,
            elapsed: const Duration(seconds: 60),
            completed: true,
            qualified: true,
            at: DateTime(2026),
          ),
        );
      await tester.pumpAndSettle();
    }

    Future<void> reset(WidgetTester tester, String title) async {
      await tap(tester, find.widgetWithText(ListTile, title));
      await tap(tester, find.widgetWithText(FilledButton, 'Reset'));
    }

    (bool lessons, bool drills, Cents chips) state() => (
      services.progress.of('a').stepId != null,
      services.stats.history().isNotEmpty,
      services.stats.table.bankroll,
    );

    testWidgets('cancel keeps everything', (tester) async {
      await open(tester);
      await tap(tester, find.widgetWithText(ListTile, 'Reset everything'));
      await tap(tester, find.text('Cancel'));
      expect(state(), (true, true, 5000));
    });

    testWidgets('chips only', (tester) async {
      await open(tester);
      await reset(tester, 'Reset practice chips');
      expect(state(), (true, true, startingBankroll));
      expect(services.stats.table.hands, 1);
      expect(find.text('Practice chips reset.'), findsOneWidget);
    });

    testWidgets('chips that could not be stored are not called reset', (
      tester,
    ) async {
      await open(tester);
      store.failWrites = true;
      await reset(tester, 'Reset practice chips');
      expect(find.text('Practice chips reset.'), findsNothing);
      expect(find.textContaining('could not be saved'), findsOneWidget);
    });

    testWidgets('lessons only', (tester) async {
      await open(tester);
      await reset(tester, 'Reset lessons');
      expect(state(), (false, true, 5000));
    });

    testWidgets('statistics only', (tester) async {
      await open(tester);
      await reset(tester, 'Reset statistics');
      expect(state(), (true, false, startingBankroll));
      expect(services.settings.value.haptics, isFalse);
    });

    testWidgets('everything, without a second introduction', (tester) async {
      await open(tester);
      await reset(tester, 'Reset everything');
      expect(state(), (false, false, startingBankroll));
      expect(services.settings.value.haptics, isTrue);
      expect(services.settings.value.onboarded, isTrue);
      final saved = jsonDecode(store.values['ace_count.settings']!) as Map;
      expect((saved['data'] as Map)['onboarded'], isTrue);
    });

    testWidgets('says so when the reset could not be stored', (tester) async {
      await open(tester);
      store.failWrites = true;
      await reset(tester, 'Reset lessons');
      expect(find.textContaining('could not be saved'), findsOneWidget);
    });
  });

  testWidgets('links to about', (tester) async {
    await pumpScreen(tester, const SettingsScreen());
    await tap(tester, find.widgetWithText(ListTile, 'About Ace Count'));
    expect(find.text('route:/about'), findsOneWidget);
  });

  testWidgets('labelled tap targets', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(
      tester,
      const SettingsScreen(),
      size: const Size(390, 4000),
    );
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testLayouts(
    'settings',
    () => const SettingsScreen(),
    after: (tester) async {
      await tap(tester, find.widgetWithText(ListTile, 'Counting system'));
      expect(find.byType(RadioListTile<CountingSystem>), findsNWidgets(5));
      await tap(tester, find.byTooltip('Close'));
      await tester.ensureVisible(find.text('Privacy'));
      await tester.pumpAndSettle();
    },
  );
}
