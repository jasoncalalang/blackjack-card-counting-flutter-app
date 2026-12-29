import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/glossary.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/content/lessons.dart';
import 'package:ace_count/ui/app_text.dart';
import 'package:flutter_test/flutter_test.dart';

const _h = PlayerAction.hit;
const _s = PlayerAction.stand;
const _d = PlayerAction.doubleDown;
const _p = PlayerAction.split;

/// Hand-checked answers from the learning design. The app derives its own.
const _counts = {
  'running_count.first': 1,
  'running_count.negative': -3,
  'running_count.longer': 2,
  'running_count.carry_ex': 4,
  'running_count.q3': -1,
  'cancelling.cancel_a': 1,
  'cancelling.hands_a': 1,
  'cancelling.hands_b': -1,
  'cancelling.hands_c': 1,
  'cancelling.table_round': 0,
  'cancelling.big': 0,
  'cancelling.q1': 3,
  'cancelling.q2': 1,
  'cancelling.q5': 1,
  'at_the_table.q3': 1,
  'other_systems.ko_count': -18,
  'other_systems.q4': 2,
};

const _tags = {
  'card_values.tag_low': [1, 1, 1, 1, 1],
  'card_values.tag_high': [-1, -1, -1, -1, -1],
  'card_values.tag_neutral': [0, 0, 0],
  'card_values.edges': [1, 0, 0, -1, -1, 1],
  'card_values.mixed': [1, -1, 0, 1, -1, 0, 1, -1, 1, 0, -1, 1],
  'other_systems.ko': [1, 1, -1, 0, 1, -1],
  'other_systems.level_two': [2, 1, -2, -1, 0, 2],
  'other_systems.q1': [1],
  'other_systems.q5': [0],
};

const _trueCounts = {
  'true_count.tc_a': 2,
  'true_count.tc_b': -3,
  'true_count.tc_c': 2,
  'true_count.tc_d': 1,
  'true_count.q1': 2,
  'true_count.q2': -2,
  'true_count.q3': -2,
  'true_count.q4': 3,
};

const _trays = {'true_count.tray_a': 4.5, 'true_count.tray_b': 2.0};

const _bets = {
  'bet_sizing.bet_a': 4,
  'bet_sizing.bet_b': 2,
  'bet_sizing.trap': 1,
  'bet_sizing.q1': 6,
  'bet_sizing.q2': 1,
  'bet_sizing.q3': 6,
  'bet_sizing.q4': 8,
  'at_the_table.next_bet': 1,
  'at_the_table.later': 6,
  'at_the_table.q2': 2,
};

const _decisions = {
  'basic_strategy.hard_ends': [_s, _h],
  'basic_strategy.stiff': [_s, _h],
  'basic_strategy.twelve': [_s, _h],
  'basic_strategy.doubles': [_d, _h, _d],
  'basic_strategy.soft': [_h, _d, _h],
  'basic_strategy.pairs': [_p, _s, _d],
  'basic_strategy.q1': [_s],
  'basic_strategy.q2': [_h],
  'basic_strategy.q3': [_s],
  'basic_strategy.q4': [_d],
  'basic_strategy.q5': [_p],
  'deviations.sixteen_ten': [_h, _s],
  'deviations.fifteen_ten': [_h, _s],
  'deviations.twelves': [_h, _s, _h, _s],
  'deviations.low_side': [_s, _h],
  'deviations.q2': [_h],
  'deviations.q3': [_s],
  'deviations.q4': [_h],
  'deviations.q5': [_s],
};

const _insurance = {
  'deviations.insurance_when': [false, true],
  'deviations.q1': [true],
};

const _guided = {
  'at_the_table.hand_1': (
    counts: [1, 0],
    actions: [_s],
    player: 16,
    dealer: 23,
  ),
  'at_the_table.hand_2': (
    counts: [3, 2, 4],
    actions: [_d],
    player: 21,
    dealer: 22,
  ),
  'at_the_table.hand_3': (
    counts: [9, 8],
    actions: [_s],
    player: 16,
    dealer: 20,
  ),
};

BlackjackHand _hand(String cards) => BlackjackHand(PlayingCard.parseAll(cards));

int _sum(String cards, [CountingSystem system = CountingSystem.hiLo]) =>
    PlayingCard.parseAll(cards).fold(0, (n, c) => n + system.tag(c.rank));

int _tc(int running, double decks) =>
    trueCount(running: running, cardsRemaining: cardsFromDecks(decks));

String _describe(String cards) {
  final d = _hand(cards).describe;
  return d[0].toUpperCase() + d.substring(1);
}

/// Standard normal distribution function (Abramowitz and Stegun 26.2.17).
double _normal(double x) {
  if (x < 0) return 1 - _normal(-x);
  final t = 1 / (1 + 0.2316419 * x);
  final poly =
      t *
      (0.319381530 +
          t *
              (-0.356563782 +
                  t * (1.781477937 + t * (-1.821255978 + t * 1.330274429))));
  return 1 - exp(-x * x / 2) / sqrt(2 * pi) * poly;
}

const _edge = 0.01;
const _sd = 1.15;
int _behindPercent(int hands) =>
    (100 * _normal(-_edge * hands / (_sd * sqrt(hands)))).round();
int _ruinPercent(int bets) =>
    (100 * exp(-2 * _edge * bets / (_sd * _sd))).round();

double _blackjackChance(int aces, int tens, int cards) =>
    100 * aces * tens / (cards * (cards - 1) / 2);

/// The right option of every numeric choice, worked out by core.
final Map<String, String> _computedChoices = {
  'blackjack_basics.total_a': '${_hand('Kh 6c').total}',
  'blackjack_basics.soft_draw': _describe('As 6d 9c'),
  'blackjack_basics.dealer_play': 'The dealer, with ${_hand('6s Td 5h').total}',
  'blackjack_basics.q1': _describe('Ad 7s'),
  'blackjack_basics.q2': _describe('Ad 7s 8c'),
  'blackjack_basics.q3': formatChips(
    BlackjackPayout.threeToTwo.winnings(10 * chip),
  ),
  'card_values.q5': '2♣ and Q♥',
  'running_count.below_check': signed(-3 + _sum('5c')),
  'running_count.hole': 'Only the 7, worth ${signed(_sum('7h'))}',
  'true_count.wrong_way': signed(_tc(8, 6 - 2)),
  'bet_sizing.results':
      '${betAnswer(const BetStep('', '', trueCount: 0))} unit',
  'bankroll_risk.guess': 'About ${_behindPercent(100)}%',
  'at_the_table.shuffle': signed(CountingSystem.hiLo.initialRunningCount(6)),
  'other_systems.q2': signed(CountingSystem.ko.initialRunningCount(2)),
  'other_systems.q3': CountingSystem.values
      .singleWhere((s) => !s.usesTrueCount)
      .label,
};

/// Digits in the right option that are facts or comparisons, not sums.
const _notComputed = {
  'true_count.same_number', // more extra high cards per deck
  'bankroll_risk.ruin_check', // checked against _ruinPercent below
  'bankroll_risk.q2', // the agreed edge range, compared with AppText.edge
};

Iterable<LessonStep> _allSteps(Lesson l) => [
  ...l.steps,
  for (final q in l.quiz) q.step,
];

final _everyStep = [for (final l in lessons) ..._allSteps(l)];

T _step<T extends LessonStep>(String id) =>
    _everyStep.singleWhere((s) => s.id == id) as T;

final _terms = [
  for (final s in _everyStep.whereType<ExplainStep>())
    for (final term in s.terms) (s.id, term),
];

final _glossaryIds =
    ('running_count true_count decks_left shoe cut_card penetration hole_card '
            'upcard stiff_hand hard_hand soft_hand natural push s17 h17 das '
            'late_surrender insurance index deviation unit spread bankroll '
            'variance risk_of_ruin balanced unbalanced tag basic_strategy '
            'illustrious_18 fab_4 key_count bust')
        .split(' ');

bool _isQuestion(LessonStep s) => switch (s) {
  ExplainStep() || RevealStep() || LaunchStep() || GuidedHandStep() => false,
  _ => true,
};

String _note(LessonStep s) => switch (s) {
  ChoiceStep() => s.explanation,
  TagStep() => s.note,
  CountStep() => s.note,
  CancelStep() => s.note,
  TrueCountStep() => s.note,
  DecisionStep() => s.rule,
  InsuranceStep() => s.rule,
  BetStep() => s.note,
  _ => '',
};

/// Everything the learner can read in a step.
Iterable<String> _texts(LessonStep s) => [
  s.title,
  _note(s),
  ...switch (s) {
    ExplainStep() => [s.body, s.note ?? ''],
    RevealStep() => [
      s.body,
      for (final i in s.items) ...[i.front, i.back],
    ],
    ChoiceStep() => [s.prompt, ...s.options, ...s.wrongNotes.values],
    ChartStep() => [s.body],
    GuidedHandStep() => s.beats.whereType<NoteBeat>().map((b) => b.text),
    LaunchStep() => [s.body, s.target.label],
    _ => const <String>[],
  },
];

Iterable<String> _cardTexts(LessonStep s) => switch (s) {
  ExplainStep(exhibit: CardsExhibit(:final cards)) => [cards],
  RevealStep() => s.items.map((i) => i.cards),
  ChoiceStep() => [s.cards, s.dealer],
  TagStep() => [s.cards],
  CountStep() => s.groups,
  CancelStep() => [s.cards],
  DecisionStep() => [
    for (final c in s.cases) ...[c.hand, c.up],
  ],
  InsuranceStep() => [s.hand],
  GuidedHandStep() => s.beats.whereType<DealBeat>().map((b) => b.cards),
  _ => const [],
};

void main() {
  group('structure', () {
    test('13 lessons in order with the agreed ids', () {
      expect(lessons.map((l) => l.id), [
        'why_it_works',
        'blackjack_basics',
        'card_values',
        'running_count',
        'cancelling',
        'true_count',
        'basic_strategy',
        'bet_sizing',
        'deviations',
        'bankroll_risk',
        'at_the_table',
        'conduct_legal',
        'other_systems',
      ]);
      expect(lessons.map((l) => l.number), List.generate(13, (i) => i + 1));
      expect(lessons.where((l) => !l.optional), hasLength(coreLessonCount));
      expect(lessons.last.optional, isTrue);
      expect(lessons.where((l) => l.lessonTable).map((l) => l.number), [
        6,
        7,
        8,
        9,
        10,
        11,
      ]);
      expect(lessons.where((l) => l.quizUntilRight).map((l) => l.id), [
        'conduct_legal',
      ]);
      expect(lessonById('running_count')?.number, 4);
      expect(lessonById('nope'), isNull);
    });

    test('step ids are unique and start with the lesson id', () {
      expect(_everyStep.map((s) => s.id).toSet(), hasLength(_everyStep.length));
      for (final l in lessons) {
        for (final s in _allSteps(l)) {
          expect(s.id, matches('^${l.id}\\.[a-z0-9_]+\$'));
        }
      }
    });

    test('quizzes have five questions and point at a teaching step', () {
      for (final l in lessons) {
        expect(l.quiz, hasLength(5), reason: l.id);
        for (final q in l.quiz) {
          expect(_isQuestion(q.step), isTrue, reason: q.step.id);
          expect(l.steps.map((s) => s.id), contains(q.review));
        }
      }
    });

    test(
      'at most two explain steps in a row, and generated only in quizzes',
      () {
        for (final l in lessons) {
          var run = 0;
          for (final s in l.steps) {
            run = s is ExplainStep ? run + 1 : 0;
            expect(run, lessThanOrEqualTo(2), reason: s.id);
            expect(s, isNot(isA<GeneratedCountStep>()));
            expect(s, isNot(isA<GeneratedTagStep>()));
          }
        }
      },
    );

    test('titles do not number questions, which come in any order', () {
      for (final s in _everyStep) {
        expect(s.title, isNot(matches(r'^Question \d')), reason: s.id);
      }
      for (final s in _everyStep.whereType<RevealStep>()) {
        for (final item in s.items) {
          // The list numbers itself.
          expect(item.front, isNot(matches(r'^\d\. ')), reason: s.id);
        }
      }
    });

    test('the count for a deviation is never in the title', () {
      for (final s in _everyStep.whereType<DecisionStep>()) {
        expect(s.title, isNot(contains('count')), reason: s.id);
      }
    });

    test('hands that need an index come after the index lesson', () {
      final taught = lessonById('deviations')!.number;
      for (final l in lessons) {
        final uses = _allSteps(l).any(
          (s) =>
              (s is GuidedHandStep && s.decksLeft != null) ||
              (s is DecisionStep && s.cases.any((c) => c.trueCount != null)),
        );
        if (!uses || l.id == 'deviations') continue;
        expect(l.number, greaterThan(taught), reason: l.id);
        expect(l.bestAfter, contains('deviations'), reason: l.id);
      }
    });

    test('Hi-Lo lessons practise Hi-Lo whatever system is set', () {
      for (final l in lessons.where((l) => l.id != 'other_systems')) {
        for (final target in [
          ...l.links,
          for (final s in l.steps.whereType<LaunchStep>()) s.target,
        ]) {
          final drill = target.drill;
          if (drill == null || drill.id == DrillId.basicStrategy) continue;
          expect(drill.system, CountingSystem.hiLo, reason: l.id);
        }
      }
    });

    test('best after names only earlier lessons', () {
      for (final l in lessons) {
        for (final id in l.bestAfter) {
          expect(lessonById(id)!.number, lessThan(l.number));
        }
      }
    });

    test('terms are agreed glossary ids', () {
      for (final (step, term) in _terms) {
        expect(_glossaryIds, contains(term), reason: step);
      }
    });

    test('terms have a glossary entry', () {
      for (final (step, term) in _terms) {
        expect(glossaryById(term), isNotNull, reason: '$step: $term');
      }
    });

    test('launch targets match the outline', () {
      String name(LaunchTarget t) => t.drill == null
          ? t.table!.preset.name
          : '${t.drill!.id.name} ${t.drill!.level}';
      expect(
        {
          for (final s in _everyStep.whereType<LaunchStep>())
            s.id: name(s.target),
        },
        {
          'card_values.go_drill': 'cardFlash 1',
          'running_count.go_drill': 'runningCount 1',
          'cancelling.go_drill': 'runningCount 3',
          'true_count.go_drill': 'trueCount 1',
          'basic_strategy.go_drill': 'basicStrategy 1',
          'bet_sizing.go_table': 'bet',
          'deviations.go_drill': 'deviations 1',
          'at_the_table.go_table': 'followAlong',
        },
      );
      expect(lessonById('at_the_table')!.links.map((t) => t.table!.preset), [
        TablePreset.followAlong,
        TablePreset.count,
        TablePreset.bet,
        TablePreset.full,
      ]);
      expect(
        lessonById('other_systems')!.links.single.drill!.system,
        CountingSystem.ko,
      );
    });
  });

  group('copy', () {
    test('is present, short and free of placeholders', () {
      for (final l in lessons) {
        expect(l.summary, isNotEmpty);
        expect(l.outcome, endsWith('.'));
      }
      for (final s in _everyStep) {
        expect(s.title, isNotEmpty, reason: s.id);
        for (final t in _texts(s)) {
          expect(
            t,
            isNot(matches(RegExp('TODO|TBD|lorem', caseSensitive: false))),
          );
          expect(
            t,
            isNot(matches(RegExp(r'(^|[\s(])-\d'))),
            reason: '${s.id}: use the real minus sign',
          );
        }
        if (s is ExplainStep) {
          final words = s.body
              .replaceAll(AppText.help, '')
              .split(RegExp(r'\s+'));
          expect(words.length, lessThanOrEqualTo(50), reason: s.id);
        }
      }
    });

    test('every card code parses', () {
      for (final s in _everyStep) {
        for (final c in _cardTexts(s)) {
          expect(() => PlayingCard.parseAll(c), returnsNormally, reason: s.id);
        }
      }
    });

    test('every question explains its answer', () {
      for (final s in _everyStep.where(_isQuestion)) {
        // A tray or chart shows its own working; generated notes are checked
        // with the generators.
        if (s is TrayStep ||
            s is ChartStep ||
            s is GeneratedCountStep ||
            s is GeneratedTagStep) {
          continue;
        }
        expect(_note(s).trim(), isNotEmpty, reason: s.id);
      }
    });

    test('states the limits of the app', () {
      expect(_step<ExplainStep>('why_it_works.practice_only').callout, isTrue);
      expect(
        _step<ExplainStep>('conduct_legal.device').body,
        contains('NRS 465.075'),
      );
      expect(
        _step<ExplainStep>('bankroll_risk.real_life').body,
        contains(AppText.help),
      );
      expect(
        _step<ExplainStep>('conduct_legal.care').body,
        contains(AppText.help),
      );
      for (final text in [
        _step<ExplainStep>('why_it_works.honest').body,
        _step<ChoiceStep>('bankroll_risk.q2').options.first,
      ]) {
        expect(text, contains('0.5% to 1.5%'));
        expect(AppText.edge, contains('0.5% to 1.5%'));
      }
    });
  });

  group('derived answers match the hand-checked ones', () {
    Map<String, V> derive<T extends LessonStep, V>(V Function(T) f) => {
      for (final s in _everyStep.whereType<T>()) s.id: f(s),
    };

    test('counts', () {
      expect({
        ...derive<CountStep, int>(countAnswer),
        ...derive<CancelStep, int>((s) => _sum(s.cards)),
      }, _counts);
    });
    test('tags', () {
      expect(
        derive<TagStep, List<int>>(
          (s) => [
            for (final c in PlayingCard.parseAll(s.cards)) s.system.tag(c.rank),
          ],
        ),
        _tags,
      );
    });
    test('true counts', () {
      expect(derive<TrueCountStep, int>(trueCountAnswer), _trueCounts);
    });
    test('dividing by the tray is always a mistake that shows', () {
      final trays = _everyStep.whereType<TrueCountStep>().where(
        (s) => s.totalDecks != null,
      );
      expect(trays, isNotEmpty);
      for (final s in trays) {
        final tray = s.totalDecks! - s.decksLeft;
        expect(_tc(s.running, tray), isNot(trueCountAnswer(s)), reason: s.id);
      }
    });
    test('the soft and pair tables agree with the chart', () {
      Set<int> upcards(String text) {
        if (text == 'Everything') return {for (var u = 2; u <= 11; u++) u};
        if (text == 'Never') return {};
        final not = RegExp(r', but not (\d+)').firstMatch(text);
        final range = RegExp(r'^(\d+)(?: to (\d+)|, (\d+))').firstMatch(text)!;
        final from = int.parse(range[1]!);
        final to = int.parse(range[2] ?? range[3]!);
        return {for (var u = from; u <= to; u++) u}
          ..remove(int.tryParse(not?[1] ?? ''));
      }

      List<List<String>> rows(String id) =>
          (_step<ExplainStep>(id).exhibit! as GridExhibit).rows;
      for (final [hands, doubles, other] in rows('basic_strategy.soft_table')) {
        for (final hand in hands.split(' ')) {
          final total = 11 + int.parse(hand.split(',').last);
          for (var up = 2; up <= 11; up++) {
            final want = upcards(doubles).contains(up)
                ? 'D'
                : other.startsWith('Stand against')
                ? ({2, 7, 8}.contains(up) ? 'S' : 'H')
                : other[0];
            expect(
              chartCode(ChartTable.soft, total, up, GameRules.lesson)[0],
              want,
              reason: '$hand against $up',
            );
          }
        }
      }
      for (final [hands, splits, other] in rows('basic_strategy.pair_table')) {
        for (final hand in hands.split(' ')) {
          final card = hand.split(',').first;
          final value = card == 'A' ? 11 : int.parse(card);
          for (var up = 2; up <= 11; up++) {
            final code = chartCode(
              ChartTable.pair,
              value,
              up,
              GameRules.lesson,
            );
            final reason = '$hand against $up: $code';
            if (upcards(splits).contains(up)) {
              expect(code[0], 'P', reason: reason);
            } else if (value == 5) {
              expect(
                code,
                chartCode(ChartTable.hard, 10, up, GameRules.lesson),
                reason: reason,
              );
            } else {
              expect(code[0], other[0], reason: reason);
            }
          }
        }
      }
    });
    test('trays', () {
      expect(
        derive<TrayStep, double>((s) => s.totalDecks - s.decksInTray),
        _trays,
      );
    });
    test('bets', () {
      expect(derive<BetStep, int>(betAnswer), _bets);
    });
    test('decisions', () {
      expect(
        derive<DecisionStep, List<PlayerAction>>(
          (s) => s.cases.map(decisionAnswer).toList(),
        ),
        _decisions,
      );
    });
    test('insurance', () {
      expect(
        derive<InsuranceStep, List<bool>>(
          (s) => s.trueCounts.map(insuranceAnswer).toList(),
        ),
        _insurance,
      );
    });
    test('chart cells', () {
      expect(
        [
          for (final c in _step<ChartStep>('basic_strategy.find_cell').cells)
            chartCode(c.table, c.row, c.up, GameRules.lesson),
        ],
        ['H', 'S'],
      );
    });
    test('guided hands', () {
      expect(derive<GuidedHandStep, bool>((_) => true).keys, _guided.keys);
      for (final MapEntry(key: id, value: want) in _guided.entries) {
        final s = _step<GuidedHandStep>(id);
        var running = s.start;
        final player = <PlayingCard>[], dealer = <PlayingCard>[];
        final counts = <int>[], actions = <PlayerAction>[];
        for (final beat in s.beats) {
          switch (beat) {
            case DealBeat():
              final cards = PlayingCard.parseAll(beat.cards);
              (beat.toDealer ? dealer : player).addAll(cards);
              running += _sum(beat.cards);
            case AskCountBeat():
              counts.add(running);
            case AskActionBeat():
              String code(PlayingCard c) => '${c.rank.label}${c.suit.name[0]}';
              actions.add(
                decisionAnswer(
                  DecisionCase(
                    player.map(code).join(' '),
                    code(dealer.single),
                    trueCount: s.decksLeft == null
                        ? null
                        : _tc(running, s.decksLeft!),
                  ),
                ),
              );
            case NoteBeat():
              break;
          }
        }
        expect(counts, want.counts, reason: id);
        expect(actions, want.actions, reason: id);
        expect(BlackjackHand(player).total, want.player);
        expect(BlackjackHand(dealer).total, want.dealer);
      }
    });
    test('the bets and counts of lesson 11 link up', () {
      final hands = [
        _step<GuidedHandStep>('at_the_table.hand_1'),
        _step<GuidedHandStep>('at_the_table.hand_2'),
      ];
      final dealt = [
        for (final h in hands)
          for (final b in h.beats.whereType<DealBeat>()) b.cards,
      ].join(' ');
      final next = _step<BetStep>('at_the_table.next_bet');
      final seen = PlayingCard.parseAll(dealt).length;
      expect(next.note, contains('Only $seen cards'));
      expect(next.running, _sum(dealt));
      expect(
        cardsFromDecks(next.decksLeft!),
        estimatedCards(6 * 52 - seen, DeckEstimate.half),
      );
      final later = _step<BetStep>('at_the_table.later');
      final third = _step<GuidedHandStep>('at_the_table.hand_3');
      expect(third.start, later.running);
      expect(third.decksLeft, later.decksLeft);
      expect(third.betUnits, betAnswer(later));
      expect(_tc(9, 2.5), 3);
    });
  });

  group('choices', () {
    final choices = _everyStep.whereType<ChoiceStep>();
    test('have one right answer, and different options', () {
      for (final s in choices) {
        expect(s.options.length, inInclusiveRange(2, 4), reason: s.id);
        expect(s.options.toSet(), hasLength(s.options.length));
        expect(s.correct, inInclusiveRange(0, s.options.length - 1));
        expect(s.wrongNotes.keys, isNot(contains(s.correct)));
        for (final i in s.wrongNotes.keys) {
          expect(i, inInclusiveRange(0, s.options.length - 1));
        }
      }
    });

    test('numeric answers equal what core works out', () {
      for (final s in choices) {
        final right = s.options[s.correct];
        final computed = _computedChoices[s.id];
        if (computed != null) {
          expect(right, computed, reason: s.id);
          expect(s.options.where((o) => o == computed), hasLength(1));
        } else {
          expect(
            !right.contains(RegExp(r'\d')) || _notComputed.contains(s.id),
            isTrue,
            reason: '${s.id} needs a computed answer',
          );
        }
      }
      expect(choices.map((s) => s.id), containsAll(_computedChoices.keys));
      expect(choices.map((s) => s.id), containsAll(_notComputed));
    });

    test('the zero hand is the only one that adds up to zero', () {
      expect(_step<ChoiceStep>('card_values.q5').options, [
        '2♣ and Q♥',
        '7♥ and K♠',
        'A♦ and A♣',
      ]);
      expect([_sum('2c Qh'), _sum('7h Ks'), _sum('Ad Ac')], [0, -1, -2]);
    });

    test('hands in the story questions behave as described', () {
      expect(_hand('9c 9h 3d').total, greaterThan(20));
      expect(_hand('9c 9h 3d').isBust, isFalse);
      expect(
        decisionAnswer(const DecisionCase('9s 7d', '8h')),
        PlayerAction.hit,
      );
    });
  });

  group('worked examples', () {
    test('notes show the right sum', () {
      final sum = RegExp(r'([+−]\d+) ÷ (\d+(?:\.\d+)?)');
      for (final s in _everyStep) {
        final (int? running, double? decks) = switch (s) {
          TrueCountStep() => (s.running, s.decksLeft),
          BetStep() => (s.running, s.decksLeft),
          _ => (null, null),
        };
        if (running == null) continue;
        final m = sum.firstMatch(_note(s));
        expect(m, isNotNull, reason: s.id);
        expect(m![1], signed(running), reason: s.id);
        expect(m[2], formatDecks(decks!), reason: s.id);
        expect(_note(s), contains(signed(_tc(running, decks))), reason: s.id);
        if (s is BetStep) {
          expect(_note(s), contains('${betAnswer(s)} unit'), reason: s.id);
        }
      }
    });

    test('true count examples in the text', () {
      expect(_tc(6, 3), 2);
      expect(_tc(9, 4), 2);
      expect(_tc(-4, 3), -2);
      expect(
        trueCount(
          running: -4,
          cardsRemaining: cardsFromDecks(3),
          rounding: TrueCountRounding.truncate,
        ),
        -1,
      );
      expect(_tc(6, 1.5), 4);
      expect(_tc(8, 2), 4);
    });

    test('running examples', () {
      List<int> run(String cards) {
        var n = 0;
        return [
          for (final c in PlayingCard.parseAll(cards))
            n += CountingSystem.hiLo.tag(c.rank),
        ];
      }

      final shown =
          _step<ExplainStep>('running_count.add_up').exhibit! as CardsExhibit;
      expect(run(shown.cards), [1, 0, 1, 1, 2]);
      expect(
        [
          for (final i in _step<RevealStep>('cancelling.chunks').items)
            _sum(i.cards),
        ],
        [-2, 2, 0, 1, -1],
      );
      expect(
        [
          for (final g in _step<CountStep>('cancelling.table_round').groups)
            _sum(g),
        ],
        [0, 1, -2, 1],
      );
    });

    test('a deck has 20 low, 12 neutral and 20 high cards', () {
      final tags = PlayingCard.deck().map(
        (c) => CountingSystem.hiLo.tag(c.rank),
      );
      expect(
        [
          for (final t in [1, 0, -1]) tags.where((x) => x == t).length,
        ],
        [20, 12, 20],
      );
    });

    test('hands and payouts of lesson 2', () {
      expect(_hand('As 6d').describe, 'soft 17');
      expect(_hand('Ah Js').isBlackjack, isTrue);
      expect(BlackjackPayout.threeToTwo.winnings(10 * chip), 15 * chip);
      expect(BlackjackPayout.sixToFive.winnings(10 * chip), 12 * chip);
    });

    test('blackjack chances', () {
      final bars =
          _step<ExplainStep>('why_it_works.natural_chance').exhibit!
              as BarsExhibit;
      final want = [
        _blackjackChance(4, 16, 52),
        _blackjackChance(4, 16, 42),
        _blackjackChance(2, 8, 42),
      ];
      for (var i = 0; i < 3; i++) {
        expect(
          bars.bars[i].value.toStringAsFixed(1),
          want[i].toStringAsFixed(1),
        );
      }
    });

    test('insurance figures', () {
      const chance = 96 / 311; // the dealer's ace is out of the shoe
      expect((100 * chance).round(), 31);
      expect((100 * (3 * chance - 1)).round(), -7);
      final body = _step<ExplainStep>('deviations.insurance_what').body;
      expect(body, allOf(contains('31%'), contains('7%')));
    });

    test('swing, losing chance and ruin figures', () {
      expect((10 * _sd * sqrt(100)).round(), 115);
      final long =
          _step<ExplainStep>('bankroll_risk.long_run').exhibit! as BarsExhibit;
      expect(long.bars.map((b) => b.value), [
        for (final n in [100, 1000, 10000]) _behindPercent(n),
      ]);
      final ruin =
          _step<ExplainStep>('bankroll_risk.ruin').exhibit! as BarsExhibit;
      expect(ruin.bars.map((b) => b.value), [
        for (final n in [50, 100, 200]) _ruinPercent(n),
      ]);
    });

    test('bar text matches its value', () {
      for (final s in _everyStep.whereType<ExplainStep>()) {
        if (s.exhibit case BarsExhibit(:final bars)) {
          for (final b in bars) {
            final n = b.text
                .replaceAll('−', '-')
                .replaceAll(RegExp('[+%]'), '');
            expect(double.parse(n), b.value, reason: s.id);
          }
        }
      }
    });

    test('bet ramp table', () {
      final grid =
          _step<ExplainStep>('bet_sizing.ramp').exhibit! as GridExhibit;
      expect(grid.rows.map((r) => r.last), [
        for (var tc = 1; tc <= 5; tc++)
          '${betAnswer(BetStep('', '', trueCount: tc))}',
      ]);
    });

    test('house rule table', () {
      final grid =
          _step<ExplainStep>('basic_strategy.rules_change').exhibit!
              as GridExhibit;
      String play(String hand, int up, bool h17) {
        final rules = GameRules(hitSoft17: h17);
        final h = _hand(hand);
        return basicAction(h.key, up, openingActions(h, rules), rules).label;
      }

      expect(
        [for (final r in grid.rows) r.sublist(1)],
        [
          for (final (hand, up) in [('6h 5c', 11), ('Ah 7c', 2), ('As 8d', 6)])
            [play(hand, up, false), play(hand, up, true)],
        ],
      );
    });

    test('surrender table is complete', () {
      final grid =
          _step<ExplainStep>('basic_strategy.surrender').exhibit!
              as GridExhibit;
      String squares(ChartTable table, int row, bool h17) {
        final rules = GameRules(lateSurrender: true, hitSoft17: h17);
        final ups = [
          for (var up = 2; up <= 11; up++)
            if (chartCode(table, row, up, rules).startsWith('R'))
              up == 11 ? 'A' : '$up',
        ];
        return ups.isEmpty ? 'Never' : ups.join(', ');
      }

      const rows = {
        '15': (ChartTable.hard, 15),
        '16, not 8,8': (ChartTable.hard, 16),
        '17': (ChartTable.hard, 17),
        '8,8': (ChartTable.pair, 8),
      };
      expect(grid.rows, [
        for (final MapEntry(key: name, value: (table, row)) in rows.entries)
          [name, squares(table, row, false), squares(table, row, true)],
      ]);
      for (final table in ChartTable.values) {
        for (final row in chartRows(table)) {
          if (rows.containsValue((table, row))) continue;
          expect(squares(table, row, false), 'Never', reason: '$table $row');
          expect(squares(table, row, true), 'Never', reason: '$table $row');
        }
      }
    });

    test('hand three does not give the play away', () {
      final beats = _step<GuidedHandStep>('at_the_table.hand_3').beats;
      final ask = beats.indexWhere((b) => b is AskActionBeat);
      for (final note in beats.take(ask).whereType<NoteBeat>()) {
        expect(note.text, isNot(matches(RegExp(r'stand|hit|index|\d'))));
      }
    });

    test('KO start and system table', () {
      expect(CountingSystem.ko.initialRunningCount(6), -20);
      expect(
        _step<CountStep>('other_systems.ko_count').start,
        CountingSystem.ko.initialRunningCount(6),
      );
      final grid =
          _step<ExplainStep>('other_systems.compare').exhibit! as GridExhibit;
      expect(grid.header.skip(1), CountingSystem.values.map((s) => s.label));
      String yes(bool b) => b ? 'Yes' : 'No';
      final want = {
        for (final r in Rank.values)
          if (!r.isTen || r == Rank.ten)
            r.label: [for (final s in CountingSystem.values) signed(s.tag(r))],
        'Level': [for (final s in CountingSystem.values) '${s.level}'],
        'Balanced': [for (final s in CountingSystem.values) yes(s.isBalanced)],
        'True count': [
          for (final s in CountingSystem.values) yes(s.usesTrueCount),
        ],
      };
      expect({for (final r in grid.rows) r.first: r.sublist(1)}, want);
    });
  });
}
