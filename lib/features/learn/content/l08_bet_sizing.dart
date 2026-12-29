import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

const _table = LaunchTarget.table(
  'Size your bets',
  TableArgs(TablePreset.bet, system: CountingSystem.hiLo),
);

const betSizingLesson = Lesson(
  id: 'bet_sizing',
  number: 8,
  title: 'Sizing your bets',
  summary: 'Bet small when the count is poor and more when it is good.',
  minutes: 5,
  bestAfter: ['true_count'],
  lessonTable: true,
  outcome: 'You can turn a true count into a bet.',
  links: [_table],
  steps: [
    ExplainStep(
      'bet_sizing.edge_moves',
      'The edge moves',
      'Each +1 of true count is worth about half a percent to you.\n\nAt this table you are roughly level near +1 and ahead from +2.',
      exhibit: BarsExhibit([
        (label: 'True 0', value: -0.5, text: '−0.5%'),
        (label: 'True +1', value: 0, text: '0%'),
        (label: 'True +2', value: 0.5, text: '+0.5%'),
        (label: 'True +3', value: 1, text: '+1%'),
        (label: 'True +4', value: 1.5, text: '+1.5%'),
      ], note: 'A rule of thumb. The real figures depend on the rules.'),
      terms: ['true_count'],
    ),
    ChoiceStep(
      'bet_sizing.small_when_bad',
      'A poor shoe',
      'The true count is −2. How much do you bet?',
      [
        'The minimum',
        'The usual middle amount',
        'Double, because a win is due',
      ],
      0,
      'The house is ahead here, so risk as little as you can.',
      wrongNotes: {
        1: 'The odds are worse than usual. Why pay more to play them?',
        2: 'Wins are never due. Only the cards that are left matter.',
      },
    ),
    ExplainStep(
      'bet_sizing.ramp',
      'A simple bet ramp',
      'This is the ramp we practise with. Take 1 off the true count, then double it.\n\nNever bet less than 1 unit or more than 8.',
      exhibit: GridExhibit(
        ['True count', 'Units'],
        [
          ['+1 or less', '1'],
          ['+2', '2'],
          ['+3', '4'],
          ['+4', '6'],
          ['+5 or more', '8'],
        ],
      ),
      terms: ['unit', 'spread'],
    ),
    ExplainStep(
      'bet_sizing.unit',
      'What is a unit?',
      'A unit is your smallest bet. If a unit is 10 chips, 4 units is 40 chips.',
      terms: ['unit'],
    ),
    BetStep(
      'bet_sizing.bet_a',
      'Place your bet',
      trueCount: 3,
      note: 'Take 1 off +3 to get 2, then double it: 4 units.',
    ),
    BetStep(
      'bet_sizing.bet_b',
      'Divide first',
      running: 10,
      decksLeft: 4,
      note: '+10 ÷ 4 = 2.5, so the true count is +2. That is 2 units.',
    ),
    BetStep(
      'bet_sizing.trap',
      'Early in the shoe',
      running: 5,
      decksLeft: 5.5,
      note: '+5 ÷ 5.5 is less than 1, so the true count is 0. That is 1 unit. A big-looking running count early in the shoe means little.',
    ),
    ChoiceStep(
      'bet_sizing.timing',
      'Which count?',
      'Which count sets the bet?',
      [
        'The count before the cards are dealt',
        'The count after you see your hand',
        'The count from the last shoe',
      ],
      0,
      'You bet before the deal, so that is the only count you have. Later you play the hand with the newer count.',
    ),
    ChoiceStep(
      'bet_sizing.results',
      'Four losses',
      'You lost four hands in a row. The true count is 0. What do you bet?',
      ['1 unit', '4 units', '8 units, to win it back'],
      0,
      'The cards do not know what you lost. At a true count of 0 the bet is 1 unit.',
      shuffle: false,
    ),
    LaunchStep(
      'bet_sizing.go_table',
      'Bet at the practice table',
      'You keep the count and choose the bets.',
      _table,
    ),
  ],
  quiz: [
    QuizItem(
      BetStep(
        'bet_sizing.q1',
        'How many units?',
        trueCount: 4,
        note: 'Take 1 off +4 to get 3, then double it: 6 units.',
      ),
      review: 'bet_sizing.ramp',
    ),
    QuizItem(
      BetStep(
        'bet_sizing.q2',
        'How many units?',
        trueCount: -1,
        note: 'At +1 or less, bet the minimum: 1 unit.',
      ),
      review: 'bet_sizing.small_when_bad',
    ),
    QuizItem(
      BetStep(
        'bet_sizing.q3',
        'How many units?',
        running: 12,
        decksLeft: 3,
        note: '+12 ÷ 3 = +4. That is 6 units.',
      ),
      review: 'bet_sizing.bet_b',
    ),
    QuizItem(
      BetStep(
        'bet_sizing.q4',
        'How many units?',
        running: 9,
        decksLeft: 1.5,
        note: '+9 ÷ 1.5 = +6. The ramp would give 10, but it stops at 8 units.',
      ),
      review: 'bet_sizing.ramp',
    ),
    QuizItem(
      ChoiceStep(
        'bet_sizing.q5',
        'When to bet more',
        'Raise your bet when...',
        ['The true count rises', 'You are losing', 'You are winning'],
        0,
        'Only the count tells you the odds have changed. Past results do not.',
      ),
      review: 'bet_sizing.results',
    ),
  ],
);
