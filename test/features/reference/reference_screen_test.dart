import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/features/reference/cell_answer.dart';
import 'package:ace_count/features/reference/reference_screen.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';

Widget at(ReferenceTab tab, {String? cell, String? term}) => ReferenceScreen(
  args: ReferenceArgs(tab: tab, cell: cell, term: term),
);

Future<void> press(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Taps one visible chart cell by its spoken name.
Future<void> pressCell(WidgetTester tester, String label) =>
    press(tester, find.bySemanticsLabel(RegExp('^$label')));

void main() {
  group('strategy', () {
    testWidgets('chart follows H17', (tester) async {
      final semantics = tester.ensureSemantics();
      final services = await pumpScreen(tester, const ReferenceScreen());
      expect(find.bySemanticsLabel('Hard 11 against ace, hit'), findsOneWidget);
      expect(
        find.text('6 decks, S17, double after split, no surrender'),
        findsOneWidget,
      );
      services.settings.update(
        (s) => s.copyWith(rules: s.rules.copyWith(hitSoft17: true)),
      );
      await tester.pump();
      expect(
        find.bySemanticsLabel('Hard 11 against ace, double, otherwise hit'),
        findsOneWidget,
      );
      expect(find.text('H17: the dealer hits soft 17.'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('chart follows surrender and DAS', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(
        tester,
        const ReferenceScreen(),
        settings: const AppSettings(
          rules: GameRules(
            decks: 2,
            lateSurrender: true,
            doubleAfterSplit: false,
          ),
        ),
      );
      expect(
        find.bySemanticsLabel('Hard 16 against 10, surrender, otherwise hit'),
        findsOneWidget,
      );
      expect(
        find.text('Multi-deck chart. Small differences apply.'),
        findsOneWidget,
      );
      await press(tester, find.text('Pairs'));
      expect(
        find.bySemanticsLabel('Pair of 2s against 2, hit'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('a cell opens its answer, reason and index play', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, const ReferenceScreen());
      await pressCell(tester, 'Hard 15 against 10');
      expect(find.text('Hard 15 against 10'), findsOneWidget);
      expect(find.text('Hit.'), findsOneWidget);
      expect(
        find.text('Stand at true +4 or higher. Below that, hit.'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('follows the rules of the drill that opened it', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const ReferenceScreen(
          args: ReferenceArgs(
            cell: 'h15v9',
            rules: GameRules(lateSurrender: true),
          ),
        ),
      );
      expect(
        find.text(
          'For this drill: 6 decks, S17, double after split, late surrender',
        ),
        findsOneWidget,
      );
      expect(find.text('Change'), findsNothing);
      await press(tester, find.text('Hard 15 against 9: hit'));
      expect(
        find.text('Surrender at true +2 or higher. Below that, hit.'),
        findsOneWidget,
      );
      await press(tester, find.byTooltip('Close'));
      await press(tester, find.text('Look up a hand'));
      expect(find.textContaining('Surrender at true +2'), findsOneWidget);
    });

    testWidgets('looks up a hand without the grid', (tester) async {
      await pumpScreen(tester, const ReferenceScreen());
      await press(tester, find.text('Look up a hand'));
      await press(tester, find.byKey(const Key('lookup-hand')));
      await tester.scrollUntilVisible(
        find.text('Pair of 8s'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await press(tester, find.text('Pair of 8s').last);
      await press(tester, find.byKey(const Key('lookup-dealer')));
      await press(tester, find.text('Ace').last);
      expect(find.text('Split.'), findsWidgets);
      final answer = tester.widget<CellAnswer>(find.byType(CellAnswer));
      expect(answer.cell, (table: ChartTable.pair, row: 8, up: 11));
    });

    testWidgets('the pinned dealer row opens no hand', (tester) async {
      await pumpScreen(
        tester,
        const ReferenceScreen(),
        size: const Size(320, 568),
      );
      await tester.drag(find.byType(StrategyGrid), const Offset(0, -300));
      await tester.pumpAndSettle();
      final four = find
          .descendant(of: find.byType(StrategyGrid), matching: find.text('4'))
          .first;
      await tester.tap(four);
      await tester.pumpAndSettle();
      expect(find.byType(CellAnswer), findsNothing);
    });

    testWidgets('opens on the requested cell', (tester) async {
      await pumpScreen(tester, at(ReferenceTab.strategy, cell: 's18v11'));
      final grid = tester.widget<StrategyGrid>(find.byType(StrategyGrid));
      expect(grid.table, ChartTable.soft);
      expect(grid.highlight, (row: 18, up: 11));
      expect(find.text('Soft 18 against ace: hit'), findsOneWidget);
    });

    testWidgets('wide windows show all three charts', (tester) async {
      await pumpScreen(
        tester,
        const ReferenceScreen(),
        size: const Size(1180, 820),
      );
      expect(find.byType(StrategyGrid), findsNWidgets(3));
      expect(find.byType(TabBar), findsNothing);
      await press(tester, find.text('Glossary'));
      expect(find.text('Search terms'), findsOneWidget);
    });

    testWidgets('fits ten columns at 320 without scrolling', (tester) async {
      await pumpScreen(
        tester,
        const ReferenceScreen(),
        size: const Size(320, 568),
      );
      final sideways = tester
          .stateList<ScrollableState>(
            find.descendant(
              of: find.byType(StrategyGrid),
              matching: find.byType(Scrollable),
            ),
          )
          .where((s) => s.axisDirection == AxisDirection.right);
      expect(sideways, hasLength(1));
      expect(sideways.single.position.maxScrollExtent, 0);
    });

    testWidgets('Change opens settings', (tester) async {
      await pumpScreen(tester, const ReferenceScreen());
      await press(tester, find.text('Change'));
      expect(find.text('route:/settings'), findsOneWidget);
    });

    test('parseCell rejects what the chart does not have', () {
      expect(parseCell('p11v2'), (table: ChartTable.pair, row: 11, up: 2));
      for (final bad in [null, '', 'h4v2', 's12v6', 'h16v12', 'x16v10']) {
        expect(parseCell(bad), isNull, reason: '$bad');
      }
    });

    test('example hands match their row', () {
      for (final table in ChartTable.values) {
        for (final row in chartRows(table)) {
          final hand = exampleHand(table, row);
          expect(hand.isPair, table == ChartTable.pair, reason: '$table $row');
          if (table != ChartTable.pair) {
            expect(hand.total, row);
            expect(hand.isSoft, table == ChartTable.soft);
          } else {
            expect(hand.pairValue, row);
          }
        }
      }
    });

    test('index plays respect splits, pairs, surrender and H17', () {
      const base = GameRules();
      const ls = GameRules(lateSurrender: true);
      List<String> plays(String key, GameRules rules) =>
          cellDeviations(parseCell(key)!, rules);
      expect(plays('p8v10', base), isEmpty);
      expect(plays('s18v2', base), isEmpty);
      expect(plays('p10v5', base).single, startsWith('Split at true +5'));
      expect(plays('p5v5', base), isEmpty);
      expect(plays('p7v10', base), isEmpty);
      expect(plays('p7v10', ls).single, startsWith('Surrender at true +3'));
      expect(plays('h15v10', ls), hasLength(2));
      expect(
        plays('h16v9', ls).single,
        startsWith('If you cannot surrender: Stand at true +5'),
      );
      expect(plays('h11v11', base).single, startsWith('Double at true +1'));
      expect(
        plays('h11v11', const GameRules(hitSoft17: true)).single,
        startsWith('Double at true \u22121'),
      );
    });
  });

  testWidgets('systems mark the current one and speak their tags', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(
      tester,
      at(ReferenceTab.systems),
      settings: const AppSettings(system: CountingSystem.ko),
    );
    expect(find.text('You are using KO'), findsOneWidget);
    expect(find.text('In use'), findsOneWidget);
    for (final s in CountingSystem.values) {
      expect(find.text(s.label), findsOneWidget);
    }
    expect(
      find.bySemanticsLabel('2 to 7: plus 1. 8, 9: zero. 10 to A: minus 1'),
      findsOneWidget,
    );
    expect(find.text('\u221220'), findsOneWidget);
    semantics.dispose();
  });

  group('deviations', () {
    testWidgets('lists all 22 and filters them', (tester) async {
      await pumpScreen(tester, at(ReferenceTab.deviations));
      expect(find.textContaining('Basic: '), findsNWidgets(22));
      await press(tester, find.widgetWithText(ChoiceChip, 'Insurance'));
      expect(find.textContaining('Basic: '), findsOneWidget);
      expect(find.textContaining('Take it at true +3'), findsOneWidget);
      await press(tester, find.widgetWithText(ChoiceChip, 'Split'));
      expect(find.textContaining('Basic: stand'), findsNWidgets(2));
      await press(tester, find.widgetWithText(ChoiceChip, 'Surrender'));
      expect(find.textContaining('Basic: '), findsNWidgets(4));
      expect(find.textContaining('do not offer surrender'), findsOneWidget);
    });

    testWidgets('indices follow H17', (tester) async {
      await pumpScreen(
        tester,
        at(ReferenceTab.deviations),
        settings: const AppSettings(
          rules: GameRules(hitSoft17: true),
          system: CountingSystem.zen,
        ),
      );
      expect(
        find.text('Double at true \u22121 or higher. Below that, hit.'),
        findsOneWidget,
      );
      expect(
        find.text('Stand at true \u22123 or higher. Below that, hit.'),
        findsOneWidget,
      );
      expect(find.text('Basic: hit. S17: +4, H17: +3'), findsOneWidget);
      expect(find.textContaining('You are using Zen'), findsOneWidget);
    });
  });

  group('glossary', () {
    testWidgets('searches, expands and says when nothing matches', (
      tester,
    ) async {
      await pumpScreen(tester, at(ReferenceTab.glossary));
      await tester.enterText(find.byType(TextField), 'hole');
      await tester.pumpAndSettle();
      expect(find.text('Upcard'), findsNothing);
      await press(tester, find.text('Hole card'));
      expect(find.textContaining('face-down card'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pumpAndSettle();
      expect(find.text("No term matches 'xyz'."), findsOneWidget);
      await press(tester, find.byTooltip('Clear search'));
      expect(find.text('Balanced count'), findsOneWidget);
    });

    testWidgets('opens the requested term in view', (tester) async {
      await pumpScreen(tester, at(ReferenceTab.glossary, term: 'variance'));
      await tester.pumpAndSettle();
      expect(find.textContaining('How widely results').hitTestable(), findsOne);
    });
  });

  testWidgets('a page keeps its state between tabs', (tester) async {
    await pumpScreen(tester, const ReferenceScreen());
    await press(tester, find.text('Soft'));
    await press(tester, find.text('Glossary'));
    await press(tester, find.text('Strategy'));
    expect(
      tester.widget<StrategyGrid>(find.byType(StrategyGrid)).table,
      ChartTable.soft,
    );
  });

  for (final tab in ReferenceTab.values) {
    testWidgets('${tab.name} meets the accessibility guidelines', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, at(tab));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      // Chart cells are smaller on purpose; the lookup is the large way in.
      if (tab != ReferenceTab.strategy) {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      }
      semantics.dispose();
    });
    testLayouts(tab.name, () => at(tab));
  }
  testLayouts(
    'lookup',
    () => const ReferenceScreen(),
    after: (tester) async {
      await press(tester, find.text('Look up a hand'));
      expect(find.byType(CellAnswer), findsOneWidget);
    },
  );
}
