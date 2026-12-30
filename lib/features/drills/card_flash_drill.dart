import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/count_problems.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// One or two cards, one tap for their value.
class CardFlashDrill extends StatefulWidget {
  const CardFlashDrill({
    super.key,
    required this.run,
    required this.onFinished,
  });
  final DrillRun run;
  final DrillFinished onFinished;
  @override
  State<CardFlashDrill> createState() => _CardFlashDrillState();
}

class _CardFlashDrillState extends State<CardFlashDrill>
    with WidgetsBindingObserver, DrillRunner<CardFlashDrill> {
  late final CountProblemGenerator _generator;
  late FlashProblem _problem;
  bool _answered = false;
  int? _given; // null after answering: out of time
  int _dealt = 0;

  @override
  DrillRun get run => widget.run;
  @override
  DrillFinished get onFinished => widget.onFinished;

  bool get _right => _answered && _given == _problem.answer;

  @override
  void onStart() {
    _generator = CountProblemGenerator(
      services.newRandom(),
      system: run.system,
      decks: services.settings.value.rules.decks,
    );
    runClock.start();
    _deal();
  }

  void _deal() {
    _problem = _generator.flash(run.level);
    _dealt++;
    _answered = false;
    _given = null;
    questionClock.restart();
    final limit = run.level.answerLimit;
    if (limit != null && !run.selfPaced) after(limit, () => _answer(null));
  }

  void _next() {
    if (session.attempts >= run.level.items) {
      finish(completed: true);
    } else {
      setState(_deal);
    }
  }

  void _answer(int? given) {
    if (_answered) return;
    cancelTimer();
    questionClock.stop();
    final right = given == _problem.answer;
    setState(() {
      _answered = true;
      _given = given;
      session.record(right, questionClock.elapsed);
      for (final card in _problem.cards) {
        _generator.recordFlash(card.rank, right);
      }
      if (!right) {
        mistakes.add(
          DrillMistake(
            _problem.cards.map((c) => c.label).join(' and '),
            signed(_problem.answer),
            given == null ? 'No answer in time' : signed(given),
          ),
        );
      }
    });
    if (right) {
      Haptics.right(context);
      if (!run.selfPaced) after(Motion.advance, _next);
    } else {
      Haptics.wrong(context);
    }
  }

  /// '10, J, Q, K and A count −1 in Hi-Lo.' For two cards, the sum.
  String _why() {
    final tags = [for (final c in _problem.cards) run.system.tag(c.rank)];
    if (tags.length > 1) {
      return '${[for (final (i, c) in _problem.cards.indexed) '${c.label} is ${signed(tags[i])}'].join(' and ')}, '
          'so together they are ${signed(_problem.answer)}.';
    }
    final same = [
      for (final r in Rank.values)
        if (run.system.tag(r) == tags.single) r.label,
    ];
    final last = same.removeLast();
    final list = same.isEmpty ? last : '${same.join(', ')} and $last';
    return '$list ${same.isEmpty ? 'counts' : 'count'} '
        '${signed(tags.single)} in ${run.system.label}.';
  }

  List<int> get _choices {
    final tags = run.system.distinctTags;
    if (run.level.perFlash == 1) return tags;
    return [
      for (
        var v = tags.first * run.level.perFlash;
        v <= tags.last * run.level.perFlash;
        v++
      )
        v,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _answered && (!_right || run.selfPaced);
    return DrillFrame(
      run: run,
      session: session,
      buttons: waiting,
      onLeave: leave,
      stimulus: LayoutBuilder(
        builder: (context, box) {
          final width = drillCardWidth(
            context,
            box.maxWidth,
            count: _problem.cards.length,
          );
          return Column(
            children: [
              LiveLabel(
                label: [
                  for (final card in _problem.cards) ...[
                    card.spoken,
                    if (_answered) signed(run.system.tag(card.rank)),
                  ],
                ].join(', '),
                // The feedback says the values.
                live: run.selfPaced && !_answered,
                child: CardSwap(
                  question: _dealt,
                  wrong: mistakes.length,
                  leaving: _right && !run.selfPaced && !halted,
                  // Two cards leave less room beside them.
                  travel: _problem.cards.length == 1 ? 72 : 44,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: Space.m,
                    children: [
                      for (final card in _problem.cards)
                        PlayingCardView(
                          card: card,
                          width: width,
                          tag: _answered ? run.system.tag(card.rank) : null,
                          popTag: true,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.l),
              // Holds its place, so nothing moves between quick answers.
              Visibility(
                maintainSize: true,
                maintainState: true,
                maintainAnimation: true,
                visible: _right && !run.selfPaced,
                child: const _RightMark(),
              ),
            ],
          );
        },
      ),
      feedback: waiting
          ? FeedbackPanel(
              correct: _right,
              title: _given == null ? 'Out of time' : null,
              message: _why(),
            )
          : null,
      answers: waiting
          ? DrillButton('Next', onPressed: _next)
          : Column(
              children: [
                DrillQuestion(
                  _problem.cards.length == 1
                      ? 'What does it count?'
                      : 'What do they add up to?',
                ),
                SignedChoiceBar(
                  values: _choices,
                  onChosen: _answered ? null : _answer,
                ),
              ],
            ),
    );
  }
}

class _RightMark extends StatelessWidget {
  const _RightMark();
  @override
  Widget build(BuildContext context) {
    final colour = AceColors.of(context).right;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.xs,
      children: [
        Icon(Icons.check_circle_outline, color: colour),
        Text(
          'Right',
          style: Theme.of(context).textTheme.titleSmall!
              .copyWith(color: colour),
        ),
      ],
    );
  }
}
