import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'computed_strategy.dart';

const _h = PlayerAction.hit;
const _s = PlayerAction.stand;
const _d = PlayerAction.doubleDown;
const _p = PlayerAction.split;
const _r = PlayerAction.surrender;

final allRules = [
  for (final h17 in [false, true])
    for (final das in [true, false])
      for (final ls in [false, true])
        GameRules(hitSoft17: h17, doubleAfterSplit: das, lateSurrender: ls),
];

/// Every set of legal plays the table can offer: hit and stand, plus any mix.
final allLegal = [
  for (final d in [false, true])
    for (final p in [false, true])
      for (final r in [false, true]) {_h, _s, if (d) _d, if (p) _p, if (r) _r},
];

HandKey hard(int total, [int? pair]) => (total: total, soft: false, pair: pair);
HandKey soft(int total, [int? pair]) => (total: total, soft: true, pair: pair);
HandKey keyFor(ChartTable table, int row) => switch (table) {
  ChartTable.hard => hard(row),
  ChartTable.soft => soft(row),
  ChartTable.pair => row == 11 ? soft(12, 11) : hard(row * 2, row),
};

void main() {
  test('every cell matches the calculated chart for all 8 rule sets', () {
    expect(
      computedCharts.keys,
      unorderedEquals(allRules.map((r) => r.statKey)),
    );
    var cells = 0;
    for (final rules in allRules) {
      final chart = computedCharts[rules.statKey]!;
      for (final table in ChartTable.values) {
        for (final row in chartRows(table)) {
          final codes = chart['${table.name[0]}$row']!.split(' ');
          for (var up = 2; up <= 11; up++) {
            expect(
              chartCode(table, row, up, rules),
              codes[up - 2],
              reason: '${rules.statKey} ${describeCell(table, row, up)}',
            );
            cells++;
          }
        }
      }
    }
    expect(cells, 8 * 32 * 10);
  });

  test('basicAction plays what the chart shows, with every fallback', () {
    for (final rules in allRules) {
      for (final table in ChartTable.values) {
        for (final row in chartRows(table)) {
          for (var up = 2; up <= 11; up++) {
            final code = chartCode(table, row, up, rules);
            for (final legal in allLegal) {
              if (table == ChartTable.pair && !legal.contains(_p)) continue;
              if (legal.contains(_r) && !rules.lateSurrender) continue;
              final want = switch (code) {
                'H' => _h,
                'S' => _s,
                'D' => legal.contains(_d) ? _d : _h,
                'Ds' => legal.contains(_d) ? _d : _s,
                'P' => _p,
                'Rh' => legal.contains(_r) ? _r : _h,
                'Rs' => legal.contains(_r) ? _r : _s,
                _ => legal.contains(_r) ? _r : _p,
              };
              expect(
                basicAction(keyFor(table, row), up, legal, rules),
                want,
                reason: '${rules.statKey} $code $table $row v $up $legal',
              );
            }
          }
        }
      }
    }
  });

  test('a pair that cannot be split plays its total', () {
    for (final rules in allRules) {
      for (var pair = 2; pair <= 10; pair++) {
        for (var up = 2; up <= 11; up++) {
          for (final legal in allLegal.where((l) => !l.contains(_p))) {
            expect(
              basicAction(hard(pair * 2, pair), up, legal, rules),
              basicAction(hard(pair * 2), up, legal, rules),
            );
          }
        }
      }
    }
    // Two aces: 12 that cannot bust. Worth a double only against 6.
    const rules = GameRules();
    for (var up = 2; up <= 11; up++) {
      expect(basicAction(soft(12, 11), up, {_h, _s}, rules), _h);
      expect(
        basicAction(soft(12, 11), up, {_h, _s, _d}, rules),
        up == 6 ? _d : _h,
      );
    }
  });

  test('the play is always legal, for every total', () {
    for (final rules in allRules) {
      for (final legal in [
        ...allLegal,
        {_s},
      ]) {
        for (var up = 2; up <= 11; up++) {
          for (var total = 4; total <= 21; total++) {
            expect(legal, contains(basicAction(hard(total), up, legal, rules)));
          }
          for (var total = 12; total <= 21; total++) {
            expect(legal, contains(basicAction(soft(total), up, legal, rules)));
          }
        }
      }
    }
  });

  test('H17 changes exactly six cells', () {
    Set<String> differences({required bool ls, required bool das}) => {
      for (final table in ChartTable.values)
        for (final row in chartRows(table))
          for (var up = 2; up <= 11; up++)
            if (chartCode(
                  table,
                  row,
                  up,
                  GameRules(lateSurrender: ls, doubleAfterSplit: das),
                ) !=
                chartCode(
                  table,
                  row,
                  up,
                  GameRules(
                    hitSoft17: true,
                    lateSurrender: ls,
                    doubleAfterSplit: das,
                  ),
                ))
              '${table.name[0]}${row}v$up',
    };
    for (final das in [false, true]) {
      expect(differences(ls: false, das: das), {'h11v11', 's18v2', 's19v6'});
      expect(differences(ls: true, das: das), {
        'h11v11',
        's18v2',
        's19v6',
        'h15v11',
        'h17v11',
        'p8v11',
      });
    }
  });

  test('double after split changes only small pairs', () {
    final changed = {
      for (final row in chartRows(ChartTable.pair))
        for (var up = 2; up <= 11; up++)
          if (chartCode(ChartTable.pair, row, up, const GameRules()) !=
              chartCode(
                ChartTable.pair,
                row,
                up,
                const GameRules(doubleAfterSplit: false),
              ))
            'p${row}v$up',
    };
    expect(changed, {
      'p2v2', 'p2v3', 'p3v2', 'p3v3', 'p4v5', 'p4v6', 'p6v2', //
    });
  });

  test('decks, payout and penetration do not change the chart', () {
    const other = GameRules(
      decks: 1,
      payout: BlackjackPayout.sixToFive,
      penetration: 0.6,
    );
    for (final table in ChartTable.values) {
      for (final row in chartRows(table)) {
        for (var up = 2; up <= 11; up++) {
          expect(
            chartCode(table, row, up, other),
            chartCode(table, row, up, const GameRules()),
          );
        }
      }
    }
  });

  test('opening actions follow the hand and the rules', () {
    Set<PlayerAction> open(
      String cards, {
      bool split = false,
      GameRules rules = const GameRules(lateSurrender: true),
    }) => openingActions(
      BlackjackHand(PlayingCard.parseAll(cards), fromSplit: split),
      rules,
    );
    const noDas = GameRules(doubleAfterSplit: false, lateSurrender: true);
    expect(open('Ts 6h'), {_h, _s, _d, _r});
    expect(open('Ts 6h', rules: const GameRules()), {_h, _s, _d});
    expect(open('Ks Th'), {_h, _s, _d, _p, _r});
    expect(open('As Ah'), {_h, _s, _d, _p, _r});
    expect(open('8s 8h', split: true), {_h, _s, _d, _p});
    expect(open('8s 3h', split: true, rules: noDas), {_h, _s});
    expect(open('8s 3h', rules: noDas), {_h, _s, _d, _r});
    expect(open('As 5h', split: true), {_s});
    expect(open('As Kh'), {_s});
    expect(open('2s 3h 4d'), {_h, _s});
    expect(open('Ts 8h 3d'), {_s});
  });

  test('labels', () {
    expect(describeCell(ChartTable.hard, 16, 10), 'Hard 16 against 10');
    expect(describeCell(ChartTable.soft, 18, 11), 'Soft 18 against ace');
    expect(describeCell(ChartTable.pair, 8, 10), 'Pair of 8s against 10');
    expect(describeCell(ChartTable.pair, 11, 6), 'Pair of aces against 6');
    expect(describeCode('Rh'), 'surrender, otherwise hit');
    expect(describeCode('?'), '?');
    for (final rules in allRules) {
      for (final table in ChartTable.values) {
        for (final row in chartRows(table)) {
          for (var up = 2; up <= 11; up++) {
            final code = chartCode(table, row, up, rules);
            expect(describeCode(code), isNot(code));
          }
        }
      }
    }
  });

  test('cell keys', () {
    expect(cellKey(hard(16), 10, {_h, _s}), 'h16v10');
    expect(cellKey(soft(18), 11, {_h, _s, _d}), 's18v11');
    expect(cellKey(hard(16, 8), 10, {_h, _s, _p}), 'p8v10');
    expect(cellKey(hard(16, 8), 10, {_h, _s}), 'h16v10');
    expect(cellKey(soft(12, 11), 6, {_h, _s, _p}), 'p11v6');
    expect(cellKey(soft(12, 11), 6, {_h, _s}), 's12v6');
    expect(describeCellKey('h16v10'), '16 against 10');
    expect(describeCellKey('s18v11'), 'Soft 18 against ace');
    expect(describeCellKey('p8v10'), 'Pair of 8s against 10');
    for (final odd in ['', 'x', 'h16', 'h99v10', 'p8v12', 'h16v1', 'q8v10']) {
      expect(describeCellKey(odd), odd);
    }
  });
}
