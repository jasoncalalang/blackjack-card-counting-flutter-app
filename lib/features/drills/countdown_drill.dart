import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/diagnosis.dart';
import 'package:ace_count/core/drills/count_problems.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/features/drills/running_count_drill.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// One deck, one card set aside. The clock runs from the first card turned to
/// the last, then the learner gives the count and works out the hidden card.
class CountdownDrill extends StatefulWidget {
  const CountdownDrill({
    super.key,
    required this.run,
    required this.onFinished,
  });
  final DrillRun run;
  final DrillFinished onFinished;
  @override
  State<CountdownDrill> createState() => _CountdownDrillState();
}

enum _Phase { ready, turning, asking, hidden, revealed }

class _CountdownDrillState extends State<CountdownDrill>
    with WidgetsBindingObserver, DrillRunner<CountdownDrill> {
  late final CountdownProblem _problem;
  _Phase _phase = _Phase.ready;
  int _index = 0;
  int? _value; // null until the learner sets one
  int? _guess; // index into _groups

  @override
  DrillRun get run => widget.run;
  @override
  DrillFinished get onFinished => widget.onFinished;

  bool get _last => _index == _problem.shown.length - 1;

  @override
  void onStart() {
    _problem = CountProblemGenerator(
      services.newRandom(),
      system: run.system,
      decks: 1,
    ).countdown();
  }

  void _turn() {
    switch (_phase) {
      case _Phase.ready:
        setState(() => _phase = _Phase.turning);
        runClock.start();
      case _Phase.turning when !_last:
        setState(() => _index++);
        if (_last) runClock.stop();
      case _Phase.turning:
        setState(() => _phase = _Phase.asking);
      case _:
        break;
    }
  }

  void _check() {
    final right = _value == _problem.answer;
    right ? Haptics.right(context) : Haptics.wrong(context);
    setState(() {
      _phase = _Phase.hidden;
      session.record(right, runClock.elapsed);
      if (!right) {
        mistakes.add(
          DrillMistake(
            'The count after 51 cards',
            signed(_problem.answer),
            signed(_value!),
          ),
        );
      }
    });
  }

  static const _groups = ['Low', 'Neutral', 'High'];

  /// Low cards add, high cards subtract.
  int get _hiddenGroup => 1 - run.system.tag(_problem.hidden.rank).sign;

  void _guessHidden(int i) {
    i == _hiddenGroup ? Haptics.right(context) : Haptics.wrong(context);
    setState(() {
      _guess = i;
      _phase = _Phase.revealed;
    });
  }

  Widget _guessButton(int i, String name) =>
      OutlinedButton(onPressed: () => _guessHidden(i), child: Text(name));

  @override
  Widget build(BuildContext context) {
    final cards = _problem.shown.length;
    final turning = _phase == _Phase.turning;
    return DrillFrame(
      run: run,
      session: session,
      buttons: (_phase, _last),
      // Once the count is given only the bonus question is left.
      onLeave: () => finish(completed: session.attempts > 0),
      progressText: turning ? '${_index + 1} of $cards' : '$cards cards',
      trailing: _phase == _Phase.ready
          ? null
          : ElapsedText(clock: runClock, running: runClock.running && !halted),
      stimulus: switch (_phase) {
        _Phase.ready || _Phase.turning => _deck(context),
        _Phase.asking => const SizedBox.shrink(),
        _Phase.hidden || _Phase.revealed => _hiddenCard(context),
      },
      feedback: switch (_phase) {
        _Phase.hidden => _countFeedback(),
        _Phase.revealed => _hiddenFeedback(),
        _ => null,
      },
      answers: switch (_phase) {
        _Phase.ready => DrillButton('Turn the first card', onPressed: _turn),
        _Phase.turning => DrillButton(
          _last ? 'Give the count' : 'Next card',
          onPressed: _turn,
        ),
        _Phase.asking => _ask(),
        _Phase.hidden => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const DrillQuestion('What kind of card is set aside?'),
            Flex(
              direction: largeText(context) ? Axis.vertical : Axis.horizontal,
              crossAxisAlignment: largeText(context)
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              spacing: Space.s,
              children: [
                for (final (i, name) in _groups.indexed)
                  if (largeText(context))
                    _guessButton(i, name)
                  else
                    Expanded(child: _guessButton(i, name)),
              ],
            ),
          ],
        ),
        _Phase.revealed => DrillButton(
          'See results',
          onPressed: () => finish(completed: true),
        ),
      },
    );
  }

  Widget _deck(BuildContext context) {
    final ready = _phase == _Phase.ready;
    final target = run.level.target;
    return LayoutBuilder(
      builder: (context, box) => Column(
        children: [
          // The button below does the same, so this stays out of semantics.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _turn,
            child: SizedBox(
              width: double.infinity,
              child: Center(
                heightFactor: 1,
                child: LiveLabel(
                  label: ready
                      ? 'Face-down card'
                      : _problem.shown[_index].spoken,
                  live: !ready && MediaQuery.accessibleNavigationOf(context),
                  child: PlayingCardView(
                    card: ready ? null : _problem.shown[_index],
                    width: drillCardWidth(context, box.maxWidth),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.m),
          Text(
            ready
                ? 'One card of this deck is set aside. Turn the other 51 and '
                      'keep the count, starting from ${signed(_problem.start)}. '
                      'The clock starts with the first card'
                      '${target == null ? '.' : ': aim for ${formatSeconds(target, short: true)} or less.'}'
                : _last
                ? 'That was the last card. The clock has stopped.'
                : 'Tap the card or the button to turn the next one.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _ask() {
    final (min, max) = countRange(run.system, _problem.start, _problem.answer);
    return Column(
      children: [
        const DrillQuestion('What is the count?'),
        AskRail(
          value: _value,
          start: _problem.start,
          min: min,
          max: max,
          label: 'Running count',
          onChanged: (v) => setState(() => _value = v),
        ),
        const SizedBox(height: Space.m),
        DrillButton('Check', onPressed: _value == null ? null : _check),
      ],
    );
  }

  Widget _hiddenCard(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Center(
      heightFactor: 1,
      child: PlayingCardView(
        card: _phase == _Phase.revealed ? _problem.hidden : null,
        width: drillCardWidth(context, box.maxWidth) / 2,
      ),
    ),
  );

  Widget _countFeedback() {
    final answer = _problem.answer;
    if (_value == answer) {
      return FeedbackPanel(
        correct: true,
        message:
            'The count is ${signed(answer)}, '
            'in ${formatSeconds(runClock.elapsed)}.',
      );
    }
    final diagnosis = diagnoseCount(
      given: _value!,
      correct: answer,
      cards: _problem.shown,
      start: _problem.start,
      system: run.system,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FeedbackPanel(
          correct: false,
          message:
              'The count is ${signed(answer)}, you said ${signed(_value!)}. '
              '${diagnosis.message}',
        ),
        const SizedBox(height: Space.l),
        CountReplay(
          cards: _problem.shown,
          start: _problem.start,
          system: run.system,
        ),
      ],
    );
  }

  Widget _hiddenFeedback() {
    final tag = run.system.tag(_problem.hidden.rank);
    final full = _problem.start + run.system.fullDeckSum;
    return FeedbackPanel(
      key: const ValueKey('hidden'),
      correct: _guess == _hiddenGroup,
      message:
          'All 52 cards end at ${signed(full)}. These 51 ended at '
          '${signed(_problem.answer)}, so the missing card counts '
          '${signed(tag)}. It is the ${_problem.hidden.label}.',
    );
  }
}
