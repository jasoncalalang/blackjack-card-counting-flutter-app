import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/bet_advice.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/features/table/table_controller.dart';
import 'package:ace_count/features/table/table_text.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// The one action area: bet, insurance, play or result.
class TableActions extends StatelessWidget {
  const TableActions({
    super.key,
    required this.table,
    required this.text,
    required this.column,
    required this.preset,
    required this.onAction,
    required this.onInsurance,
    required this.onDeal,
    required this.onNext,
    required this.onChangeBet,
    required this.onResetChips,
  });
  final TableController table;
  final TextTheme text;
  final bool column;
  final TablePreset preset;
  final ValueChanged<PlayerAction> onAction;
  final ValueChanged<bool> onInsurance;
  final VoidCallback onDeal, onNext, onChangeBet, onResetChips;

  @override
  Widget build(BuildContext context) {
    if (table.busy || table.phase == RoundPhase.playerTurn) {
      return SingleChildScrollView(
        primary: false,
        child: ActionPad(
          enabled: table.legalActions,
          onAction: onAction,
          showSurrender: table.rules.lateSurrender,
          onTable: true,
          column: column,
        ),
      );
    }
    final (body, buttons) = switch (table.phase) {
      RoundPhase.insurance => _insurance(context),
      RoundPhase.settled => _result(context),
      _ => _bet(context),
    };
    final stack = column || largeText(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: CuedScroll.wide(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...body,
                // The main button stays in reach; others may scroll.
                if (stack)
                  for (final b in buttons.skip(1))
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s),
                      child: b,
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s),
        if (stack || buttons.length == 1)
          buttons.first
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s,
              children: [for (final b in buttons.reversed) Expanded(child: b)],
            ),
          ),
      ],
    );
  }

  Widget _filled(BuildContext context, String label, VoidCallback? onPressed) =>
      FilledButton(
        style: tableFilledStyle(context),
        onPressed: onPressed,
        child: Text(label, textAlign: TextAlign.center),
      );

  Widget _outlined(
    BuildContext context,
    String label,
    VoidCallback? onPressed,
  ) => OutlinedButton(
    style: tableOutlinedStyle(context),
    onPressed: onPressed,
    child: Text(label, textAlign: TextAlign.center),
  );

  Widget _line(String words, {TextStyle? style}) => Padding(
    padding: const EdgeInsets.only(bottom: Space.xs),
    child: Text(
      words,
      semanticsLabel: spokenText(words),
      textAlign: TextAlign.center,
      style: style ?? text.bodyMedium,
    ),
  );

  // First button: the main one, always in view.

  (List<Widget>, List<Widget>) _broke(BuildContext context) => (
    [
      _line(
        table.bankroll > 0
            ? 'You have too few practice chips for a bet of '
                  '${formatChips(unitCents)}.'
            : 'You are out of practice chips.',
        style: text.titleMedium,
      ),
      _line('They have no value, so take as many as you need.'),
    ],
    [
      _filled(
        context,
        'Reset to ${formatChips(startingBankroll)}',
        onResetChips,
      ),
    ],
  );

  (List<Widget>, List<Widget>) _bet(BuildContext context) {
    if (table.broke) return _broke(context);
    final units = table.betUnits;
    final advice = table.suggestedBet;
    final c = AceColors.of(context);
    return (
      [
        if (table.justShuffled)
          _line(
            'Shuffling. The count starts again at '
            '${signed(table.startingCount)}.',
            style: text.titleSmall,
          )
        else if (table.log.rounds == 0)
          if (_intro case final intro?) _line(intro),
        Row(
          children: [
            IconButton(
              tooltip: 'Bet one unit less',
              color: c.onTable,
              disabledColor: c.onTableMuted.withValues(alpha: 0.5),
              onPressed: units > 1 ? () => _set(context, units - 1) : null,
              icon: const Icon(Icons.remove),
            ),
            Expanded(
              // The buttons keep the focus, so a new bet has to be read out.
              child: LiveLabel(
                label:
                    'Bet ${formatChips(table.bet)}, ${plural(units, 'unit')}',
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Bet ${formatChips(table.bet)}',
                        style: text.headlineMedium,
                      ),
                    ),
                    Text(
                      plural(units, 'unit'),
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Bet one unit more',
              color: c.onTable,
              disabledColor: c.onTableMuted.withValues(alpha: 0.5),
              onPressed: units < table.maxUnits
                  ? () => _set(context, units + 1)
                  : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: Space.s),
        _QuickPicks(
          table: table,
          text: text,
          suggested: advice?.units,
          onPick: (u) => _set(context, u),
        ),
        if (advice != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.s),
            child: Column(
              children: [
                _line(_suggestion(advice)),
                // The edge would give away a count the learner is keeping.
                if (advice.approxEdge case final edge? when table.countVisible)
                  _line(_edge(edge), style: text.bodySmall),
                if (advice.caution case final caution?)
                  _line(caution, style: text.bodySmall),
              ],
            ),
          ),
      ],
      [_filled(context, 'Deal', table.canDeal ? onDeal : null)],
    );
  }

  void _set(BuildContext context, int units) {
    Haptics.select(context);
    table.setBetUnits(units);
  }

  static String _suggestion(BetAdvice advice) =>
      'Count suggests ${advice.approximate ? 'about ' : ''}'
      '${plural(advice.units, 'unit')}';

  static String _edge(double edge) =>
      'Roughly ${(edge.abs() * 100).toStringAsFixed(1)}% '
      '${edge < 0 ? 'against' : 'for'} you at this count';

  String? get _intro => switch (preset) {
    TablePreset.playOnly =>
      'Play some hands. The coach speaks up when a play '
          'could be better.',
    TablePreset.followAlong => 'Watch the bead move as each card lands.',
    TablePreset.count =>
      'Keep the running count yourself. Peek if you lose it.',
    TablePreset.bet => 'Keep the count and size each bet from it.',
    TablePreset.full =>
      'No help until the shoe ends, only a count check every '
          'few rounds.',
    TablePreset.custom => null,
  };

  (List<Widget>, List<Widget>) _insurance(BuildContext context) {
    final stake = formatChips(table.insuranceStake);
    final threshold = table.insuranceThreshold;
    final showIndex = table.options.countDisplay == CountDisplay.always;
    return (
      [
        _line('Dealer shows an ace. Insurance?', style: text.titleMedium),
        if (showIndex) _line('Worth it at $threshold.'),
        if (!table.canInsure) _line('You do not have enough chips to insure.'),
      ],
      [
        _filled(context, 'No insurance', () => onInsurance(false)),
        _outlined(
          context,
          'Insure $stake',
          table.canInsure ? () => onInsurance(true) : null,
        ),
      ],
    );
  }

  (List<Widget>, List<Widget>) _result(BuildContext context) {
    final advice = table.suggestedBet;
    final body = [
      _line(table.resultHeading, style: text.titleLarge),
      _line(table.resultDetail),
    ];
    if (table.broke) {
      final (words, buttons) = _broke(context);
      return ([...body, words.first], buttons);
    }
    return (
      [
        ...body,
        if (table.shuffleNext)
          _line('The cut card is out. The shoe is shuffled next.')
        else if (advice != null)
          _line('${_suggestion(advice)} next'),
      ],
      [
        _filled(context, 'Next hand', onNext),
        _outlined(context, 'Change bet', onChangeBet),
      ],
    );
  }
}

/// 1, 2, 4, 6 and 8 units. The chosen one is filled. The suggested one only
/// gets a brighter outline and a word, and is never chosen for the learner.
class _QuickPicks extends StatelessWidget {
  const _QuickPicks({
    required this.table,
    required this.text,
    required this.suggested,
    required this.onPick,
  });
  final TableController table;
  final TextTheme text;
  final int? suggested;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final perRow = box.maxWidth >= betRamp.length * 56 - Space.s ? 5 : 3;
      final width = ((box.maxWidth - (perRow - 1) * Space.s) / perRow)
          .floorToDouble();
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          for (final units in betRamp)
            SizedBox(width: width, child: _pick(context, units)),
        ],
      );
    },
  );

  Widget _pick(BuildContext context, int units) {
    final c = AceColors.of(context);
    final chosen = table.betUnits == units;
    final suggested = units == this.suggested;
    return Semantics(
      selected: chosen,
      child: OutlinedButton(
        style: tableOutlinedStyle(context).copyWith(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(Space.xs)),
          backgroundColor: chosen ? WidgetStatePropertyAll(c.onTable) : null,
          foregroundColor: chosen ? WidgetStatePropertyAll(c.table) : null,
          side: chosen
              ? WidgetStatePropertyAll(BorderSide(color: c.onTable, width: 3))
              : suggested
              ? WidgetStatePropertyAll(BorderSide(color: c.onTable, width: 1.5))
              : null,
        ),
        onPressed: units <= table.maxUnits ? () => onPick(units) : null,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$units',
            semanticsLabel:
                '${plural(units, 'unit')}${suggested ? ', suggested' : ''}',
          ),
        ),
      ),
    );
  }
}
