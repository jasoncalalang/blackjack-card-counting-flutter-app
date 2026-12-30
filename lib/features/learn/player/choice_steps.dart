import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/exhibits.dart';
import 'package:ace_count/features/learn/player/step_frame.dart';
import 'package:ace_count/features/learn/player/two_tries.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class ChoiceView extends StatefulWidget {
  const ChoiceView(this.step, {super.key});
  final ChoiceStep step;

  @override
  State<ChoiceView> createState() => _ChoiceViewState();
}

class _ChoiceViewState extends State<ChoiceView> with TwoTries {
  late final List<int> _order = [
    for (var i = 0; i < widget.step.options.length; i++) i,
  ];
  int? _chosen;

  @override
  void initState() {
    super.initState();
    if (widget.step.shuffle) {
      _order.shuffle(AppScope.of(context).newRandom());
    }
  }

  void _choose(int shown) {
    // The same wrong answer twice is a double tap, not a second try.
    if (shown == _chosen) return;
    final step = widget.step;
    final option = _order[shown];
    setState(() => _chosen = shown);
    final answer = 'The answer is: ${step.options[step.correct]}.';
    final note = step.wrongNotes[option];
    grade(
      option == step.correct,
      right: step.explanation,
      hint: note ?? 'That is not it. Have another look.',
      worked: [?note, answer, step.explanation].join(' '),
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final cards = PlayingCard.parseAll(step.cards);
    final dealer = PlayingCard.parseAll(step.dealer);
    return StepFrame(
      title: step.title,
      done: settled,
      exhibit: cards.isEmpty && dealer.isEmpty
          ? null
          : dealer.isEmpty
          ? ExhibitView(CardsExhibit(step.cards))
          : _DealerAndCards(cards: cards, dealer: dealer),
      body: [
        Prose(step.prompt),
        OptionList(
          options: [for (final i in _order) step.options[i]],
          chosen: _chosen,
          correct: settled ? _order.indexOf(step.correct) : null,
          onChosen: settled ? null : _choose,
        ),
      ],
      feedback: feedbackPanel(),
      tryAgain: tryAgain,
    );
  }
}

/// The question may be about the total, so no totals are shown here.
class _DealerAndCards extends StatelessWidget {
  const _DealerAndCards({required this.cards, required this.dealer});
  final List<PlayingCard> cards, dealer;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.xl,
    runSpacing: Space.l,
    children: [
      for (final (who, hand) in [('Dealer', dealer), ('You', cards)])
        if (hand.isNotEmpty)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Text(who, style: Theme.of(context).textTheme.titleSmall),
              ),
              const SizedBox(height: Space.s),
              CardFan(
                cards: hand,
                hidden: hand == dealer && hand.length == 1 ? 1 : 0,
                width: 76,
                semanticLabel:
                    '$who: ${spokenCards(hand)}'
                    '${hand == dealer && hand.length == 1 ? ', one card face down' : ''}',
              ),
            ],
          ),
    ],
  );
}

/// One card at a time. A right answer moves straight on; answered cards line
/// up below with their values.
class TagView extends StatefulWidget {
  const TagView(this.step, {super.key});
  final TagStep step;

  @override
  State<TagView> createState() => _TagViewState();
}

class _TagViewState extends State<TagView> with TwoTries {
  late final List<PlayingCard> _cards = PlayingCard.parseAll(widget.step.cards);
  int _at = 0;
  int _wrong = 0; // answers in this step

  int _tag(int i) => widget.step.system.tag(_cards[i].rank);
  bool get _last => _at == _cards.length - 1;

  void _answer(int given) {
    final card = _cards[_at];
    final tag = _tag(_at);
    final fact = 'The ${card.spoken} is ${signed(tag)}.';
    final note = widget.step.note;
    if (given != tag) _wrong++;
    grade(
      given == tag,
      right: _last && note.isNotEmpty ? note : fact,
      hint: _hint(card),
      worked: _last && note.isNotEmpty ? '$fact $note' : fact,
      last: _last,
    );
    if (given == tag && !_last) _next();
  }

  String _hint(PlayingCard card) {
    if (widget.step.system != CountingSystem.hiLo) {
      return 'Not that one in ${widget.step.system.label}. Try again.';
    }
    if (card.rank.isAce) return 'In Hi-Lo an ace is a high card.';
    return 'Is it low (2 to 6), in the middle (7 to 9) or high (10 to ace)?';
  }

  void _next() => setState(() {
    _at++;
    nextQuestion();
  });

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final seen = settled ? _at + 1 : _at;
    return StepFrame(
      title: step.title,
      done: settled && _last,
      question: _at,
      exhibit: LiveLabel(
        label:
            '${_cards[_at].spoken}'
            '${settled ? ', ${signed(_tag(_at))}' : ''}',
        // The feedback says the value.
        live: !settled,
        child: CardSwap(
          question: _at,
          wrong: _wrong,
          child: PlayingCardView(
            card: _cards[_at],
            width: 120,
            tag: settled ? _tag(_at) : null,
            popTag: true,
          ),
        ),
      ),
      body: [
        Prose(
          'What is this card worth in ${step.system.label}?'
          '${_cards.length > 1 ? ' Card ${_at + 1} of ${_cards.length}.' : ''}',
        ),
        // Hi-Lo values are taught first. Another system is new here.
        if (!StepHost.of(context).quiz &&
            step.system != CountingSystem.hiLo &&
            step.note.isNotEmpty)
          Text(
            step.note,
            semanticsLabel: spokenText(step.note),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        if (seen > 0 && _cards.length > 1)
          CardStrip(
            cards: _cards.take(seen).toList(),
            captions: [for (var i = 0; i < seen; i++) signed(_tag(i))],
          ),
      ],
      actions: settled
          ? null
          : SignedChoiceBar(
              values: step.system.distinctTags,
              onChosen: _answer,
            ),
      feedback: feedbackPanel(),
      tryAgain: tryAgain,
      primaryLabel: 'Next card',
      onPrimary: settled && !_last ? _next : null,
    );
  }
}
