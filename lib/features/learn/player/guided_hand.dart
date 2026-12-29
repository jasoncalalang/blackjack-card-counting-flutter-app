import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/count_steps.dart';
import 'package:ace_count/features/learn/player/decision_steps.dart';
import 'package:ace_count/features/learn/player/exhibits.dart';
import 'package:ace_count/features/learn/player/step_frame.dart';
import 'package:ace_count/features/learn/player/two_tries.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// A scripted hand with questions between the deals. Answers come from the
/// cards dealt so far.
class GuidedHandView extends StatefulWidget {
  const GuidedHandView(this.step, {super.key});
  final GuidedHandStep step;

  @override
  State<GuidedHandView> createState() => _GuidedHandViewState();
}

class _GuidedHandViewState extends State<GuidedHandView> with TwoTries {
  int _at = 0;
  int? _value; // null until the learner sets one

  List<Beat> get _beats => widget.step.beats;
  Beat get _beat => _beats[_at];
  bool get _last => _at == _beats.length - 1;

  /// Card codes on one side of the table so far.
  String _codes({required bool dealer}) => [
    for (final beat in _beats.take(_at + 1))
      if (beat is DealBeat && beat.toDealer == dealer) beat.cards,
  ].join(' ');

  /// Every card so far, in the order dealt.
  List<PlayingCard> get _seen => [
    for (final beat in _beats.take(_at + 1))
      if (beat is DealBeat) ...PlayingCard.parseAll(beat.cards),
  ];

  /// Count after the last question about it, and the cards dealt since.
  (int, List<PlayingCard>) get _sinceLastCheck {
    var from = 0;
    for (var i = 0; i < _at; i++) {
      if (_beats[i] is AskCountBeat) from = i;
    }
    List<PlayingCard> cards(Iterable<Beat> beats) => [
      for (final beat in beats)
        if (beat is DealBeat) ...PlayingCard.parseAll(beat.cards),
    ];
    final before = runningTotals(
      cards(_beats.take(from)),
      start: widget.step.start,
    );
    return (
      before.isEmpty ? widget.step.start : before.last,
      cards(_beats.skip(from).take(_at + 1 - from)),
    );
  }

  int get _count => [
    widget.step.start,
    ...runningTotals(_seen, start: widget.step.start),
  ].last;

  void _next() {
    setState(() {
      _at++;
      _value = null;
      nextQuestion();
    });
    // A hand that ends on a deal or a note is finished when it is shown.
    if (_last && (_beat is DealBeat || _beat is NoteBeat)) report();
  }

  void _checkCount() {
    final (start, cards) = _sinceLastCheck;
    final answer = _count;
    grade(
      _value == answer,
      right: 'The count is ${signed(answer)}.',
      hint: countHint(
        given: _value!,
        correct: answer,
        cards: cards,
        start: start,
      ),
      worked:
          'The count is ${signed(answer)}. It was ${signed(start)} before '
          'these cards.',
      last: _last,
    );
  }

  DecisionCase get _case {
    final decksLeft = widget.step.decksLeft;
    return DecisionCase(
      _codes(dealer: false),
      _codes(dealer: true).split(' ').first,
      trueCount: decksLeft == null
          ? null
          : trueCount(
              running: _count,
              cardsRemaining: cardsFromDecks(decksLeft),
            ),
    );
  }

  void _act(PlayerAction action) {
    final c = _case;
    final (action: best, :fine, :reason) = judge(c);
    final tc = c.trueCount;
    final count = tc == null ? '' : 'The true count is now ${signed(tc)}. ';
    grade(
      fine.contains(action),
      right: '$count${action.label}. $reason',
      hint: tc == null
          ? decisionHint(c)
          : 'Work out the true count now, with these cards counted. '
                '${indexHint(c)}',
      worked: '${count}The play is ${best.label.toLowerCase()}. $reason',
      last: _last,
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final beat = _beat;
    final asking = beat is AskCountBeat || beat is AskActionBeat;
    final player = PlayingCard.parseAll(_codes(dealer: false));
    final dealer = PlayingCard.parseAll(_codes(dealer: true));
    final words = switch (beat) {
      DealBeat(toDealer: true) when dealer.length > 1 =>
        'The dealer plays. Keep counting.',
      DealBeat() => 'Cards are dealt. Count each one.',
      AskCountBeat() => 'What is the running count now?',
      AskActionBeat() => 'What do you do?',
      NoteBeat(:final text) => text,
    };
    final finished = _last && (settled || !asking);
    return StepFrame(
      title: step.title,
      done: finished,
      exhibit: Material(
        color: AceColors.of(context).table,
        shape: Theme.of(context).cardTheme.shape,
        child: Padding(
          padding: const EdgeInsets.all(Space.l),
          child: LiveLabel(
            label: spokenHands(
              player,
              dealer,
              dealerHidden: dealer.length == 1 ? 1 : 0,
            ),
            child: HandsView(
              player: player,
              dealer: dealer,
              dealerHidden: dealer.length == 1 ? 1 : 0,
              onTable: true,
            ),
          ),
        ),
      ),
      body: [
        Column(
          children: [
            LabelValue('Your bet', unitsText(step.betUnits)),
            LabelValue('Count before the deal', signed(step.start)),
            if (step.decksLeft case final decks?)
              LabelValue('Decks left', formatDecks(decks)),
          ],
        ),
        // Only the button keeps the focus, so a new question or note has to be
        // read out. Cards that are dealt speak for themselves.
        LiveLabel(label: words, live: beat is! DealBeat, child: Prose(words)),
        if (beat is AskCountBeat && showWorked)
          WorkedCount(cards: _sinceLastCheck.$2, start: _sinceLastCheck.$1),
      ],
      question: _at,
      needsAnswer: beat is AskCountBeat && !settled,
      actions: beat is AskCountBeat
          ? countRail(
              value: _value,
              start: _sinceLastCheck.$1,
              onChanged: settled ? null : (v) => setState(() => _value = v),
            )
          : beat is AskActionBeat && !settled
          ? ActionPad(
              enabled: legalActions(player),
              showSurrender: GameRules.lesson.lateSurrender,
              onAction: _act,
            )
          : null,
      feedback: feedbackPanel(),
      tryAgain: tryAgain,
      primaryLabel: beat is AskCountBeat && !settled ? 'Check' : 'Next',
      onPrimary: finished
          ? null
          : !asking || settled
          ? _next
          : beat is AskCountBeat
          ? (_value == null ? null : _checkCount)
          : null,
    );
  }
}
