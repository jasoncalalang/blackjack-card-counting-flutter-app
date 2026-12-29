import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

const _drill = LaunchTarget.drill(
  'Practise the running count',
  DrillArgs(DrillId.runningCount, level: 1, system: CountingSystem.hiLo),
);

const runningCountLesson = Lesson(
  id: 'running_count',
  number: 4,
  title: 'The running count',
  summary: 'Add up card values as they are dealt.',
  minutes: 6,
  bestAfter: ['card_values'],
  outcome: 'You can keep a running count from one shuffle to the next.',
  links: [_drill],
  steps: [
    ExplainStep(
      'running_count.add_up',
      'Add as you go',
      'Start at 0 after a shuffle. Add each card\'s value as you see it. The total so far is the running count.',
      exhibit: CardsExhibit(
        '4h Ks 6d 9c 3s',
        showTags: true,
        showRunning: true,
      ),
      terms: ['running_count'],
    ),
    CountStep(
      'running_count.first',
      'Your first count',
      ['Qd 8s 2c 5h Jh 6c'],
      showRunning: true,
      note: 'Three low cards and two high cards: +1.',
    ),
    ExplainStep(
      'running_count.below_zero',
      'Below zero',
      'The count often goes below zero. That is normal.\n\nA low card always moves it one step right: from −3 to −2.',
      exhibit: RailExhibit([-3, -2]),
    ),
    ChoiceStep(
      'running_count.below_check',
      'One step right',
      'The count is −3. A 5 is dealt. Now it is...',
      ['−4', '−2', '+2'],
      1,
      'A 5 is +1, and −3 + 1 = −2.',
      shuffle: false,
      wrongNotes: {
        0: 'That is one step left. A low card moves the count right, towards zero.',
        2: 'Right size, wrong side of zero. One step from −3 cannot cross it.',
      },
    ),
    CountStep('running_count.negative', 'Mostly high cards', [
      'Ah Td 7c Kh 3d Qs',
    ], note: 'Four high cards and one low card: −3. The 7 changes nothing.'),
    CountStep('running_count.longer', 'Ten cards', [
      '5s 2h 9h Kd 4c 6s 8d Ac 3h Js',
    ], note: 'Five low cards and three high cards: +2.'),
    ExplainStep(
      'running_count.carry',
      'New hand, same count',
      'You carry the number from hand to hand until the dealer shuffles. After a shuffle, go back to 0.',
      terms: ['shoe', 'cut_card'],
    ),
    CountStep(
      'running_count.carry_ex',
      'Carry on from +2',
      ['Tc 6h 2d 8c 4d'],
      start: 2,
      note: 'These cards add up to +2. Starting from +2, that makes +4.',
    ),
    ChoiceStep(
      'running_count.hole',
      'The face-down card',
      'The dealer has 7♥ showing and one card face down. What do you count now?',
      [
        'Only the 7, worth 0',
        'Both cards',
        'The 7, and guess that the other is a ten',
      ],
      0,
      'Count the face-down card, called the hole card, when it is turned over. Every card counts once: yours, other players\' and the dealer\'s.',
      dealer: '7h',
    ),
    ExplainStep(
      'running_count.lost',
      'Lost the count?',
      'Do not guess. Bet the minimum, play basic strategy, and start again at the next shuffle.\n\nIt happens to everyone.',
      terms: ['basic_strategy'],
    ),
    LaunchStep(
      'running_count.go_drill',
      'Try it with moving cards',
      'Ten rounds of ten cards, one at a time, at a gentle pace. It takes a few minutes.',
      _drill,
    ),
  ],
  quiz: [
    QuizItem(
      GeneratedCountStep('running_count.q1', 'Count these cards', cards: 6),
      review: 'running_count.first',
    ),
    QuizItem(
      GeneratedCountStep('running_count.q2', 'Count these cards', cards: 8),
      review: 'running_count.longer',
    ),
    QuizItem(
      CountStep(
        'running_count.q3',
        'Carry on from −1',
        ['Kd 9s 2c'],
        start: -1,
        note: 'The king takes it to −2, the 9 leaves it there and the 2 brings it back to −1.',
      ),
      review: 'running_count.carry_ex',
    ),
    QuizItem(
      ChoiceStep(
        'running_count.q4',
        'Back to 0',
        'When does the running count go back to 0?',
        ['After a shuffle', 'After each hand', 'When you change seat'],
        0,
        'Only a shuffle puts the dealt cards back. Until then the count carries on.',
      ),
      review: 'running_count.carry',
    ),
    QuizItem(
      ChoiceStep(
        'running_count.q5',
        'Losing track',
        'You lost track in the middle of the shoe. What is the best thing to do?',
        [
          'Bet the minimum and play basic strategy until the shuffle',
          'Guess +2 and carry on',
          'Raise your bet to catch up',
        ],
        0,
        'A guessed count is worse than none. Small bets keep it cheap until you can start again at 0.',
      ),
      review: 'running_count.lost',
    ),
  ],
);
