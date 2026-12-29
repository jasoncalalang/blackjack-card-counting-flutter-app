import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

const _drill = LaunchTarget.drill(
  'Practise card values',
  DrillArgs(DrillId.cardFlash, level: 1, system: CountingSystem.hiLo),
);

const cardValuesLesson = Lesson(
  id: 'card_values',
  number: 3,
  title: 'Card values',
  summary: 'Sort every card into low, neutral or high.',
  minutes: 4,
  bestAfter: ['why_it_works'],
  outcome: 'You can give the Hi-Lo value of any card.',
  links: [_drill],
  steps: [
    RevealStep(
      'card_values.three_groups',
      'Three groups',
      'Hi-Lo is the counting system you will learn. It sorts every card into three groups. Tap each card.',
      [
        RevealItem(cards: '5h', front: 'Low', back: '2, 3, 4, 5, 6: +1'),
        RevealItem(cards: '8c', front: 'Neutral', back: '7, 8, 9: 0'),
        RevealItem(cards: 'Kd', front: 'High', back: '10, J, Q, K, A: −1'),
      ],
    ),
    TagStep(
      'card_values.tag_low',
      'Low cards',
      '2s 6d 4h 3c 5s',
      note: 'Every card from 2 to 6 counts +1.',
    ),
    TagStep(
      'card_values.tag_high',
      'High cards',
      'Th Qc As Jd Ks',
      note: 'Aces are high cards in Hi-Lo, always −1, even in a soft hand. Tens and pictures are −1 too.',
    ),
    TagStep(
      'card_values.tag_neutral',
      'Neutral cards',
      '7h 9s 8d',
      note: 'Worth 0, but still see them: they use up the shoe.',
    ),
    ExplainStep(
      'card_values.balance',
      'A deck adds up to zero',
      'In one deck there are 20 low, 12 neutral and 20 high cards. A full deck adds up to 0.\n\nThat is your built-in check when you practise.',
      terms: ['tag', 'balanced'],
    ),
    ChoiceStep(
      'card_values.why_sign',
      'Why plus?',
      'Why is a 5 worth +1, when it is a bad card for you?',
      [
        'It has just left the shoe, which is good for you',
        '5 is an odd number',
        'It helps the dealer bust',
      ],
      0,
      'The count describes what is left. Each low card that goes leaves the rest a little richer in high cards.',
      wrongNotes: {
        1: 'Odd and even do not matter. A 4 and a 6 are +1 as well.',
        2: 'A 5 helps the dealer: it turns 12 to 16 into 17 to 21.',
      },
    ),
    TagStep(
      'card_values.edges',
      'The ones people mix up',
      '6c 7c 9h Td Ah 2h',
      note: '6 is the last low card. 7 and 9 are neutral. 10 and ace are high.',
    ),
    TagStep(
      'card_values.mixed',
      'All mixed up',
      '5d Kc 8h 2s As 9d 6h Jc 3c 7s Td 4s',
      note: 'Take your time. Speed comes later, in the drills.',
    ),
    LaunchStep(
      'card_values.go_drill',
      'Make it automatic',
      'A short drill turns this into a reflex: 30 cards, no time limit.',
      _drill,
    ),
  ],
  quiz: [
    QuizItem(
      GeneratedTagStep('card_values.q1', 'What is it worth?', TagPool.low),
      review: 'card_values.tag_low',
    ),
    QuizItem(
      GeneratedTagStep('card_values.q2', 'What is it worth?', TagPool.neutral),
      review: 'card_values.tag_neutral',
    ),
    QuizItem(
      GeneratedTagStep('card_values.q3', 'What is it worth?', TagPool.ace),
      review: 'card_values.tag_high',
    ),
    QuizItem(
      GeneratedTagStep('card_values.q4', 'What is it worth?', TagPool.ten),
      review: 'card_values.tag_high',
    ),
    QuizItem(
      ChoiceStep(
        'card_values.q5',
        'Find the zero',
        'Which hand adds up to zero?',
        ['2♣ and Q♥', '7♥ and K♠', 'A♦ and A♣'],
        0,
        'The 2 is +1 and the queen is −1, which makes 0. The 7 and king make −1. Two aces make −2.',
      ),
      review: 'card_values.balance',
    ),
  ],
);
