import 'package:ace_count/core/bet_advice.dart';
import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/advisor.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/strategy/deviations.dart';
import 'package:ace_count/core/strategy/reasons.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/exhibits.dart';
import 'package:ace_count/features/learn/player/step_frame.dart';
import 'package:ace_count/features/learn/player/true_count_steps.dart';
import 'package:ace_count/features/learn/player/two_tries.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

const _advisor = StrategyAdvisor(GameRules.lesson);

/// Plays open to a hand: everything on two cards, then hit or stand.
Set<PlayerAction> legalActions(List<PlayingCard> cards) => cards.length == 2
    ? openingActions(BlackjackHand(cards), GameRules.lesson)
    : const {PlayerAction.hit, PlayerAction.stand};

/// The answer to [c], other plays that are just as good, and why.
({PlayerAction action, Set<PlayerAction> fine, String reason}) judge(
  DecisionCase c,
) {
  final hand = PlayingCard.parseAll(c.hand);
  final advice = _advisor.advise(
    hand: BlackjackHand(hand),
    dealerUp: PlayingCard.parse(c.up).rank,
    legal: legalActions(hand),
    trueCount: c.trueCount,
  );
  final action = decisionAnswer(c);
  return (
    action: action,
    fine: {action, ...advice.alsoFine},
    reason: advice.reason,
  );
}

/// A nudge that does not name the play.
String decisionHint(DecisionCase c, {bool ruleShown = false}) {
  final hand = BlackjackHand(PlayingCard.parseAll(c.hand));
  final up = PlayingCard.parse(c.up).rank;
  final against = up.isAce
      ? 'an ace'
      : '${up.value == 8 ? 'an' : 'a'} ${up.value}';
  final situation =
      'You have ${hand.isPair ? 'a ' : ''}${hand.describe} against $against.';
  if (c.trueCount != null) {
    return '$situation '
        '${ruleShown ? 'Compare the true count with the index in the rule.' : indexHint(c)}';
  }
  return ruleShown
      ? '$situation Which part of the rule fits?'
      : '$situation Can you split? Should you double? If not, hit or stand?';
}

/// The index for the hand in [c], or a reminder when the count changes nothing.
String indexHint(DecisionCase c) {
  final total = BlackjackHand(PlayingCard.parseAll(c.hand)).total;
  final up = PlayingCard.parse(c.up).rank.value;
  for (final play in illustrious18Plays) {
    if (play.pair == null && play.total == total && play.up == up) {
      return indexRule(play, h17: GameRules.lesson.hitSoft17);
    }
  }
  return 'This hand has no index, so play basic strategy.';
}

/// A lesson shows its rule before the first hand, so there is something to
/// apply. A quiz shows it with the answer.
Widget _rule(BuildContext context, String rule) => AcePanel(
  child: Text(
    rule,
    semanticsLabel: spokenText(rule),
    style: Theme.of(context).textTheme.bodyMedium,
  ),
);

/// The hands and the counts, read out when the next question comes up.
class _LiveHands extends StatelessWidget {
  const _LiveHands({
    required this.player,
    required this.dealer,
    this.dealerHidden = 0,
    required this.counts,
  });
  final List<PlayingCard> player, dealer;
  final int dealerHidden;
  final List<(String, String)> counts;

  @override
  Widget build(BuildContext context) => LiveLabel(
    label: [
      spokenHands(player, dealer, dealerHidden: dealerHidden),
      for (final (label, value) in counts) '$label $value',
    ].join('. '),
    child: CountedExhibit(
      counts: counts,
      child: HandsView(
        player: player,
        dealer: dealer,
        dealerHidden: dealerHidden,
      ),
    ),
  );
}

class DecisionView extends StatefulWidget {
  const DecisionView(this.step, {super.key});
  final DecisionStep step;

  @override
  State<DecisionView> createState() => _DecisionViewState();
}

class _DecisionViewState extends State<DecisionView> with TwoTries {
  int _at = 0;

  bool get _last => _at == widget.step.cases.length - 1;

  void _act(PlayerAction action) {
    final c = widget.step.cases[_at];
    final (action: best, :fine, :reason) = judge(c);
    final quiz = StepHost.of(context).quiz;
    final rule = quiz && _last && widget.step.rule.isNotEmpty
        ? ' ${widget.step.rule}'
        : '';
    grade(
      fine.contains(action),
      right: '${action.label}. $reason$rule',
      hint: decisionHint(c, ruleShown: widget.step.rule.isNotEmpty),
      worked: 'The play is ${best.label.toLowerCase()}. $reason$rule',
      last: _last,
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final c = step.cases[_at];
    final hand = PlayingCard.parseAll(c.hand);
    return StepFrame(
      title: step.title,
      done: settled && _last,
      question: _at,
      exhibit: _LiveHands(
        player: hand,
        dealer: PlayingCard.parseAll(c.up),
        counts: [
          if (c.running case final running?) ...[
            ('Running count', signed(running)),
            ('Decks left', formatDecks(c.decksLeft!)),
          ] else if (c.trueCount case final tc?)
            ('True count', signed(tc)),
        ],
      ),
      body: [
        Prose(
          'What do you do?'
          '${step.cases.length > 1 ? ' Hand ${_at + 1} of ${step.cases.length}.' : ''}',
        ),
        if (c.running != null) const RoundingNote(),
        if (!StepHost.of(context).quiz && step.rule.isNotEmpty)
          _rule(context, step.rule),
      ],
      actions: settled
          ? null
          : ActionPad(
              enabled: legalActions(hand),
              showSurrender: GameRules.lesson.lateSurrender,
              onAction: _act,
            ),
      feedback: feedbackPanel(),
      tryAgain: tryAgain,
      primaryLabel: 'Next hand',
      onPrimary: settled && !_last
          ? () => setState(() {
              _at++;
              nextQuestion();
            })
          : null,
    );
  }
}

class InsuranceView extends StatefulWidget {
  const InsuranceView(this.step, {super.key});
  final InsuranceStep step;

  @override
  State<InsuranceView> createState() => _InsuranceViewState();
}

class _InsuranceViewState extends State<InsuranceView> with TwoTries {
  int _at = 0;

  bool get _last => _at == widget.step.trueCounts.length - 1;

  void _answer(bool take) {
    final tc = widget.step.trueCounts[_at];
    final should = insuranceAnswer(tc);
    final quiz = StepHost.of(context).quiz;
    final rule = quiz && _last && widget.step.rule.isNotEmpty
        ? ' ${widget.step.rule}'
        : '';
    final why = should
        ? 'Take it: at ${signed(tc)} there are enough tens left.'
        : 'Turn it down: at ${signed(tc)} there are too few tens left.';
    grade(
      take == should,
      right: '$why$rule',
      hint:
          'Insurance is a bet on a ten in the hole. '
          'Compare the true count with the index in the rule.',
      worked: '$why$rule',
      last: _last,
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    return StepFrame(
      title: step.title,
      done: settled && _last,
      question: _at,
      exhibit: _LiveHands(
        player: PlayingCard.parseAll(step.hand),
        dealer: const [PlayingCard(Rank.ace, Suit.spades)],
        dealerHidden: 1,
        counts: [('True count', signed(step.trueCounts[_at]))],
      ),
      body: [
        const Prose('The dealer shows an ace. Do you take insurance?'),
        if (!StepHost.of(context).quiz && step.rule.isNotEmpty)
          _rule(context, step.rule),
      ],
      actions: settled
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s,
              children: [
                for (final (label, take) in [
                  ('Take insurance', true),
                  ('No insurance', false),
                ])
                  OutlinedButton(
                    onPressed: () => _answer(take),
                    child: Text(label, textAlign: TextAlign.center),
                  ),
              ],
            ),
      feedback: feedbackPanel(),
      tryAgain: tryAgain,
      primaryLabel: 'Next question',
      onPrimary: settled && !_last
          ? () => setState(() {
              _at++;
              nextQuestion();
            })
          : null,
    );
  }
}

String unitsText(int units) => units == 1 ? '1 unit' : '$units units';

/// The true count a bet step is about.
int betTrueCount(BetStep step) =>
    step.trueCount ??
    trueCount(
      running: step.running!,
      cardsRemaining: cardsFromDecks(step.decksLeft!),
    );

class BetView extends StatefulWidget {
  const BetView(this.step, {super.key});
  final BetStep step;

  @override
  State<BetView> createState() => _BetViewState();
}

class _BetViewState extends State<BetView> with TwoTries {
  int? _chosen;

  void _bet(int index) {
    // The same wrong answer twice is a double tap, not a second try.
    if (index == _chosen) return;
    final step = widget.step;
    final answer = betAnswer(step);
    final tc = betTrueCount(step);
    // The note already walks through the sum; without one, show it here.
    final worked = step.note.isNotEmpty
        ? step.note
        : [
            if (step.trueCount == null)
              workedTrueCount(step.running!, step.decksLeft!, tc),
            'At ${signed(tc)} the bet is ${unitsText(answer)}.',
          ].join(' ');
    setState(() => _chosen = index);
    grade(
      betRamp[index] == answer,
      right: worked,
      hint: step.trueCount == null
          ? 'Work out the true count first: divide by the decks left and '
                'round down.'
          : 'Take 1 off the true count, then double it. Never less than '
                '${unitsText(betRamp.first)}, never more than '
                '${betRamp.last}.',
      worked: worked,
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    return StepFrame(
      title: step.title,
      done: settled,
      figure: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (step.trueCount case final tc?)
            LabelValue('True count', signed(tc))
          else ...[
            LabelValue('Running count', signed(step.running!)),
            LabelValue('Decks left', formatDecks(step.decksLeft!)),
          ],
        ],
      ),
      body: [
        const Prose('How much do you bet?'),
        if (step.trueCount == null) const RoundingNote(),
        OptionList(
          options: [for (final units in betRamp) unitsText(units)],
          chosen: _chosen,
          correct: settled ? betRamp.indexOf(betAnswer(step)) : null,
          onChosen: settled ? null : _bet,
        ),
      ],
      feedback: feedbackPanel(),
      tryAgain: tryAgain,
    );
  }
}

/// Find named cells in the real chart. A tap picks a square, and so do the two
/// menus, which are easier to hit. The answer only counts once it is checked.
class ChartView extends StatefulWidget {
  const ChartView(this.step, {super.key});
  final ChartStep step;

  @override
  State<ChartView> createState() => _ChartViewState();
}

class _ChartViewState extends State<ChartView> with TwoTries {
  int _at = 0;
  int? _row, _up; // the square picked, in parts when the menus are used
  final Map<({int row, int up}), bool> _marks = {};

  bool get _last => _at == widget.step.cells.length - 1;
  ({int row, int up})? get _picked => switch ((_row, _up)) {
    (final row?, final up?) => (row: row, up: up),
    _ => null,
  };

  void _pick(int? row, int? up) {
    Haptics.select(context);
    setState(() {
      _row = row;
      _up = up;
    });
  }

  void _check() {
    final (:table, row: wantRow, up: wantUp) = widget.step.cells[_at];
    final (:row, :up) = _picked!;
    final ok = row == wantRow && up == wantUp;
    final wanted = describeCell(table, wantRow, wantUp);
    final answer =
        '$wanted: '
        '${describeCode(chartCode(table, wantRow, wantUp, GameRules.lesson))}.';
    setState(() {
      _marks[(row: row, up: up)] = ok;
      _row = _up = null;
    });
    grade(
      ok,
      right: answer,
      hint:
          'That is ${describeCell(table, row, up).toLowerCase()}. Your hand is '
          'down the side, the dealer\u2019s card along the top.',
      worked: 'It is marked in the chart. $answer',
      last: _last,
    );
  }

  Widget _menu(
    String label,
    int? value,
    Map<int, String> choices,
    ValueChanged<int> onChosen,
  ) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.m),
    ),
    isEmpty: value == null,
    child: DropdownButtonHideUnderline(
      child: DropdownButton<int>(
        value: value,
        isExpanded: true,
        itemHeight: null,
        items: [
          for (final MapEntry(:key, value: name) in choices.entries)
            DropdownMenuItem(
              value: key,
              child: Text(name, semanticsLabel: '$label, $name'),
            ),
        ],
        onChanged: (v) => onChosen(v!),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final (:table, :row, :up) = step.cells[_at];
    return StepFrame(
      title: step.title,
      done: settled && _last,
      figure: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.l,
        children: [
          StrategyGrid(
            table: table,
            rules: GameRules.lesson,
            marks: _marks,
            highlight: showWorked ? (row: row, up: up) : _picked,
            showHighlight: showWorked,
            onTap: settled ? null : _pick,
          ),
          const StrategyLegend(rules: GameRules.lesson),
        ],
      ),
      body: [Prose(step.body)],
      // Next to the button, so that it stays in view while the chart scrolls.
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              'Find: ${describeCell(table, row, up)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          // The menus are gone, so the answer fits here and the chart can show
          // the square it is about.
          if (settled) ...[
            const SizedBox(height: Space.s),
            feedbackPanel()!,
          ] else ...[
            const SizedBox(height: Space.m),
            Row(
              spacing: Space.s,
              children: [
                Expanded(
                  child: _menu('Your hand', _row, {
                    for (final r in chartRows(table)) r: rowName(table, r),
                  }, (r) => _pick(r, _up)),
                ),
                Expanded(
                  child: _menu('Dealer', _up, {
                    for (var u = 2; u <= 11; u++) u: u == 11 ? 'A' : '$u',
                  }, (u) => _pick(_row, u)),
                ),
              ],
            ),
          ],
        ],
      ),
      feedback: settled ? null : feedbackPanel(),
      tryAgain: tryAgain,
      needsAnswer: !settled,
      primaryLabel: settled ? 'Next one' : 'Check',
      onPrimary: !settled
          ? (_picked == null ? null : _check)
          : _last
          ? null
          : () => setState(() {
              _at++;
              _marks.clear();
              nextQuestion();
            }),
    );
  }
}
