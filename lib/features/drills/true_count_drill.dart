import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/diagnosis.dart';
import 'package:ace_count/core/drills/count_problems.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Running count and decks left to a true count. At level 5 the decks left
/// come from a picture of the discard tray, and the division is graded on the
/// learner's own estimate when that is within half a deck.
class TrueCountDrill extends StatefulWidget {
  const TrueCountDrill({
    super.key,
    required this.run,
    required this.onFinished,
  });
  final DrillRun run;
  final DrillFinished onFinished;
  @override
  State<TrueCountDrill> createState() => _TrueCountDrillState();
}

enum _Phase { decks, count, answered }

class _TrueCountDrillState extends State<TrueCountDrill>
    with WidgetsBindingObserver, DrillRunner<TrueCountDrill> {
  late final CountProblemGenerator _generator;
  late final TrueCountRounding _rounding;
  late TrueCountProblem _problem;
  _Phase _phase = _Phase.count;
  // Null until the learner sets them.
  double? _estimate;
  int? _value;

  @override
  DrillRun get run => widget.run;
  @override
  DrillFinished get onFinished => widget.onFinished;

  bool get _tray => run.level.number >= 5;
  double get _decks => _tray ? _estimate! : _problem.decksLeft;
  bool get _estimateOk =>
      !_tray || (_estimate! - _problem.decksLeft).abs() <= 0.5;
  int get _answer => _problem.answer(_rounding, estimate: _decks);
  bool get _right => _estimateOk && _value == _answer;

  @override
  void onStart() {
    final settings = services.settings.value;
    _rounding = settings.rounding;
    _generator = CountProblemGenerator(
      services.newRandom(),
      system: run.system,
      decks: settings.rules.decks,
    );
    runClock.start();
    _ask();
  }

  void _ask() {
    _problem = _generator.trueCount(run.level);
    _phase = _tray ? _Phase.decks : _Phase.count;
    _estimate = null;
    _value = null;
    questionClock.restart();
  }

  void _checkDecks() {
    if (_estimateOk) {
      setState(() => _phase = _Phase.count);
    } else {
      _record(
        '${_problem.totalDecks} decks, '
            '${formatDecks(_problem.totalDecks - _problem.decksLeft)} in the tray',
        '${formatDecks(_problem.decksLeft)} left',
        '${formatDecks(_estimate!)} left',
      );
    }
  }

  void _checkCount() => _record(
    'Running ${signed(_problem.running)}, ${decksText(_decks)} left',
    signed(_answer),
    signed(_value!),
  );

  void _record(String question, String answer, String given) {
    questionClock.stop();
    final right = _right;
    right ? Haptics.right(context) : Haptics.wrong(context);
    setState(() {
      _phase = _Phase.answered;
      session.record(right, questionClock.elapsed);
      if (!right) mistakes.add(DrillMistake(question, answer, given));
    });
  }

  void _next() {
    if (session.attempts >= run.level.items) {
      finish(completed: true);
    } else {
      setState(_ask);
    }
  }

  @override
  Widget build(BuildContext context) => DrillFrame(
    run: run,
    session: session,
    buttons: _phase,
    onLeave: leave,
    stimulus: _stimulus(context),
    feedback: _phase == _Phase.answered ? _feedback() : null,
    answers: switch (_phase) {
      _Phase.decks => Column(
        children: [
          const DrillQuestion('How many decks are left?'),
          DeckStepper(
            decks: _estimate ?? _problem.totalDecks / 2,
            answered: _estimate != null,
            max: _problem.totalDecks.toDouble(),
            onChanged: (v) => setState(() => _estimate = v),
          ),
          const SizedBox(height: Space.m),
          DrillButton(
            'Next',
            onPressed: _estimate == null ? null : _checkDecks,
          ),
        ],
      ),
      _Phase.count => Column(
        children: [
          const DrillQuestion('What is the true count?'),
          AskRail(
            value: _value,
            label: 'True count',
            onChanged: (v) => setState(() => _value = v),
          ),
          const SizedBox(height: Space.m),
          DrillButton('Check', onPressed: _value == null ? null : _checkCount),
        ],
      ),
      _Phase.answered => DrillButton(
        session.attempts >= run.level.items ? 'See results' : 'Next',
        onPressed: _next,
      ),
    },
  );

  Widget _stimulus(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = _problem;
    final showDecks = !_tray || _phase != _Phase.decks;
    Widget figure(String label, String value, String spoken) => MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: text.labelMedium),
          Text(value, semanticsLabel: spoken, style: text.displayMedium),
        ],
      ),
    );
    final tray = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DeckTray(
          totalDecks: p.totalDecks,
          decksInTray: p.totalDecks - p.decksLeft,
          labelled: !_tray,
        ),
        const SizedBox(height: Space.xs),
        Text('${p.totalDecks}-deck shoe', style: text.bodySmall),
      ],
    );
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.xl,
      runSpacing: Space.m,
      children: [
        // The question is about the tray, so nothing may push it off screen.
        if (!showDecks) tray,
        figure('Running count', signed(p.running), spokenSigned(p.running)),
        if (showDecks)
          figure(
            _tray ? 'Your decks left' : 'Decks left',
            formatDecks(_decks),
            formatDecks(_decks),
          ),
        if (showDecks) tray,
      ],
    );
  }

  Widget _feedback() {
    final p = _problem;
    if (!_estimateOk) {
      return FeedbackPanel(
        correct: false,
        message:
            'About ${formatDecks(p.totalDecks - p.decksLeft)} of '
            '${p.totalDecks} decks are in the tray, so '
            '${formatDecks(p.decksLeft)} are left. '
            'Within half a deck is close enough.',
      );
    }
    final working = _working();
    return FeedbackPanel(
      correct: _right,
      message: _right
          ? working
          : '${diagnoseTrueCount(given: _value!, running: p.running, decksLeft: _decks, totalDecks: p.totalDecks.toDouble(), rounding: _rounding).message} $working',
    );
  }

  /// '+7 ÷ 3.5 = +2.' or '+7 ÷ 3 = +2.33, rounded down to +2.'
  String _working() {
    final exact = trueCountExact(
      running: _problem.running,
      cardsRemaining: cardsFromDecks(_decks),
    );
    final sum = '${signed(_problem.running)} ÷ ${formatDecks(_decks)} = ';
    if (exact == exact.roundToDouble()) return '$sum${signed(_answer)}.';
    final how = _rounding == TrueCountRounding.floor
        ? 'rounded down to'
        : 'without the fraction';
    final digits = signed(double.parse(exact.toStringAsFixed(2)));
    return '$sum$digits, $how ${signed(_answer)}.';
  }
}
