import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

const _drill = LaunchTarget.drill(
  'Practise deviations',
  DrillArgs(DrillId.deviations, level: 1, system: CountingSystem.hiLo),
);

const deviationsLesson = Lesson(
  id: 'deviations',
  number: 9,
  title: 'When the count changes the play',
  summary: 'A few close plays flip when the count is high or low.',
  minutes: 7,
  bestAfter: ['true_count', 'basic_strategy'],
  lessonTable: true,
  outcome: 'You know when to take insurance and which close plays to change.',
  links: [_drill],
  steps: [
    ExplainStep(
      'deviations.idea',
      'Close plays can flip',
      'Some close decisions change when the shoe is rich or poor. Each has an index: at that true count or higher, make the high-count play.\n\nThe standard Hi-Lo set has 22. This lesson covers six.',
      terms: ['index', 'deviation', 'illustrious_18', 'fab_4'],
    ),
    ExplainStep(
      'deviations.insurance_what',
      'What insurance really is',
      'Insurance is a side bet that the dealer\'s hole card is a ten. It pays 2:1, so it needs a ten more than one time in three.\n\nIn a fresh 6 deck shoe it is about 31%. That loses about 7% of the bet.',
      terms: ['insurance', 'hole_card'],
    ),
    InsuranceStep(
      'deviations.insurance_when',
      'Take insurance?',
      [2, 3],
      rule: 'Take insurance at +3 or higher. Your own hand does not matter, even a blackjack.',
    ),
    DecisionStep(
      'deviations.sixteen_ten',
      '16 against 10',
      [
        DecisionCase('Ts 6h', 'Kd', trueCount: -1),
        DecisionCase('Ts 6h', 'Kd', trueCount: 1),
      ],
      rule: 'The index is 0: stand above it, hit below it. This one is so close that at exactly 0 either play is fine.',
    ),
    DecisionStep('deviations.fifteen_ten', '15 against 10', [
      DecisionCase('9c 6d', 'Qs', trueCount: 3),
      DecisionCase('9c 6d', 'Qs', trueCount: 4),
    ], rule: 'The index is +4. Stand at +4 or higher, otherwise hit.'),
    DecisionStep(
      'deviations.twelves',
      '12 against 3 and 2',
      [
        DecisionCase('Tc 2d', '3h', trueCount: 1),
        DecisionCase('Tc 2d', '3h', trueCount: 2),
        DecisionCase('Tc 2d', '2s', trueCount: 2),
        DecisionCase('Tc 2d', '2s', trueCount: 3),
      ],
      rule: 'Stand on 12 against 3 at +2 or higher, and against 2 at +3 or higher.',
    ),
    DecisionStep(
      'deviations.low_side',
      '13 against 2',
      [
        DecisionCase('Jd 3s', '2c', trueCount: -1),
        DecisionCase('Jd 3s', '2c', trueCount: -2),
      ],
      rule: 'Indices work below zero too. 13 against 2 has index −1: stand at −1 or higher, hit below it.',
    ),
    ExplainStep(
      'deviations.now',
      'Use the count now',
      'For playing decisions, use the count at this moment. Include your own cards and the dealer\'s upcard.\n\nThe bet used the count from before the deal.',
      terms: ['upcard'],
    ),
    ExplainStep(
      'deviations.surrender_note',
      'Where surrender is offered',
      'Surrender comes first. 15 against 10: surrender at 0 or higher, otherwise hit. 16 against 10: surrender.\n\nThe stand indices apply when you can no longer surrender, for example after hitting.',
      terms: ['late_surrender'],
    ),
    ChoiceStep(
      'deviations.priority',
      'What comes first?',
      'You are still slow at basic strategy. What should you practise?',
      ['Basic strategy', 'All 22 deviations', 'Bigger bets'],
      0,
      'Bet sizing and error-free basic strategy earn far more than rare index plays in a shoe game.',
    ),
    LaunchStep(
      'deviations.go_drill',
      'Practise the switch',
      'The same hands at different counts. Play each one correctly.',
      _drill,
    ),
  ],
  quiz: [
    QuizItem(
      InsuranceStep(
        'deviations.q1',
        'You have a blackjack. Take insurance?',
        [4],
        hand: 'Ah Kd',
        rule: 'At +3 or higher insurance is a good bet, whatever your hand.',
      ),
      review: 'deviations.insurance_when',
    ),
    QuizItem(
      DecisionStep('deviations.q2', 'What do you do?', [
        DecisionCase('Ts 6h', 'Kd', trueCount: -3),
      ], rule: '16 against 10: hit below 0.'),
      review: 'deviations.sixteen_ten',
    ),
    QuizItem(
      DecisionStep('deviations.q3', 'What do you do?', [
        DecisionCase('Tc 2d', '3h', trueCount: 2),
      ], rule: '12 against 3: stand at +2 or higher.'),
      review: 'deviations.twelves',
    ),
    QuizItem(
      DecisionStep('deviations.q4', 'What do you do?', [
        DecisionCase('9c 6d', 'Qs', trueCount: 2),
      ], rule: '15 against 10: hit below +4.'),
      review: 'deviations.fifteen_ten',
    ),
    QuizItem(
      DecisionStep('deviations.q5', 'Divide, then play', [
        DecisionCase.counted('Tc 2d', '2s', running: 8, decksLeft: 2),
      ], rule: '+8 ÷ 2 = +4. 12 against 2: stand at +3 or higher.'),
      review: 'deviations.twelves',
    ),
  ],
);
