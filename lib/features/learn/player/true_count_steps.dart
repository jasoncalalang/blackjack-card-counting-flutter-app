import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/diagnosis.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/exhibits.dart';
import 'package:ace_count/features/learn/player/step_frame.dart';
import 'package:ace_count/features/learn/player/two_tries.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// '1.33' or '2': at most two decimals.
String shortNumber(double v) =>
    v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

/// '−4 divided by 3 is −1.33. Round down to −2.'
String workedTrueCount(int running, double decksLeft, int answer) {
  final exact = trueCountExact(
    running: running,
    cardsRemaining: cardsFromDecks(decksLeft),
  );
  final shown = exact < 0
      ? '\u2212${shortNumber(-exact)}'
      : (exact > 0 ? '+${shortNumber(exact)}' : '0');
  final sum =
      '${signed(running)} divided by ${formatDecks(decksLeft)} is $shown';
  return exact == answer ? '$sum.' : '$sum. Round down to ${signed(answer)}.';
}

class TrayView extends StatefulWidget {
  const TrayView(this.step, {super.key});
  final TrayStep step;

  @override
  State<TrayView> createState() => _TrayViewState();
}

class _TrayViewState extends State<TrayView> with TwoTries {
  double? _value; // null until the learner sets one

  void _check() {
    final TrayStep(:totalDecks, :decksInTray) = widget.step;
    final left = totalDecks - decksInTray;
    final worked =
        '$totalDecks decks, less ${formatDecks(decksInTray)} in the tray, '
        'leaves ${formatDecks(left)}.';
    grade(
      _value == left,
      right: worked,
      hint: _value == decksInTray
          ? 'That is how much is in the tray. Take it away from '
                '$totalDecks to get what is left.'
          : 'Judge the height of the cards in the tray, then take that '
                'away from $totalDecks.',
      worked: worked,
    );
  }

  @override
  Widget build(BuildContext context) => StepFrame(
    title: widget.step.title,
    done: settled,
    exhibit: DeckTray(
      totalDecks: widget.step.totalDecks,
      decksInTray: widget.step.decksInTray,
    ),
    body: [
      Prose(
        'This is a ${widget.step.totalDecks} deck shoe. '
        'About how many decks are left to deal?',
      ),
    ],
    actions: DeckStepper(
      decks: _value ?? widget.step.totalDecks / 2,
      answered: _value != null,
      max: widget.step.totalDecks.toDouble(),
      onChanged: settled ? null : (v) => setState(() => _value = v),
    ),
    feedback: feedbackPanel(),
    tryAgain: tryAgain,
    primaryLabel: 'Check',
    needsAnswer: !settled,
    onPrimary: settled || _value == null ? null : _check,
  );
}

class TrueCountView extends StatefulWidget {
  const TrueCountView(this.step, {super.key});
  final TrueCountStep step;

  @override
  State<TrueCountView> createState() => _TrueCountViewState();
}

class _TrueCountViewState extends State<TrueCountView> with TwoTries {
  int? _value; // null until the learner sets one

  void _check() {
    final step = widget.step;
    final answer = trueCountAnswer(step);
    final worked = [
      'The true count is ${signed(answer)}.',
      // The note already walks through the sum; without one, show it here.
      step.note.isNotEmpty
          ? step.note
          : workedTrueCount(step.running, step.decksLeft, answer),
    ].join(' ');
    grade(
      _value == answer,
      right: worked,
      hint: _value == answer
          ? ''
          : diagnoseTrueCount(
              given: _value!,
              running: step.running,
              decksLeft: step.decksLeft,
              totalDecks: step.totalDecks?.toDouble(),
            ).message,
      worked: worked,
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final total = step.totalDecks;
    return StepFrame(
      title: step.title,
      done: settled,
      exhibit: total == null
          ? null
          : CountedExhibit(
              counts: [('Running count', signed(step.running))],
              child: DeckTray(
                totalDecks: total,
                decksInTray: total - step.decksLeft,
              ),
            ),
      figure: total != null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LabelValue('Running count', signed(step.running)),
                LabelValue('Decks left', formatDecks(step.decksLeft)),
              ],
            ),
      body: [
        Prose(
          total == null
              ? 'What is the true count?'
              : 'This is a $total deck shoe. Judge the decks left from the '
                    'tray, then work out the true count.',
        ),
        const RoundingNote(),
      ],
      actions: AskRail(
        value: _value,
        label: 'True count',
        onChanged: settled ? null : (v) => setState(() => _value = v),
      ),
      feedback: feedbackPanel(),
      tryAgain: tryAgain,
      primaryLabel: 'Check',
      needsAnswer: !settled,
      onPrimary: settled || _value == null ? null : _check,
    );
  }
}
