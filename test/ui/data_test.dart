import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump.dart';

const _rules = GameRules();
const _surrender = GameRules(lateSurrender: true, hitSoft17: true);

Widget _page(Widget child, {ScrollController? controller}) => Scaffold(
  body: ListView(
    controller: controller,
    padding: const EdgeInsets.all(12),
    children: [child, const SizedBox(height: 1200)],
  ),
);

void main() {
  testWidgets('every cell is labelled and shows the chart code', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final table in ChartTable.values) {
      await pumpScreen(
        tester,
        _page(StrategyGrid(table: table, rules: _surrender)),
      );
      for (final row in chartRows(table)) {
        for (var up = 2; up <= 11; up++) {
          final code = chartCode(table, row, up, _surrender);
          expect(
            find.bySemanticsLabel(
              '${describeCell(table, row, up)}, ${describeCode(code)}',
            ),
            findsOne,
          );
        }
      }
    }
    handle.dispose();
  });

  testWidgets('tapping gives the row and card; marks are spoken', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final got = <(int, int)>[];
    await pumpScreen(
      tester,
      _page(
        StrategyGrid(
          table: ChartTable.hard,
          rules: _rules,
          onTap: (r, u) => got.add((r, u)),
          highlight: (row: 16, up: 10),
          marks: const {
            (row: 12, up: 4): true,
            (row: 13, up: 4): false,
            (row: 16, up: 10): true,
          },
        ),
      ),
      size: const Size(320, 700),
    );
    final cell = find.bySemanticsLabel(
      RegExp('^${RegExp.escape(describeCell(ChartTable.hard, 16, 10))},'),
    );
    await tester.tap(cell);
    expect(got, [(16, 10)]);
    expect(tester.getSemantics(cell), isSemantics(isSelected: true));
    expect(find.bySemanticsLabel(RegExp('you were right')), findsNWidgets(2));
    expect(find.bySemanticsLabel(RegExp('you missed this')), findsOne);
    // Ten columns fit without sideways scrolling.
    expect(tester.getTopRight(cell).dx, lessThanOrEqualTo(308));
    handle.dispose();
  });

  testWidgets('dealer row stays in view while the page scrolls', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await pumpScreen(
      tester,
      _page(
        const StrategyGrid(table: ChartTable.hard, rules: _rules),
        controller: controller,
      ),
      size: const Size(320, 568),
    );
    double dealerAce() => tester.getTopLeft(find.text('A')).dy;
    expect(dealerAce(), greaterThan(20));
    controller.jumpTo(200);
    await tester.pump();
    expect(dealerAce(), inInclusiveRange(0, 32));
    controller.jumpTo(900);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text scrolls sideways with row labels fixed', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      _page(const StrategyGrid(table: ChartTable.pair, rules: _rules)),
      size: const Size(320, 568),
      textScale: 2,
    );
    final label = tester.getTopLeft(find.text('8,8'));
    final two = tester.getTopLeft(find.text('2'));
    await tester.drag(find.text('P').first, const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('8,8')), label);
    expect(tester.getTopLeft(find.text('2')).dx, lessThan(two.dx - 50));
  });

  testWidgets('large text brings the highlighted column into view', (
    tester,
  ) async {
    late StateSetter change;
    var up = 11;
    await pumpScreen(
      tester,
      _page(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return StrategyGrid(
              table: ChartTable.pair,
              rules: _rules,
              highlight: (row: 8, up: up),
            );
          },
        ),
      ),
      size: const Size(320, 568),
      textScale: 2,
    );
    await tester.pump();
    Rect heading(String label) => tester.getRect(find.text(label).first);
    final labels = tester.getRect(find.text('8,8')).right;
    expect(heading('A').right, lessThanOrEqualTo(320));
    change(() => up = 2);
    await tester.pump();
    await tester.pump();
    expect(heading('2').left, greaterThan(labels));
  });

  testWidgets('legend lists only codes in use', (tester) async {
    await pumpScreen(tester, _page(const StrategyLegend(rules: _rules)));
    expect(find.text('Rh'), findsNothing);
    expect(find.text('H'), findsOne);
    await pumpScreen(tester, _page(const StrategyLegend(rules: _surrender)));
    expect(find.text('Rh'), findsOne);
  });

  testWidgets('small charts: labels, empty and single values', (tester) async {
    final handle = tester.ensureSemantics();
    for (final values in <List<double>>[
      [],
      [0.4],
      [0, 1.5, 0.2],
    ]) {
      await pumpScreen(
        tester,
        _page(
          Sparkline(values: values, endLabel: '40%', semanticLabel: 'Trend'),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('Trend'), findsOne);
    }
    await pumpScreen(
      tester,
      _page(
        const BarList(
          bars: [
            (label: 'True \u22121', value: -1, text: '\u22121%'),
            (label: 'Even', value: 0, text: '0'),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('True minus 1, minus 1%'), findsOne);
    await pumpScreen(tester, _page(const BarList(bars: [])));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('dealer row follows a page that a layout moved', (tester) async {
    late StateSetter change;
    var room = 500.0;
    await pumpScreen(
      tester,
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return SingleChildScrollView(
              child: Column(
                children: [
                  const StrategyGrid(table: ChartTable.hard, rules: _rules),
                  SizedBox(height: room),
                ],
              ),
            );
          },
        ),
      ),
      size: const Size(320, 400),
    );
    final page = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    page.jumpTo(page.maxScrollExtent);
    await tester.pump();
    page.jumpTo(300);
    await tester.pump();
    change(() => room = 0);
    await tester.pumpAndSettle();
    expect(page.pixels, lessThan(300));
    final flow = tester.renderObject<RenderFlow>(find.byType(Flow).first);
    expect(flow.debugNeedsPaint, isFalse);
    expect(tester.getTopLeft(find.text('A')).dy, inInclusiveRange(0, 32));
  });

  testWidgets('the pinned dealer row takes its taps and still scrolls', (
    tester,
  ) async {
    final got = <(int, int)>[];
    final page = ScrollController();
    addTearDown(page.dispose);
    await pumpScreen(
      tester,
      _page(
        StrategyGrid(
          table: ChartTable.hard,
          rules: _rules,
          onTap: (r, u) => got.add((r, u)),
        ),
        controller: page,
      ),
      size: const Size(320, 568),
    );
    page.jumpTo(200);
    await tester.pump();
    final header = tester.getRect(find.text('4').first);
    await tester.tapAt(header.center);
    expect(got, isEmpty);
    // Just below it is a square.
    await tester.tapAt(header.center + const Offset(0, 40));
    expect(got.single.$2, 4);
    await tester.dragFrom(header.center, const Offset(0, 100));
    await tester.pump();
    expect(page.offset, lessThan(200));
  });
}
