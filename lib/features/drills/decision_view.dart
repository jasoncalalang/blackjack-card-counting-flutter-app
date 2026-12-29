import 'dart:math';

import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/decision_problems.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/advisor.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/strategy/deviations.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// The running drill behind both decision drills: deal a hand, take an answer,
/// explain it.
class DecisionView extends StatefulWidget {
  const DecisionView({
    super.key,
    required this.run,
    required this.deviations,
    required this.onFinished,
  });
  final DrillRun run;
  final bool deviations;
  final DrillFinished onFinished;

  @override
  State<DecisionView> createState() => _DecisionViewState();
}

/// What the learner did with one problem.
class _Outcome {
  const _Outcome({required this.ok, required this.given});
  final bool ok;
  final String? given; // null: out of time
}

class _DecisionViewState extends State<DecisionView>
    with WidgetsBindingObserver, DrillRunner<DecisionView> {
  late final GameRules _rules;
  late final DecisionProblemGenerator _generator;

  /// Fixed for the whole run, so one result never mixes both ways.
  late final bool _selfPaced;
  late DecisionProblem _problem;
  _Outcome? _outcome;
  int _secondsLeft = 0;

  @override
  late final DrillRun run = _runFor(
    widget.run,
    selfPaced: MediaQuery.accessibleNavigationOf(context),
  );

  @override
  DrillFinished get onFinished => widget.onFinished;

  @override
  void onStart() {
    _selfPaced = run.selfPaced || MediaQuery.accessibleNavigationOf(context);
    final rules = services.settings.value.rules;
    _rules = widget.deviations ? deviationRules(run.level, rules) : rules;
    _generator = DecisionProblemGenerator(
      services.newRandom(),
      rules: _rules,
      weakness: (cell) => services.stats.weakness(_rules.statKey, cell),
    );
    runClock.start();
    _deal();
  }

  /// A right answer against the clock moves straight on. Without a limit there
  /// is time to read why it was right.
  bool get _autoAdvance => (_outcome?.ok ?? false) && _limit != null;

  int? get _limit => _selfPaced ? null : run.level.answerLimit?.inSeconds;
  bool get _isLast => session.attempts >= run.level.items;

  void _deal() {
    _problem = widget.deviations
        ? _generator.deviation(run.level)
        : _generator.basic(run.level, focus: run.focus);
    _outcome = null;
    questionClock.restart();
    if (_limit case final limit?) {
      _secondsLeft = limit;
      after(const Duration(seconds: 1), _tick);
    }
  }

  void _tick() {
    setState(() => _secondsLeft--);
    if (_secondsLeft > 0) {
      after(const Duration(seconds: 1), _tick);
    } else {
      _record(ok: false, given: null);
    }
  }

  void _play(PlayerAction action) {
    final grade = StrategyAdvisor(_rules)
        .grade(_problem.advice, action, deviations: widget.deviations);
    _record(ok: grade == PlayGrade.correct, given: action.label);
  }

  void _insure(bool take) => _record(
    ok: take == _problem.insuranceAnswer,
    given: _insuranceLabel(take),
  );

  void _record({required bool ok, required String? given}) {
    if (_outcome != null) return;
    cancelTimer();
    questionClock.stop();
    session.record(
      ok,
      given == null ? run.level.answerLimit! : questionClock.elapsed,
    );
    if (widget.deviations) {
      _generator.recordDeviation(ok);
    } else {
      services.stats.recordCell(_rules.statKey, _problem.cell, ok);
    }
    if (!ok) {
      mistakes.add(
        DrillMistake(
          _question(_problem),
          _answer(_problem),
          given ?? 'No answer',
        ),
      );
    }
    ok ? Haptics.right(context) : Haptics.wrong(context);
    setState(() => _outcome = _Outcome(ok: ok, given: given));
    if (_autoAdvance) after(Motion.advance, _next);
  }

  void _next() {
    if (_isLast) {
      finish(completed: true);
    } else {
      setState(_deal);
    }
  }

  /// The chart follows the settings, unless this run has rules of its own.
  void _openChart() => Navigator.of(context).pushNamed(
    AppRoutes.reference,
    arguments: ReferenceArgs(
      cell: _problem.cell,
      rules: _rules == services.settings.value.rules ? null : _rules,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final outcome = _outcome;
    return DrillFrame(
      run: run,
      session: session,
      buttons: outcome != null && !_autoAdvance,
      onLeave: leave,
      stimulus: _Stimulus(
        problem: _problem,
        rules: _rules,
        deviations: widget.deviations,
        secondsLeft: _limit == null ? null : _secondsLeft,
        selfPaced: _selfPaced,
      ),
      feedback: outcome == null ? null : _feedback(outcome),
      answers: outcome != null && !_autoAdvance
          ? DrillButton(_isLast ? 'See results' : 'Next', onPressed: _next)
          : _answers(enabled: outcome == null),
    );
  }

  Widget _answers({required bool enabled}) {
    if (_problem.insurance) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: enabled ? () => _insure(true) : null,
            child: Text(_insuranceLabel(true)),
          ),
          const SizedBox(height: Space.s),
          FilledButton(
            onPressed: enabled ? () => _insure(false) : null,
            child: Text(_insuranceLabel(false)),
          ),
        ],
      );
    }
    return ActionPad(
      enabled: enabled ? _problem.legal : const {},
      showSurrender: _rules.lateSurrender,
      onAction: _play,
    );
  }

  Widget _feedback(_Outcome outcome) => FeedbackPanel(
    correct: outcome.ok,
    title: outcome.given == null ? 'Out of time' : null,
    message: _autoAdvance
        ? '${_answer(_problem)}.'
        : _explain(_problem, _rules),
    // Some hands to review, such as soft 12, have no square on the chart.
    child: outcome.ok || _problem.insurance || parseCell(_problem.cell) == null
        ? null
        : Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: _openChart,
              child: const Text('See the chart'),
            ),
          ),
  );
}

/// A run without its limit or time goal keeps its bests apart from timed runs.
DrillRun _runFor(DrillRun run, {required bool selfPaced}) =>
    !selfPaced || run.selfPaced || !run.level.timed
    ? run
    : DrillRun(
        id: run.id,
        level: run.level,
        system: run.system,
        variant: '${run.variant}-self',
        focus: run.focus,
      );

/// The dealer's card, the hand and, for deviations, the count.
class _Stimulus extends StatelessWidget {
  const _Stimulus({
    required this.problem,
    required this.rules,
    required this.deviations,
    required this.secondsLeft,
    required this.selfPaced,
  });
  final DecisionProblem problem;
  final GameRules rules;
  final bool deviations, selfPaced;
  final int? secondsLeft;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hand = problem.hand;
    final described = _capital(hand.describe);
    final screen = MediaQuery.sizeOf(context).height;
    final notes = [
      rules.summary,
      if (rules.decks <= 2) 'Multi-deck chart. Small differences apply.',
      if (_noChips(problem)) 'You have no chips left to double or split',
      if (selfPaced) 'Self-paced while your screen reader is on',
    ];
    // Read out as one sentence when the next hand comes up.
    Widget announced(Widget child) => !selfPaced
        ? child
        : LiveLabel(label: _situation(problem), child: child);
    return LayoutBuilder(
      builder: (context, box) {
        final width = min(
          box.maxWidth * 0.2,
          screen * 0.13,
        ).clamp(44.0, 88.0).toDouble();
        final hands = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: _Cards(
                    title: 'Dealer shows',
                    child: PlayingCardView(
                      card: problem.dealerUp,
                      width: width,
                    ),
                  ),
                ),
                const SizedBox(width: Space.m),
                Expanded(
                  flex: 3,
                  child: _Cards(
                    title: 'Your hand',
                    caption: described,
                    child: CardFan(
                      cards: hand.cards,
                      width: width,
                      semanticLabel: hand.cards.map((c) => c.spoken).join(', '),
                    ),
                  ),
                ),
              ],
            ),
            if (deviations) ...[
              const SizedBox(height: Space.m),
              if (problem.running case final running?) ...[
                _Count(running, 'Running count'),
                const SizedBox(height: Space.s),
                LabelValue('Decks left', formatDecks(problem.decksLeft!)),
                Text(
                  'Work out the true count and round it down.',
                  style: text.bodyMedium,
                ),
              ] else
                _Count(problem.trueCount!, 'True count'),
            ],
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Space.s),
            announced(hands),
            const SizedBox(height: Space.m),
            Text(
              problem.insurance ? 'Do you take insurance?' : 'What do you do?',
              style: text.titleMedium,
            ),
            if (secondsLeft case final seconds?)
              Text(
                seconds == 1 ? '1 second left' : '$seconds seconds left',
                style: text.bodyMedium!.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            const SizedBox(height: Space.xs),
            Text(
              notes.join('. '),
              style: text.bodySmall!.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A rail under its name. The rail already says the name to screen readers.
class _Count extends StatelessWidget {
  const _Count(this.value, this.label);
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(
        child: Text(label, style: Theme.of(context).textTheme.labelMedium),
      ),
      CountRail(value: value, label: label),
    ],
  );
}

class _Cards extends StatelessWidget {
  const _Cards({required this.title, required this.child, this.caption});
  final String title;
  final Widget child;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: text.labelMedium),
        const SizedBox(height: Space.xs),
        child,
        if (caption case final caption?) ...[
          const SizedBox(height: Space.xs),
          Text(caption, style: text.titleSmall),
        ],
      ],
    );
  }
}

String _capital(String s) => s[0].toUpperCase() + s.substring(1);

/// A pair that would be split if there were chips for it.
bool _noChips(DecisionProblem p) =>
    p.hand.isPair && !p.legal.contains(PlayerAction.split);

/// 'Dealer shows 10 of spades. You have 9 of clubs, 7 of hearts, hard 16. True
/// count +2.'
String _situation(DecisionProblem p) => [
  'Dealer shows ${p.dealerUp.spoken}.',
  'You have ${p.hand.cards.map((c) => c.spoken).join(', ')}, '
      '${p.hand.describe}.',
  if (p.running case final running?)
    'Running count ${signed(running)}, ${decksText(p.decksLeft!)} left.'
  else if (p.trueCount case final count?)
    'True count ${signed(count)}.',
  if (_noChips(p)) 'You have no chips left to double or split.',
].join(' ');

String _insuranceLabel(bool take) => take ? 'Take insurance' : 'No insurance';

String _answer(DecisionProblem p) =>
    p.insurance ? _insuranceLabel(p.insuranceAnswer) : p.advice.action.label;

/// 'Hard 16 against 10, true count +2'.
String _question(DecisionProblem p) {
  final up = p.dealerUp.rank.isAce ? 'an ace' : '${p.dealerUp.value}';
  final hand = p.insurance
      ? 'Insurance'
      : '${_capital(p.hand.describe)} against $up';
  final count = switch ((p.running, p.trueCount)) {
    (final running?, _) =>
      ', running count ${signed(running)}, '
          '${decksText(p.decksLeft!)} left',
    (_, final count?) => ', true count ${signed(count)}',
    _ => '',
  };
  return '$hand$count';
}

/// The answer, why, and for an index play the index and the count.
String _explain(DecisionProblem p, GameRules rules) {
  final count = p.trueCount;
  if (count == null) return '${_answer(p)}. ${p.advice.reason}';
  final counted = switch (p.running) {
    final running? =>
      '${signed(running)}\u00A0÷\u00A0${formatDecks(p.decksLeft!)}, rounded down, '
          'is a true count of ${signed(count)}',
    null => 'The count is ${signed(count)}',
  };
  if (p.insurance) {
    return 'Take insurance at ${signed(insuranceIndex)} or higher. $counted.';
  }
  final entry = p.entry;
  if (entry == null) {
    return '${_answer(p)}, as usual: this count does not change it. '
        '${p.advice.reason} $counted.';
  }
  final index = entry.index(h17: rules.hitSoft17);
  return '${entry.atOrAbove.label} at ${signed(index)} or higher, otherwise '
      '${entry.below.label.toLowerCase()}. $counted, '
      'so ${_answer(p).toLowerCase()}.';
}
