import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/features/reference/cell_answer.dart';
import 'package:ace_count/features/reference/reference_page.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

const _tableNames = {
  ChartTable.hard: 'Hard',
  ChartTable.soft: 'Soft',
  ChartTable.pair: 'Pairs',
};

/// Basic strategy for [rules], or for the rules in Settings.
class StrategyPage extends StatefulWidget {
  const StrategyPage({super.key, this.cell, this.rules});
  final String? cell; // cellKey to highlight
  final GameRules? rules; // of the drill that opened it, when they differ

  @override
  State<StrategyPage> createState() => _StrategyPageState();
}

class _StrategyPageState extends State<StrategyPage> {
  late ChartCell? _marked = parseCell(widget.cell);
  late ChartTable _table = _marked?.table ?? ChartTable.hard;

  GameRules _rules(BuildContext context) =>
      widget.rules ?? SettingsScope.of(context).rules;

  static String _rulesText(GameRules r) => [
    r.decks == 1 ? '1 deck' : '${r.decks} decks',
    r.hitSoft17 ? 'H17' : 'S17',
    r.doubleAfterSplit ? 'double after split' : 'no double after split',
    r.lateSurrender ? 'late surrender' : 'no surrender',
  ].join(', ');

  void _open(ChartTable table, int row, int up) {
    final cell = (table: table, row: row, up: up);
    setState(() => _marked = cell);
    showAceSheet<void>(
      context,
      title: describeCell(table, row, up),
      builder: (context) => CellAnswer(cell: cell, rules: _rules(context)),
    );
  }

  void _lookUp() => showAceSheet<void>(
    context,
    title: 'Look up a hand',
    builder: (context) => _HandLookup(
      start: _marked ?? (table: ChartTable.hard, row: 16, up: 10),
      rules: _rules(context),
    ),
  );

  Widget _grid(ChartTable table, GameRules rules) {
    final marked = _marked;
    return StrategyGrid(
      table: table,
      rules: rules,
      highlight: marked != null && marked.table == table
          ? (row: marked.row, up: marked.up)
          : null,
      onTap: (row, up) => _open(table, row, up),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rules = _rules(context);
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall!.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final marked = _marked;
    final stacked = MediaQuery.sizeOf(context).width >= 840;
    return ReferencePage(
      children: [
        if (widget.rules == null)
          InForce(text: _rulesText(rules), changes: 'table rules')
        else
          Text('For this drill: ${_rulesText(rules)}', style: text.titleSmall),
        Text(
          rules.hitSoft17
              ? 'H17: the dealer hits soft 17.'
              : 'S17: the dealer stands on soft 17.',
          style: muted,
        ),
        if (rules.decks <= 2)
          Text('Multi-deck chart. Small differences apply.', style: muted),
        const SizedBox(height: Space.m),
        OutlinedButton.icon(
          onPressed: _lookUp,
          icon: const Icon(Icons.search),
          label: const Text('Look up a hand'),
        ),
        const SizedBox(height: Space.m),
        if (marked != null) ...[
          AcePanel(
            onTap: () => _open(marked.table, marked.row, marked.up),
            child: Text(
              '${describeCell(marked.table, marked.row, marked.up)}: '
              '${describeCode(chartCode(marked.table, marked.row, marked.up, rules))}',
            ),
          ),
          const SizedBox(height: Space.m),
        ],
        if (stacked)
          for (final table in ChartTable.values) ...[
            SectionTitle(_tableNames[table]!),
            const SizedBox(height: Space.s),
            _grid(table, rules),
            const SizedBox(height: Space.xl),
          ]
        else ...[
          SegmentedButton<ChartTable>(
            showSelectedIcon: false,
            segments: [
              for (final MapEntry(:key, :value) in _tableNames.entries)
                ButtonSegment(value: key, label: Text(value)),
            ],
            selected: {_table},
            onSelectionChanged: (s) => setState(() => _table = s.single),
          ),
          const SizedBox(height: Space.m),
          _grid(_table, rules),
          const SizedBox(height: Space.l),
        ],
        StrategyLegend(rules: rules),
        const SizedBox(height: Space.m),
        Text(
          'Tap a cell for the reason. The chart is for your first two cards. '
          'With three or more cards, use the "otherwise" play where there is one.',
          style: muted,
        ),
      ],
    );
  }
}

/// The chart without the grid: pick the hand and the dealer's card.
class _HandLookup extends StatefulWidget {
  const _HandLookup({required this.start, required this.rules});
  final ChartCell start;
  final GameRules rules;

  @override
  State<_HandLookup> createState() => _HandLookupState();
}

class _HandLookupState extends State<_HandLookup> {
  late ({ChartTable table, int row}) _hand = (
    table: widget.start.table,
    row: widget.start.row,
  );
  late int _up = widget.start.up;

  static String _upName(int up) => up == 11 ? 'Ace' : '$up';

  void _changed(VoidCallback change) {
    setState(change);
    announce(
      context,
      '${describeCell(_hand.table, _hand.row, _up)}, '
      '${describeCode(chartCode(_hand.table, _hand.row, _up, widget.rules))}',
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: Space.s),
      DropdownButtonFormField<({ChartTable table, int row})>(
        key: const Key('lookup-hand'),
        initialValue: _hand,
        isExpanded: true,
        itemHeight: null,
        decoration: const InputDecoration(
          labelText: 'Your hand',
          border: OutlineInputBorder(),
        ),
        items: [
          for (final table in ChartTable.values)
            for (final row in chartRows(table))
              DropdownMenuItem(
                value: (table: table, row: row),
                child: Text(handName(table, row)),
              ),
        ],
        onChanged: (v) => _changed(() => _hand = v!),
      ),
      const SizedBox(height: Space.l),
      DropdownButtonFormField<int>(
        key: const Key('lookup-dealer'),
        initialValue: _up,
        isExpanded: true,
        itemHeight: null,
        decoration: const InputDecoration(
          labelText: 'Dealer shows',
          border: OutlineInputBorder(),
        ),
        items: [
          for (var up = 2; up <= 11; up++)
            DropdownMenuItem(value: up, child: Text(_upName(up))),
        ],
        onChanged: (v) => _changed(() => _up = v!),
      ),
      const SizedBox(height: Space.l),
      Semantics(
        container: true,
        liveRegion: !MediaQuery.supportsAnnounceOf(context),
        child: CellAnswer(
          cell: (table: _hand.table, row: _hand.row, up: _up),
          rules: widget.rules,
        ),
      ),
    ],
  );
}
