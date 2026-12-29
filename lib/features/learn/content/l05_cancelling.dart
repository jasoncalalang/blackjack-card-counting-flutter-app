import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

const _drill = LaunchTarget.drill(
  'Practise counting pairs',
  DrillArgs(DrillId.runningCount, level: 3, system: CountingSystem.hiLo),
);

const cancellingLesson = Lesson(
  id: 'cancelling',
  number: 5,
  title: 'Cancelling pairs',
  summary: 'Read groups of cards at a glance instead of one by one.',
  minutes: 5,
  bestAfter: ['running_count'],
  outcome: 'You can count a whole table of hands by cancelling pairs.',
  links: [_drill],
  steps: [
    ExplainStep(
      'cancelling.idea',
      'High plus low is zero',
      'A high card and a low card add up to zero. See them together and skip both.',
      exhibit: CardsExhibit('Kh 5c', showTags: true),
    ),
    CancelStep(
      'cancelling.cancel_a',
      'Clear the pairs',
      '5c Kh 3d Qd 9s 6c',
      note: 'Two pairs go. The 9 is zero. One low card is left: +1.',
    ),
    RevealStep(
      'cancelling.chunks',
      'Shapes to know on sight',
      'Most two-card hands are one of these shapes. Say the value, then tap to check.',
      [
        RevealItem(cards: 'Ks Jh', front: 'Two high'),
        RevealItem(cards: '4d 6s', front: 'Two low'),
        RevealItem(cards: 'Ad 5h', front: 'High and low'),
        RevealItem(cards: '8h 3s', front: 'Neutral and low'),
        RevealItem(cards: '9c Qs', front: 'Neutral and high'),
      ],
    ),
    ChoiceStep(
      'cancelling.order',
      'Does the pairing matter?',
      'Does it matter which high card you cancel with which low card?',
      [
        'No, only the total matters',
        'Yes, they must be the same suit',
        'Yes, they must be in the same hand',
      ],
      0,
      'Every low card is +1 and every high card is −1, so any pair makes zero. Cancel across hands too.',
    ),
    CountStep(
      'cancelling.hands_a',
      'All at once',
      ['2c 3h Kc 8h'],
      together: true,
      note: 'One low card cancels the king. The other is left: +1.',
    ),
    CountStep(
      'cancelling.hands_b',
      'Again',
      ['Td Ah 4s 7d'],
      together: true,
      note: 'The 4 cancels one high card. The other is left: −1.',
    ),
    CountStep(
      'cancelling.hands_c',
      'Six cards',
      ['5d 6d 3c Qh Jd 9h'],
      together: true,
      note: 'Three low, two high, one neutral: +1.',
    ),
    CountStep(
      'cancelling.table_round',
      'A full table',
      ['Kd 6h', '9c 2s', 'Ad Ts', '5h'],
      together: true,
      labels: ['Player 1', 'Player 2', 'Player 3', 'Dealer'],
      note: 'Scan hand by hand: 0, +1, −2, +1. Together that is 0.',
    ),
    ExplainStep(
      'cancelling.when',
      'When to look',
      'In a real game, two cards per hand appear quickly. Wait until each player has two cards, then scan them as pairs.\n\nAdd later cards one at a time.',
    ),
    CancelStep(
      'cancelling.big',
      'Twelve cards',
      'Kc 5h 2d Js 8s Ad 6c 3s Tc 9d 4h Qh',
      note: 'Five low cards cancel five high cards. The 8 and 9 are zero.',
    ),
    LaunchStep(
      'cancelling.go_drill',
      'Now with moving pairs',
      'Ten rounds of twenty cards, two at a time. It takes a few minutes.',
      _drill,
    ),
  ],
  quiz: [
    QuizItem(
      CountStep(
        'cancelling.q1',
        'Count these cards',
        ['2d 4h 5s 6s Ks'],
        together: true,
        note: 'The king cancels one of four low cards. Three are left: +3.',
      ),
      review: 'cancelling.cancel_a',
    ),
    QuizItem(
      CountStep(
        'cancelling.q2',
        'Count these cards',
        ['Js 4c 2h'],
        together: true,
        note: 'The jack cancels one low card. One is left: +1.',
      ),
      review: 'cancelling.idea',
    ),
    QuizItem(
      GeneratedCountStep(
        'cancelling.q3',
        'Count these three hands',
        cards: 6,
        pairs: true,
      ),
      review: 'cancelling.chunks',
    ),
    QuizItem(
      GeneratedCountStep(
        'cancelling.q4',
        'Count these four hands',
        cards: 8,
        pairs: true,
      ),
      review: 'cancelling.table_round',
    ),
    QuizItem(
      CountStep(
        'cancelling.q5',
        'Carry on from +3',
        ['Ah Kc'],
        start: 3,
        together: true,
        note: 'Two high cards are −2, and +3 − 2 = +1.',
      ),
      review: 'cancelling.chunks',
    ),
  ],
);
