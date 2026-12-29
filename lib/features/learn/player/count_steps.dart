import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/diagnosis.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/exhibits.dart';
import 'package:ace_count/features/learn/player/step_frame.dart';
import 'package:ace_count/features/learn/player/two_tries.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Rail that always has room for [start] and for the cards that follow.
Widget countRail({
  required int? value,
  required int start,
  required ValueChanged<int>? onChanged,
}) => LessonRail(
  value: value,
  start: start,
  min: min(-20, start - 10),
  max: max(20, start + 10),
  label: 'Running count',
  onChanged: onChanged,
);

/// The rail in lessons. [value] is null until the learner sets one, so that
/// the starting position is never taken for an answer.
class LessonRail extends StatelessWidget {
  const LessonRail({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
    this.start = 0,
    this.min = -20,
    this.max = 20,
  });
  final int? value;
  final int start, min, max;
  final String label;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      AnswerRail(
        value: value ?? start,
        answered: value != null,
        min: min,
        max: max,
        label: label,
        onChanged: onChanged,
      ),
      if (value == null)
        ExcludeSemantics(
          child: Text(
            'Move the bead to your answer, or tap it for ${signed(start)}.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
    ],
  );
}

/// Why [given] is wrong, without giving the answer away.
String countHint({
  required int given,
  required int correct,
  required List<PlayingCard> cards,
  int start = 0,
  CountingSystem system = CountingSystem.hiLo,
}) {
  if (given == correct) return '';
  final diagnosis = diagnoseCount(
    given: given,
    correct: correct,
    cards: cards,
    start: start,
    system: system,
  );
  return diagnosis.kind == DiagnosisKind.replay
      ? 'Go through the cards again slowly, one at a time.'
      : diagnosis.message;
}

/// Cards are dealt by tapping, or shown all at once, then the learner sets
/// the running count.
class CountView extends StatefulWidget {
  const CountView(this.step, {super.key});
  final CountStep step;

  @override
  State<CountView> createState() => _CountViewState();
}

class _CountViewState extends State<CountView> with TwoTries {
  late final List<List<PlayingCard>> _groups = widget.step.groups
      .map(PlayingCard.parseAll)
      .toList();
  late final List<PlayingCard> _all = _groups.expand((g) => g).toList();

  /// What one tap deals: a hand when there are several, otherwise a card.
  late final List<List<PlayingCard>> _deals = _groups.length > 1
      ? _groups
      : [
          for (final card in _all) [card],
        ];
  int? _value;
  int _dealt = 1;

  bool get _asking => widget.step.together || _dealt > _deals.length;

  void _check() {
    final step = widget.step;
    final answer = countAnswer(step), given = _value!;
    final spoken = 'The count is ${signed(answer)}.';
    grade(
      given == answer,
      right: [spoken, if (step.note.isNotEmpty) step.note].join(' '),
      hint: countHint(
        given: given,
        correct: answer,
        cards: _all,
        start: step.start,
        system: step.system,
      ),
      worked: [
        '$spoken Follow it card by card.',
        if (step.note.isNotEmpty) step.note,
      ].join(' '),
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final together = step.together;
    final dealtCards = _deals.take(_dealt).expand((d) => d).toList();
    final startText = step.start == 0
        ? 'Start at 0.'
        : 'The count is already ${signed(step.start)}.';
    return StepFrame(
      title: step.title,
      done: settled,
      exhibit: together
          ? _Hands(groups: _groups, labels: step.labels)
          : _asking
          ? null
          : _Dealt(
              cards: _deals[_dealt - 1],
              label: step.labels.elementAtOrNull(_dealt - 1),
            ),
      body: [
        Prose(
          together
              ? '$startText What is the count after these cards?'
              : _asking
              ? 'That was the last card. What is the running count?'
              : '$startText Keep the count as the cards are dealt.',
        ),
        if (!_asking)
          Text(
            '${_groups.length > 1 ? 'Hand' : 'Card'} '
            '$_dealt of ${_deals.length}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
        if (!_asking && step.showRunning) ...[
          WorkedCount(
            cards: dealtCards,
            start: step.start,
            system: step.system,
          ),
          CountRail(
            value: runningTotals(
              dealtCards,
              start: step.start,
              system: step.system,
            ).last,
            label: 'Running count',
          ),
        ],
        if (showWorked)
          WorkedCount(cards: _all, start: step.start, system: step.system),
        if (_asking && !together && !settled && !StepHost.of(context).quiz)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => setState(() {
                _dealt = 1;
                _value = null;
              }),
              child: const Text('Deal the cards again'),
            ),
          ),
      ],
      actions: _asking
          ? countRail(
              value: _value,
              start: step.start,
              onChanged: settled ? null : (v) => setState(() => _value = v),
            )
          : null,
      feedback: _asking ? feedbackPanel() : null,
      needsAnswer: _asking && !settled,
      primaryLabel: _asking
          ? 'Check'
          : _dealt < _deals.length
          ? 'Next ${_groups.length > 1 ? 'hand' : 'card'}'
          : 'Enter the count',
      onPrimary: settled
          ? null
          : _asking
          ? (_value == null ? null : _check)
          : () => setState(() => _dealt++),
    );
  }
}

/// The cards from the latest tap.
class _Dealt extends StatelessWidget {
  const _Dealt({required this.cards, this.label});
  final List<PlayingCard> cards;
  final String? label;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label case final label?) ...[
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: Space.s),
        ],
        Semantics(
          liveRegion: true,
          child: CardFan(
            cards: cards,
            width: cardWidthFor(box.maxWidth, cards.length, max: 120),
            semanticLabel: spokenCards(cards),
          ),
        ),
      ],
    ),
  );
}

/// Every hand on the table at once.
class _Hands extends StatelessWidget {
  const _Hands({required this.groups, required this.labels});
  final List<List<PlayingCard>> groups;
  final List<String> labels;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Wrap(
      spacing: Space.xl,
      runSpacing: Space.l,
      children: [
        for (final (i, cards) in groups.indexed)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (labels.elementAtOrNull(i) case final label?) ...[
                ExcludeSemantics(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const SizedBox(height: Space.xs),
              ],
              CardFan(
                cards: cards,
                width: groups.length > 1
                    ? 60
                    : cardWidthFor(box.maxWidth, cards.length),
                semanticLabel: [
                  ?labels.elementAtOrNull(i),
                  spokenCards(cards),
                ].join(': '),
              ),
            ],
          ),
      ],
    ),
  );
}

/// Pair off low and high cards, then count what is left.
class CancelView extends StatefulWidget {
  const CancelView(this.step, {super.key});
  final CancelStep step;

  @override
  State<CancelView> createState() => _CancelViewState();
}

class _CancelViewState extends State<CancelView> with TwoTries {
  late final List<PlayingCard> _cards = PlayingCard.parseAll(widget.step.cards);
  final Set<int> _gone = {};
  int? _picked, _value;
  String _tip = 'Tap one low card and one high card to cancel them.';

  int _tag(int i) => CountingSystem.hiLo.tag(_cards[i].rank);

  Iterable<int> get _left => [
    for (var i = 0; i < _cards.length; i++)
      if (!_gone.contains(i)) i,
  ];

  bool get _paired =>
      !_left.any((i) => _tag(i) > 0) || !_left.any((i) => _tag(i) < 0);

  void _tap(int i) {
    Haptics.select(context);
    setState(() {
      final picked = _picked;
      if (_tag(i) == 0) {
        _tip =
            'The ${_cards[i].spoken} is worth 0. There is nothing to cancel.';
      } else if (picked == i) {
        _picked = null;
      } else if (picked == null) {
        _picked = i;
        _tip = _tag(i) > 0
            ? 'That is a low card. Now tap a high one.'
            : 'That is a high card. Now tap a low one.';
      } else if (_tag(picked) == _tag(i)) {
        _picked = i;
        _tip =
            'Those are both ${_tag(i) > 0 ? 'low' : 'high'}. '
            'Pick one of each.';
      } else {
        _gone.addAll([picked, i]);
        _picked = null;
        _tip = 'They add up to zero, so both can go.';
      }
    });
  }

  void _check() {
    final answer = runningTotals(_cards).last;
    final note = widget.step.note;
    grade(
      _value == answer,
      right: [
        '${signed(answer)} is left.',
        if (note.isNotEmpty) note,
      ].join(' '),
      hint: 'Add up only the cards still on the table.',
      worked: [
        'What is left adds up to ${signed(answer)}.',
        if (note.isNotEmpty) note,
      ].join(' '),
    );
  }

  @override
  Widget build(BuildContext context) => StepFrame(
    title: widget.step.title,
    done: settled,
    exhibit: Wrap(
      alignment: WrapAlignment.center,
      spacing: Space.m,
      runSpacing: Space.m,
      children: [
        for (final (i, card) in _cards.indexed)
          _gone.contains(i)
              ? Semantics(
                  label: '${card.spoken}, cancelled',
                  excludeSemantics: true,
                  child: Opacity(
                    opacity: 0.25,
                    child: PlayingCardView(card: card, width: 60),
                  ),
                )
              : PlayingCardView(
                  card: card,
                  width: 60,
                  selected: _picked == i,
                  tag: settled ? _tag(i) : null,
                  onTap: _paired ? null : () => _tap(i),
                ),
      ],
    ),
    body: [
      Semantics(
        liveRegion: true,
        child: Prose(
          _paired ? 'No more pairs. What do the cards left add up to?' : _tip,
        ),
      ),
    ],
    actions: _paired
        ? countRail(
            value: _value,
            start: 0,
            onChanged: settled ? null : (v) => setState(() => _value = v),
          )
        : null,
    needsAnswer: !settled,
    feedback: feedbackPanel(),
    primaryLabel: 'Check',
    onPrimary: _value != null && !settled ? _check : null,
  );
}
