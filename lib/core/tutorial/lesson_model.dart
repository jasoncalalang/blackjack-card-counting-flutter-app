import 'dart:math';

import 'package:ace_count/core/bet_advice.dart';
import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/advisor.dart';
import 'package:ace_count/core/strategy/charts.dart';

const int coreLessonCount = 12;

class Lesson {
  const Lesson({
    required this.id,
    required this.number,
    required this.title,
    required this.summary,
    required this.minutes,
    this.bestAfter = const [],
    required this.steps,
    required this.quiz,
    required this.outcome,
    this.links = const [],
    this.optional = false,
    this.lessonTable = false,
    this.quizUntilRight = false,
  });
  final String id, title, summary;
  final int number, minutes;
  final List<String> bestAfter; // lesson ids, advisory
  final List<LessonStep> steps;
  final List<QuizItem> quiz; // exactly 5
  final String outcome; // 'What you can do now', one sentence
  final List<LaunchTarget> links;
  final bool optional;
  final bool
  lessonTable; // show the 'Lesson table: 6 decks, S17' chip (6 to 11)
  final bool quizUntilRight; // conduct_legal: re-ask missed items
}

class QuizItem {
  const QuizItem(this.step, {required this.review});
  final LessonStep step; // a question type
  final String review; // id of the step that teaches it
}

/// Where a lesson sends the learner to practise.
class LaunchTarget {
  const LaunchTarget.drill(this.label, DrillArgs this.drill) : table = null;
  const LaunchTarget.table(this.label, TablePreset this.table) : drill = null;
  final String label;
  final DrillArgs? drill;
  final TablePreset? table;
}

sealed class Exhibit {
  const Exhibit();
}

class CardsExhibit extends Exhibit {
  const CardsExhibit(
    this.cards, {
    this.showTags = false,
    this.showRunning = false,
  });
  final String cards; // 'Ks 5d'
  final bool showTags, showRunning;
}

class BarsExhibit extends Exhibit {
  const BarsExhibit(this.bars, {this.note});
  final List<({String label, double value, String text})> bars;
  final String? note;
}

class RailExhibit extends Exhibit {
  const RailExhibit(this.values);
  final List<int> values; // bead steps through these
}

class TrayExhibit extends Exhibit {
  const TrayExhibit(this.totalDecks, this.decksInTray);
  final int totalDecks;
  final double decksInTray;
}

class GridExhibit extends Exhibit {
  const GridExhibit(this.header, this.rows);
  final List<String> header;
  final List<List<String>> rows;
}

/// Ids are `<lesson id>.<slug>` and never change once released.
sealed class LessonStep {
  const LessonStep(this.id, this.title);
  final String id, title;
}

class ExplainStep extends LessonStep {
  const ExplainStep(
    super.id,
    super.title,
    this.body, {
    this.exhibit,
    this.callout = false,
    this.terms = const [],
    this.note,
  });
  final String body; // about 45 words at most; '\n\n' separates paragraphs
  final Exhibit? exhibit;
  final bool callout;
  final List<String> terms; // glossary ids shown as chips
  final String? note; // small print
}

class RevealItem {
  const RevealItem({this.cards = '', this.front = '', this.back = ''});
  final String cards,
      front,
      back; // empty back with cards: show the count of the cards
}

class RevealStep extends LessonStep {
  const RevealStep(
    super.id,
    super.title,
    this.body,
    this.items, {
    this.ordered = false,
  });
  final String body;
  final List<RevealItem> items;
  final bool ordered;
}

class ChoiceStep extends LessonStep {
  const ChoiceStep(
    super.id,
    super.title,
    this.prompt,
    this.options,
    this.correct,
    this.explanation, {
    this.cards = '',
    this.dealer = '',
    this.wrongNotes = const {},
    this.shuffle = true,
  });
  final String prompt, explanation, cards, dealer;
  final List<String> options;
  final int correct;
  final Map<int, String> wrongNotes; // option index -> feedback
  final bool shuffle; // false for numeric options
}

class TagStep extends LessonStep {
  const TagStep(
    super.id,
    super.title,
    this.cards, {
    this.note = '',
    this.system = CountingSystem.hiLo,
  });
  final String cards, note;
  final CountingSystem system;
}

class CountStep extends LessonStep {
  const CountStep(
    super.id,
    super.title,
    this.groups, {
    this.start = 0,
    this.showRunning = false,
    this.together = false,
    this.labels = const [],
    this.note = '',
    this.system = CountingSystem.hiLo,
  });
  final List<String> groups; // one entry unless dealt as hands
  final int start;
  final bool showRunning; // running total visible while dealing
  final bool together; // everything shown at once
  final List<String> labels; // 'Player 1', 'Dealer'
  final String note;
  final CountingSystem system;
}

class CancelStep extends LessonStep {
  const CancelStep(super.id, super.title, this.cards, {this.note = ''});
  final String cards, note;
}

class TrayStep extends LessonStep {
  const TrayStep(super.id, super.title, this.totalDecks, this.decksInTray);
  final int totalDecks;
  final double decksInTray;
}

class TrueCountStep extends LessonStep {
  const TrueCountStep(
    super.id,
    super.title,
    this.running,
    this.decksLeft, {
    this.totalDecks,
    this.note = '',
  });
  final int running;
  final double decksLeft;
  final int? totalDecks; // set: show a tray instead of the number of decks left
  final String note;
}

class DecisionCase {
  const DecisionCase(this.hand, this.up, {this._trueCount})
    : running = null,
      decksLeft = null;

  /// The learner works out the true count.
  const DecisionCase.counted(
    this.hand,
    this.up, {
    required int this.running,
    required double this.decksLeft,
  }) : _trueCount = null;
  final String hand, up;
  final int? _trueCount, running;
  final double? decksLeft;
  int? get trueCount =>
      running == null ? _trueCount : _lessonTrueCount(running!, decksLeft!);
}

class DecisionStep extends LessonStep {
  const DecisionStep(super.id, super.title, this.cases, {this.rule = ''});
  final List<DecisionCase> cases;
  final String rule; // before the hands in a lesson, after them in a quiz
}

class InsuranceStep extends LessonStep {
  const InsuranceStep(
    super.id,
    super.title,
    this.trueCounts, {
    this.hand = '',
    this.rule = '',
  });
  final List<int> trueCounts;
  final String hand, rule;
}

class BetStep extends LessonStep {
  const BetStep(
    super.id,
    super.title, {
    this.trueCount,
    this.running,
    this.decksLeft,
    this.note = '',
  });
  final int? trueCount, running; // either trueCount, or running with decksLeft
  final double? decksLeft;
  final String note;
}

class ChartStep extends LessonStep {
  const ChartStep(super.id, super.title, this.body, this.cells);
  final String body;
  final List<({ChartTable table, int row, int up})> cells;
}

sealed class Beat {
  const Beat();
}

class DealBeat extends Beat {
  const DealBeat(this.cards, {this.toDealer = false});
  final String cards;
  final bool toDealer;
}

class AskCountBeat extends Beat {
  const AskCountBeat();
}

class AskActionBeat extends Beat {
  const AskActionBeat();
}

class NoteBeat extends Beat {
  const NoteBeat(this.text);
  final String text;
}

/// Count and action answers are derived from the cards dealt so far. A
/// face-down dealer card is drawn until the dealer gets a second card.
class GuidedHandStep extends LessonStep {
  const GuidedHandStep(
    super.id,
    super.title,
    this.beats, {
    this.start = 0,
    this.decksLeft,
    this.betUnits = 1,
  });
  final List<Beat> beats;
  final int start, betUnits;
  final double? decksLeft; // set: action uses the true count
}

class LaunchStep extends LessonStep {
  const LaunchStep(super.id, super.title, this.body, this.target);
  final String body;
  final LaunchTarget target;
}

/// Quiz only. New question on every attempt.
class GeneratedCountStep extends LessonStep {
  const GeneratedCountStep(
    super.id,
    super.title, {
    required this.cards,
    this.pairs = false,
  });
  final int cards;
  final bool pairs; // groups of two
}

enum TagPool { low, neutral, ace, ten }

class GeneratedTagStep extends LessonStep {
  const GeneratedTagStep(super.id, super.title, this.pool);
  final TagPool pool;
}

/// Turns generated steps into CountStep or TagStep; returns others unchanged.
/// Count rule: real shuffled deck, |answer| <= 6, has a high and a low card.
LessonStep resolveStep(LessonStep step, Random random) => switch (step) {
  GeneratedCountStep() => _resolveCount(step, random),
  GeneratedTagStep() => _resolveTag(step, random),
  _ => step,
};

CountStep _resolveCount(GeneratedCountStep step, Random random) {
  while (true) {
    final cards = (PlayingCard.deck()..shuffle(random)).sublist(0, step.cards);
    final tags = [for (final c in cards) CountingSystem.hiLo.tag(c.rank)];
    final sum = tags.fold(0, (a, b) => a + b);
    if (sum.abs() > 6 || !tags.contains(1) || !tags.contains(-1)) continue;
    final size = step.pairs ? 2 : cards.length;
    final plus = tags.where((t) => t == 1).length;
    final minus = tags.where((t) => t == -1).length;
    return CountStep(
      step.id,
      step.title,
      [
        for (var i = 0; i < cards.length; i += size)
          cards.sublist(i, min(i + size, cards.length)).map(_code).join(' '),
      ],
      together: step.pairs,
      note:
          'Low cards: $plus. High cards: $minus. '
          '$plus take away $minus is ${signed(sum)}.',
    );
  }
}

TagStep _resolveTag(GeneratedTagStep step, Random random) {
  final (bool Function(Rank) inPool, note) = switch (step.pool) {
    TagPool.low => ((Rank r) => r.value <= 6, '2, 3, 4, 5 and 6 count +1.'),
    TagPool.neutral => (
      (Rank r) => r.value >= 7 && r.value <= 9,
      '7, 8 and 9 count 0.',
    ),
    TagPool.ace => (
      (Rank r) => r.isAce,
      'An ace is a high card in Hi-Lo: always \u22121.',
    ),
    TagPool.ten => ((Rank r) => r.isTen, '10, J, Q and K count \u22121.'),
  };
  final pool = [
    for (final c in PlayingCard.deck())
      if (inPool(c.rank)) c,
  ];
  final card = pool[random.nextInt(pool.length)];
  return TagStep(step.id, step.title, _code(card), note: note);
}

/// The text form that [PlayingCard.parse] reads, such as 'Th'.
String _code(PlayingCard card) =>
    '${card.rank == Rank.ten ? 'T' : card.rank.label}${card.suit.name[0]}';

int _lessonTrueCount(int running, double decksLeft) =>
    trueCount(running: running, cardsRemaining: cardsFromDecks(decksLeft));

/// Derived answers, all under GameRules.lesson and floor rounding.
int countAnswer(CountStep step) =>
    [for (final group in step.groups) ...PlayingCard.parseAll(group)]
        .fold(step.start, (sum, card) => sum + step.system.tag(card.rank));

int trueCountAnswer(TrueCountStep step) =>
    _lessonTrueCount(step.running, step.decksLeft);

PlayerAction decisionAnswer(DecisionCase c) {
  final hand = BlackjackHand(PlayingCard.parseAll(c.hand));
  return const StrategyAdvisor(GameRules.lesson)
      .advise(
        hand: hand,
        dealerUp: PlayingCard.parse(c.up).rank,
        legal: hand.cards.length == 2
            ? openingActions(hand, GameRules.lesson)
            : const {PlayerAction.hit, PlayerAction.stand},
        trueCount: c.trueCount,
      )
      .action;
}

/// Whether to take insurance at a Hi-Lo true count.
bool insuranceAnswer(int trueCount) =>
    const StrategyAdvisor(GameRules.lesson)
        .takeInsurance(system: CountingSystem.hiLo, trueCount: trueCount);

/// Units to bet. The step has a true count, or a running count and decks left.
int betAnswer(BetStep step) => adviseBet(
  system: CountingSystem.hiLo,
  rules: GameRules.lesson,
  trueCount: step.trueCount ?? _lessonTrueCount(step.running!, step.decksLeft!),
).units;
