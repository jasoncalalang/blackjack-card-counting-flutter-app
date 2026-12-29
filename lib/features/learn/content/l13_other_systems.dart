import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

const otherSystemsLesson = Lesson(
  id: 'other_systems',
  number: 13,
  title: 'Other counting systems',
  summary: 'A look at KO and the two-level systems. Hi-Lo is enough.',
  minutes: 5,
  bestAfter: ['true_count'],
  optional: true,
  outcome: 'You can tell the main counting systems apart and decide whether to stay with Hi-Lo.',
  links: [
    LaunchTarget.drill(
      'Practise KO card values',
      DrillArgs(DrillId.cardFlash, level: 1, system: CountingSystem.ko),
    ),
  ],
  steps: [
    ExplainStep(
      'other_systems.why_more',
      'Hi-Lo is enough',
      'Other systems trade simplicity for accuracy, or the other way round. Switching costs weeks of practice, so change only if you have a reason.',
    ),
    TagStep(
      'other_systems.ko',
      'KO card values',
      '2h 7s Kd 9c 5d Ah',
      system: CountingSystem.ko,
      note: 'KO counts the 7 as +1. Everything else matches Hi-Lo.',
    ),
    ExplainStep(
      'other_systems.ko_start',
      'KO starts below zero',
      'A KO deck adds up to +4, not 0. So you start at 4 − 4 x decks. For 6 decks that is −20.\n\nThere is no true count, so no dividing.',
      terms: ['unbalanced', 'key_count'],
    ),
    CountStep(
      'other_systems.ko_count',
      'Count in KO from −20',
      ['6d 7h Qs 3c 8s'],
      start: -20,
      system: CountingSystem.ko,
      note: 'Three cards at +1, one at −1 and one at 0: −20 + 2 = −18.',
    ),
    ExplainStep(
      'other_systems.ko_read',
      'Reading a KO count',
      'A KO count of +4 means the shoe is about as rich as a Hi-Lo true count of +4, however many decks are left.\n\nHigher is better still.',
    ),
    TagStep(
      'other_systems.level_two',
      'Omega II card values',
      '5c 2d Kh 9s Ad 4h',
      system: CountingSystem.omegaII,
      note: 'Two-level systems use 2 as well as 1. In Omega II the 4, 5 and 6 are +2, and the 2, 3 and 7 are +1. The 8 and the ace are 0, the 9 is −1 and tens are −2.',
    ),
    ExplainStep(
      'other_systems.compare',
      'Side by side',
      'A balanced system adds up to 0 over a full deck and uses a true count. A higher level means more numbers to remember.',
      exhibit: GridExhibit(
        ['', 'Hi-Lo', 'KO', 'Hi-Opt I', 'Omega II', 'Zen'],
        [
          ['2', '+1', '+1', '0', '+1', '+1'],
          ['3', '+1', '+1', '+1', '+1', '+1'],
          ['4', '+1', '+1', '+1', '+2', '+2'],
          ['5', '+1', '+1', '+1', '+2', '+2'],
          ['6', '+1', '+1', '+1', '+2', '+2'],
          ['7', '0', '+1', '0', '+1', '+1'],
          ['8', '0', '0', '0', '0', '0'],
          ['9', '0', '0', '0', '−1', '0'],
          ['10', '−1', '−1', '−1', '−2', '−2'],
          ['A', '−1', '−1', '0', '0', '−1'],
          ['Level', '1', '1', '1', '2', '2'],
          ['Balanced', 'Yes', 'No', 'Yes', 'Yes', 'Yes'],
          ['True count', 'Yes', 'No', 'Yes', 'Yes', 'Yes'],
        ],
      ),
      terms: ['tag', 'balanced', 'unbalanced'],
      note: '10 includes J, Q and K.',
    ),
  ],
  quiz: [
    QuizItem(
      TagStep(
        'other_systems.q1',
        'A red 7',
        '7d',
        system: CountingSystem.ko,
        note: 'The 7 is +1 in KO. In Hi-Lo it is 0.',
      ),
      review: 'other_systems.ko',
    ),
    QuizItem(
      ChoiceStep(
        'other_systems.q2',
        'Starting a KO count',
        'Where does a KO count start with 2 decks?',
        ['−20', '−8', '−4', '0'],
        2,
        '4 − 4 x 2 = −4.',
        shuffle: false,
      ),
      review: 'other_systems.ko_start',
    ),
    QuizItem(
      ChoiceStep(
        'other_systems.q3',
        'No dividing',
        'Which system needs no true count?',
        ['KO', 'Hi-Lo', 'Zen'],
        0,
        'KO starts below zero instead, which does the same job without dividing.',
      ),
      review: 'other_systems.ko_start',
    ),
    QuizItem(
      CountStep(
        'other_systems.q4',
        'Count these in Zen',
        ['6s 4h 7d Kc Ah'],
        together: true,
        system: CountingSystem.zen,
        note: 'In Zen the 6 and the 4 are +2, the 7 is +1, the king −2 and the ace −1: +2 in all.',
      ),
      review: 'other_systems.compare',
    ),
    QuizItem(
      TagStep(
        'other_systems.q5',
        'A black ace',
        'Ac',
        system: CountingSystem.hiOptI,
        note: 'Hi-Opt I leaves the ace at 0.',
      ),
      review: 'other_systems.compare',
    ),
  ],
);
