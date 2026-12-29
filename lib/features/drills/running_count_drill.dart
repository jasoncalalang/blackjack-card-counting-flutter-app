import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/diagnosis.dart';
import 'package:ace_count/core/drills/count_problems.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Cards go by at a set pace, then the learner gives the count.
class RunningCountDrill extends StatefulWidget {
  const RunningCountDrill({
    super.key,
    required this.run,
    required this.onFinished,
  });
  final DrillRun run;
  final DrillFinished onFinished;
  @override
  State<RunningCountDrill> createState() => _RunningCountDrillState();
}

enum _Phase { ready, flashing, asking, answered }

class _RunningCountDrillState extends State<RunningCountDrill>
    with WidgetsBindingObserver, DrillRunner<RunningCountDrill> {
  static const _slowest = Duration(milliseconds: 1500);

  late final CountProblemGenerator _generator;
  late RunningCountProblem _problem;
  _Phase _phase = _Phase.ready;
  int _index = 0;
  bool _paused = false;
  int? _value; // null until the learner sets one

  @override
  DrillRun get run => widget.run;
  @override
  DrillFinished get onFinished => widget.onFinished;

  List<PlayingCard> get _cards => [for (final g in _problem.groups) ...g];

  @override
  void onStart() {
    _generator = CountProblemGenerator(
      services.newRandom(),
      system: run.system,
      decks: services.settings.value.rules.decks,
    );
    runClock.start();
    _prepare();
  }

  void _prepare() {
    _problem = _generator.running(run.level);
    _phase = _Phase.ready;
    _index = 0;
    _paused = false;
    _value = null;
  }

  /// Coming back to cards already on the move would cost the count, so the
  /// learner restarts them.
  @override
  void onHalt() {
    if (_phase == _Phase.flashing && !run.selfPaced) _pause();
  }

  void _pause() {
    cancelTimer();
    _paused = true;
  }

  void _show() {
    _phase = _Phase.flashing;
    _paused = false;
    if (!run.selfPaced) after(run.level.interval ?? _slowest, _advance);
  }

  void _advance() => setState(() {
    if (_index + 1 < _problem.groups.length) {
      _index++;
      _show();
    } else {
      _phase = _Phase.asking;
      questionClock.restart();
    }
  });

  void _check() {
    questionClock.stop();
    final right = _value == _problem.answer;
    right ? Haptics.right(context) : Haptics.wrong(context);
    setState(() {
      _phase = _Phase.answered;
      session.record(right, questionClock.elapsed);
      if (!right) {
        mistakes.add(
          DrillMistake(
            'Round ${session.attempts}, ${_cards.length} cards '
            'from ${signed(_problem.start)}',
            signed(_problem.answer),
            signed(_value!),
          ),
        );
      }
    });
  }

  void _next() {
    if (session.attempts >= run.level.items) {
      finish(completed: true);
    } else {
      setState(_prepare);
    }
  }

  @override
  Widget build(BuildContext context) => DrillFrame(
    run: run,
    session: session,
    buttons: (_phase, _paused),
    onLeave: leave,
    trailing: _phase == _Phase.flashing && !run.selfPaced && !_paused
        ? IconButton(
            tooltip: 'Pause',
            onPressed: () => setState(_pause),
            icon: const Icon(Icons.pause),
          )
        : null,
    stimulus: switch (_phase) {
      _Phase.ready => _ready(context),
      _Phase.flashing => _flash(context),
      _Phase.asking || _Phase.answered => const SizedBox.shrink(),
    },
    feedback: _phase == _Phase.answered ? _feedback() : null,
    answers: switch (_phase) {
      _Phase.ready => DrillButton(
        'Show the cards',
        onPressed: () => setState(_show),
      ),
      _Phase.flashing when run.selfPaced => DrillButton(
        'Next',
        onPressed: _advance,
      ),
      _Phase.flashing when _paused => DrillButton(
        'Resume',
        onPressed: () => setState(_show),
      ),
      _Phase.flashing => const SizedBox.shrink(),
      _Phase.asking => _ask(),
      _Phase.answered => DrillButton(
        session.attempts >= run.level.items ? 'See results' : 'Next round',
        onPressed: _next,
      ),
    },
  );

  Widget _ready(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final level = run.level;
    final first = session.attempts == 0;
    final pace = run.selfPaced
        ? 'Self-paced while your screen reader is on.'
        : '${level.perFlash == 1 ? 'One' : '${level.perFlash}'} at a time, '
              '${formatSeconds(level.interval ?? _slowest, short: true)} each.';
    final intro = !_generator.startedNewShoe
        ? 'The same shoe goes on. Start from'
        : first || level.number < 4
        ? 'A new shoe. Start from'
        : 'The shoe was shuffled. Start again from';
    final start = signed(_problem.start);
    final cards = '${_cards.length} cards. $pace';
    // The button keeps the focus, so each new start has to be read out.
    return LiveLabel(
      label: 'Round ${session.attempts + 1}. $intro $start. $cards',
      child: Column(
        children: [
          Text(intro, textAlign: TextAlign.center, style: text.bodyLarge),
          Text(start, style: text.displayLarge),
          Text(cards, textAlign: TextAlign.center, style: text.bodyMedium),
        ],
      ),
    );
  }

  Widget _flash(BuildContext context) {
    final group = _problem.groups[_index];
    final seen = _index * run.level.perFlash + group.length;
    return LayoutBuilder(
      builder: (context, box) {
        final width = drillCardWidth(
          context,
          box.maxWidth,
          count: run.level.perFlash,
        );
        return Column(
          children: [
            LiveLabel(
              // The place tells two equal cards in a row apart.
              label: _paused
                  ? 'Face-down card'
                  : '${group.map((c) => c.spoken).join(', ')}. '
                        'Card $seen of ${_cards.length}',
              live: run.selfPaced,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: Space.m,
                children: [
                  for (final card in group)
                    PlayingCardView(
                      card: card,
                      width: width,
                      faceDown: _paused,
                    ),
                ],
              ),
            ),
            const SizedBox(height: Space.m),
            Text(
              _paused
                  ? 'Paused at card $seen of ${_cards.length}'
                  : 'Card $seen of ${_cards.length}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        );
      },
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

  Widget _feedback() {
    final answer = _problem.answer;
    if (_value == answer) {
      return FeedbackPanel(
        correct: true,
        message: 'The count is ${signed(answer)}.',
      );
    }
    final cards = _cards;
    final diagnosis = diagnoseCount(
      given: _value!,
      correct: answer,
      cards: cards,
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
        CountReplay(cards: cards, start: _problem.start, system: run.system),
      ],
    );
  }
}

/// Every card of a round with the count under it.
class CountReplay extends StatelessWidget {
  const CountReplay({
    super.key,
    required this.cards,
    required this.start,
    required this.system,
  });
  final List<PlayingCard> cards;
  final int start;
  final CountingSystem system;

  @override
  Widget build(BuildContext context) {
    final totals = <String>[];
    var count = start;
    for (final card in cards) {
      count += system.tag(card.rank);
      totals.add(signed(count));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'The count after each card, from ${signed(start)}',
          semanticsLabel: spokenText(
            'The count after each card, from ${signed(start)}',
          ),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: Space.s),
        CardStrip(cards: cards, captions: totals),
        const SizedBox(height: Space.l),
      ],
    );
  }
}
