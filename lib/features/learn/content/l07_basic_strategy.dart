import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

const _drill = LaunchTarget.drill(
  'Practise basic strategy',
  DrillArgs(DrillId.basicStrategy, level: 1),
);

const basicStrategyLesson = Lesson(
  id: 'basic_strategy',
  number: 7,
  title: 'Basic strategy first',
  summary: 'The best play for each hand before you add the count.',
  minutes: 8,
  bestAfter: ['blackjack_basics'],
  lessonTable: true,
  outcome: 'You know the main rules of basic strategy and can read the chart.',
  links: [_drill],
  steps: [
    ExplainStep(
      'basic_strategy.why_first',
      'Learn this first',
      'Most of your decisions never change with the count. Basic strategy is the best play for each hand when you know nothing else.\n\nAt this table it cuts the house edge to roughly 0.4%.',
      terms: ['basic_strategy'],
    ),
    RevealStep(
      'basic_strategy.question_order',
      'Three questions, in order',
      'Ask these for every hand. Where surrender is offered, ask that first.',
      [
        RevealItem(
          front: 'Can I split?',
          back: 'Only with two cards of equal value.',
        ),
        RevealItem(
          front: 'Should I double?',
          back: 'Mostly with 9, 10, 11 and some soft hands.',
        ),
        RevealItem(
          front: 'Hit or stand?',
          back: 'It depends on your total and the dealer\'s card.',
        ),
      ],
      ordered: true,
    ),
    ExplainStep(
      'basic_strategy.dealer_weak',
      'Read the dealer\'s card',
      'Dealer 2 to 6 is weak and often busts.\n\nDealer 7 to ace is strong, so expect a good total.',
      terms: ['upcard'],
    ),
    ExplainStep(
      'basic_strategy.hard_table',
      'Hard hands at a glance',
      'With 17 or more, always stand. With 8 or less, always hit: one card cannot bust you.\n\nIn between, look at the dealer\'s card.',
      exhibit: GridExhibit(
        ['Your total', 'Best play', 'Otherwise'],
        [
          ['8 or less', 'Always hit', ''],
          ['9', 'Double against 3 to 6', 'Hit'],
          ['10', 'Double against 2 to 9', 'Hit'],
          ['11', 'Double against 2 to 10', 'Hit'],
          ['12', 'Stand against 4 to 6', 'Hit'],
          ['13 to 16', 'Stand against 2 to 6', 'Hit'],
          ['17 or more', 'Always stand', ''],
        ],
      ),
      terms: ['hard_hand'],
    ),
    DecisionStep('basic_strategy.hard_ends', 'The easy ones', [
      DecisionCase('Ts 7d', 'Kh'),
      DecisionCase('5c 3h', '6s'),
    ], rule: 'Hard 17 or more: always stand. Hard 8 or less: always hit.'),
    DecisionStep('basic_strategy.stiff', 'Hard 15', [
      DecisionCase('Ts 5h', '6d'),
      DecisionCase('Ts 5h', '7c'),
    ], rule: '13 to 16: stand against 2 to 6, hit against 7 or more.'),
    ChoiceStep(
      'basic_strategy.sixteen',
      'The hand everyone hates',
      'You have 16 against an 8. Hitting often busts. Why hit?',
      [
        'Standing loses even more often',
        'You are due a low card',
        'The dealer always has 20',
      ],
      0,
      'Both choices lose more than they win. Hitting loses less over time.',
      cards: '9s 7d',
      dealer: '8h',
      wrongNotes: {
        1: 'Cards are never due. Think about how often 16 wins if you stand.',
        2: 'Not always. But the dealer reaches 17 or more often enough to beat 16.',
      },
    ),
    DecisionStep('basic_strategy.twelve', 'Hard 12', [
      DecisionCase('Tc 2d', '4s'),
      DecisionCase('Tc 2d', '3h'),
    ], rule: '12 is the exception: stand only against 4, 5 and 6.'),
    DecisionStep(
      'basic_strategy.doubles',
      'Time to double?',
      [
        DecisionCase('6h 5c', '9d'),
        DecisionCase('6c 4s', 'Th'),
        DecisionCase('5d 4c', '3s'),
      ],
      rule: '11: double against 2 to 10. 10: double against 2 to 9. 9: double against 3 to 6. Otherwise hit.',
    ),
    ExplainStep(
      'basic_strategy.soft_table',
      'Soft hands at a glance',
      'One card cannot bust a soft hand, so you can be bolder. Double while the dealer is weak, more often as you go from A,2 up to A,7. A,8 and A,9 already win often enough, so stand.',
      exhibit: GridExhibit(
        ['Your hand', 'Double against', 'Otherwise'],
        [
          ['A,2 A,3', '5, 6', 'Hit'],
          ['A,4 A,5', '4 to 6', 'Hit'],
          ['A,6', '3 to 6', 'Hit'],
          ['A,7', '3 to 6', 'Stand against 2, 7, 8. Hit against 9, 10, A'],
          ['A,8 A,9', 'Never', 'Stand'],
        ],
      ),
      terms: ['soft_hand'],
    ),
    DecisionStep(
      'basic_strategy.soft',
      'Soft hands',
      [
        DecisionCase('Ah 7c', '9s'),
        DecisionCase('Ah 7c', '5h'),
        DecisionCase('Ad 6s', '7d'),
      ],
      rule: 'Soft 17 or less: never stand. Soft 18: double against 3 to 6, stand against 2, 7 and 8, otherwise hit.',
    ),
    ExplainStep(
      'basic_strategy.pair_table',
      'Pairs at a glance',
      'Split to turn one poor hand into two better ones, or to get more money out while the dealer is weak.',
      exhibit: GridExhibit(
        ['Your pair', 'Split against', 'Otherwise'],
        [
          ['A,A 8,8', 'Everything', 'Always split'],
          ['2,2 3,3 7,7', '2 to 7', 'Hit'],
          ['4,4', '5, 6', 'Hit'],
          ['5,5', 'Never', 'Play it as 10'],
          ['6,6', '2 to 6', 'Hit'],
          ['9,9', '2 to 9, but not 7', 'Stand'],
          ['10,10', 'Never', 'Stand'],
        ],
      ),
    ),
    DecisionStep(
      'basic_strategy.pairs',
      'Pairs',
      [
        DecisionCase('8s 8d', 'Tc'),
        DecisionCase('Ts Td', '6c'),
        DecisionCase('5h 5s', '8c'),
      ],
      rule: 'Always split aces and 8s. Never split 5s or tens, and play a pair of 5s as 10.',
    ),
    ChartStep(
      'basic_strategy.find_cell',
      'Read the chart',
      'Your hand is the row. The dealer\'s card is the column. Find each hand. Tap its square or use the menus, then check.',
      [
        (table: ChartTable.hard, row: 9, up: 2),
        (table: ChartTable.soft, row: 19, up: 6),
      ],
    ),
    ExplainStep(
      'basic_strategy.rules_change',
      'House rules change a few squares',
      'These plays change when the dealer hits soft 17. Check the table rules, then use the matching chart in Reference.',
      exhibit: GridExhibit(
        ['Your hand', 'S17', 'H17'],
        [
          ['11 against ace', 'Hit', 'Double'],
          ['A,7 against 2', 'Stand', 'Double'],
          ['A,8 against 6', 'Stand', 'Double'],
        ],
      ),
      terms: ['s17', 'h17', 'das'],
    ),
    ExplainStep(
      'basic_strategy.surrender',
      'When to surrender',
      'Some tables let you give up your first two cards for half the bet. It pays only when you would lose more than three hands in four.\n\nWhere it is offered, surrender these hands. Play all others as before.',
      exhibit: GridExhibit(
        ['Your hand', 'S17', 'H17'],
        [
          ['15', '10', '10, A'],
          ['16, not 8,8', '9, 10, A', '9, 10, A'],
          ['17', 'Never', 'A'],
          ['8,8', 'Never', 'A'],
        ],
      ),
      terms: ['late_surrender'],
      note: 'Hard hands only. The columns show the dealer\'s card.',
    ),
    LaunchStep(
      'basic_strategy.go_drill',
      'Build the habit',
      'Practise the plays until you do not have to think.',
      _drill,
    ),
  ],
  quiz: [
    QuizItem(
      DecisionStep('basic_strategy.q1', 'What do you do?', [
        DecisionCase('Kd 3c', '2h'),
      ], rule: '13 to 16: stand against 2 to 6.'),
      review: 'basic_strategy.stiff',
    ),
    QuizItem(
      DecisionStep(
        'basic_strategy.q2',
        'What do you do?',
        [DecisionCase('Ac 4h', '3d')],
        rule: 'Soft 15 cannot bust with one card, so hit. Double it only against 4, 5 and 6.',
      ),
      review: 'basic_strategy.soft_table',
    ),
    QuizItem(
      DecisionStep(
        'basic_strategy.q3',
        'What do you do?',
        [DecisionCase('9h 9d', '7s')],
        rule: 'Split 9s against 2 to 9, but not 7: the dealer is likely to have 17 and you already have 18.',
      ),
      review: 'basic_strategy.pair_table',
    ),
    QuizItem(
      DecisionStep('basic_strategy.q4', 'What do you do?', [
        DecisionCase('7c 3h', '9c'),
      ], rule: '10: double against 2 to 9.'),
      review: 'basic_strategy.doubles',
    ),
    QuizItem(
      DecisionStep('basic_strategy.q5', 'What do you do?', [
        DecisionCase('As Ad', 'Th'),
      ], rule: 'Always split aces. Each one starts a hand at 11.'),
      review: 'basic_strategy.pairs',
    ),
  ],
);
