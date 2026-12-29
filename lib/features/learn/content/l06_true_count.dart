import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

const _drill = LaunchTarget.drill(
  'Practise the true count',
  DrillArgs(DrillId.trueCount, level: 1, system: CountingSystem.hiLo),
);

const trueCountLesson = Lesson(
  id: 'true_count',
  number: 6,
  title: 'Decks left and the true count',
  summary: 'Turn the running count into a number you can use.',
  minutes: 7,
  bestAfter: ['running_count'],
  lessonTable: true,
  outcome: 'You can estimate the decks left and work out the true count.',
  links: [_drill],
  steps: [
    ChoiceStep(
      'true_count.same_number',
      'Same count, different shoe',
      'The running count is +6. Where are the high cards packed more tightly?',
      ['1 deck left', '6 decks left', 'The same in both'],
      0,
      'Six extra high cards in 52 cards matter far more than six in 312.',
    ),
    ExplainStep(
      'true_count.formula',
      'Divide by the decks left',
      'True count = running count ÷ decks left. It tells you how rich each remaining deck is.\n\nA running count of +6 with 3 decks left is a true count of +2.',
      terms: ['true_count', 'decks_left'],
    ),
    ExplainStep(
      'true_count.tray',
      'Read the discard tray',
      'Used cards go into the discard tray. In a 6 deck shoe, 2 decks in the tray means 4 left.\n\nHalf-deck steps are close enough.',
      exhibit: TrayExhibit(6, 2),
    ),
    TrayStep('true_count.tray_a', 'How many decks are left?', 6, 1.5),
    TrayStep('true_count.tray_b', 'And now?', 6, 4),
    TrueCountStep(
      'true_count.tc_a',
      'Your first true count',
      8,
      4,
      note: '+8 ÷ 4 = +2.',
    ),
    ChoiceStep(
      'true_count.wrong_way',
      'Which number divides?',
      'In a 6 deck shoe there are 2 decks in the tray. The running count is +8. What is the true count?',
      ['+2', '+4', '+8'],
      0,
      'There are 4 decks left, and +8 ÷ 4 = +2.',
      shuffle: false,
      wrongNotes: {
        1: '+4 comes from dividing by the 2 decks played. Divide by the 4 left.',
        2: 'That is the running count. Now divide by the decks left.',
      },
    ),
    ExplainStep(
      'true_count.round_pos',
      'Round down',
      'Most answers are not whole numbers. Round down.\n\n+9 with 4 decks left is 2.25, so the true count is +2.',
    ),
    ExplainStep(
      'true_count.round_neg',
      'Down means further left',
      '−4 with 3 decks left is −1.33, so round down to −2.\n\nSome players drop the fraction instead and call it −1. You can choose that in Settings. Lessons always round down.',
      exhibit: RailExhibit([-1, -2]),
    ),
    TrueCountStep(
      'true_count.tc_b',
      'Below zero',
      -5,
      2,
      note: '−5 ÷ 2 = −2.5. Down from there is −3.',
    ),
    ExplainStep(
      'true_count.half',
      'Half decks',
      '1.5 decks is 3 halves. So double both numbers first.\n\n+6 with 1.5 decks left becomes 12 ÷ 3, which is +4.',
    ),
    TrueCountStep(
      'true_count.tc_c',
      'Read the tray, then divide',
      10,
      4,
      totalDecks: 6,
      note: '2 decks are in the tray, so 4 are left. +10 ÷ 4 = 2.5, so +2.',
    ),
    TrueCountStep(
      'true_count.tc_d',
      'Once more',
      6,
      4.5,
      totalDecks: 6,
      note: '1.5 decks are in the tray, so 4.5 are left. +6 ÷ 4.5 is about 1.33, so +1.',
    ),
    ExplainStep(
      'true_count.keep_both',
      'Keep the running count',
      'Keep the running count in your head. Work out the true count only when you need it, then go back to the running count.\n\nNever add new cards to the true count.',
    ),
    LaunchStep(
      'true_count.go_drill',
      'Practise dividing',
      'Short questions, no time limit.',
      _drill,
    ),
  ],
  quiz: [
    QuizItem(
      TrueCountStep(
        'true_count.q1',
        'What is the true count?',
        12,
        5,
        note: '+12 ÷ 5 = 2.4, so +2.',
      ),
      review: 'true_count.round_pos',
    ),
    QuizItem(
      TrueCountStep(
        'true_count.q2',
        'What is the true count?',
        -3,
        1.5,
        note: '−3 ÷ 1.5 = −2. Double both: −6 ÷ 3.',
      ),
      review: 'true_count.half',
    ),
    QuizItem(
      TrueCountStep(
        'true_count.q3',
        'What is the true count?',
        -7,
        4,
        note: '−7 ÷ 4 = −1.75. Down from there is −2.',
      ),
      review: 'true_count.round_neg',
    ),
    QuizItem(
      TrueCountStep(
        'true_count.q4',
        'Read the tray, then divide',
        7,
        2,
        totalDecks: 6,
        note: '4 decks are in the tray, so 2 are left. +7 ÷ 2 = 3.5, so +3.',
      ),
      review: 'true_count.tc_c',
    ),
    QuizItem(
      ChoiceStep(
        'true_count.q5',
        'The number you carry',
        'You have worked out the true count. Which number do you keep adding cards to?',
        ['The running count', 'The true count', 'Start again at 0'],
        0,
        'The true count is a snapshot. The running count is the number you carry.',
      ),
      review: 'true_count.keep_both',
    ),
  ],
);
