import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/ui/app_text.dart';

const conductLegalLesson = Lesson(
  id: 'conduct_legal',
  number: 12,
  title: 'Conduct and the law',
  summary: 'What is legal, what is not, and how to behave.',
  minutes: 4,
  quizUntilRight: true,
  outcome: 'You know where the legal line is and why this app stays at home.',
  steps: [
    ExplainStep(
      'conduct_legal.mind',
      'In your head is legal',
      'Counting cards in your own head is legal in the United States. Laws differ elsewhere.',
    ),
    ExplainStep(
      'conduct_legal.refuse',
      'Legal does not mean welcome',
      'In many places a casino may ask you to stop playing blackjack, limit your bets, shuffle early or ask you to leave.',
    ),
    ChoiceStep(
      'conduct_legal.refuse_check',
      'Can they say no?',
      'You have broken no law. Can a casino still turn away your blackjack play?',
      [
        'In many places, yes',
        'No, counting is legal',
        'Only if you are winning',
      ],
      0,
      'A casino can often choose who plays, even when nobody has broken a law. The rules differ from place to place.',
    ),
    ExplainStep(
      'conduct_legal.device',
      'Never use a device',
      'In Nevada (NRS 465.075), using a device to track cards or work out odds at a casino game is a crime. Phones, watches and hidden aids all count.\n\nOther places have similar laws.',
      callout: true,
    ),
    ChoiceStep(
      'conduct_legal.scenario_app',
      'At the casino',
      'You are at a casino and want to check the count on this app. What do you do?',
      [
        'Do not. Keep the phone away from the table',
        'It is fine if nobody sees',
        'It is fine in aeroplane mode',
      ],
      0,
      'Using a device can be a crime whether or not anyone notices, and with or without a connection.',
    ),
    ChoiceStep(
      'conduct_legal.scenario_asked',
      'A tap on the shoulder',
      'Staff ask you to stop playing blackjack. What do you do?',
      [
        'Stay polite, stop, and leave if asked',
        'Argue that counting is legal',
        'Move to another table and carry on',
      ],
      0,
      'Being right about the law does not give you a seat. Staying after you are told to leave can be trespassing.',
    ),
    ExplainStep(
      'conduct_legal.home',
      'Where Ace Count fits',
      'At home, before you ever sit down. The practice counter is for a deck of cards on your own table.',
    ),
    ExplainStep(
      'conduct_legal.care',
      'Look after yourself',
      'You must be of legal age to gamble where you are. This app uses virtual chips only and is not legal advice.\n\n${AppText.help}',
      callout: true,
    ),
  ],
  quiz: [
    QuizItem(
      ChoiceStep(
        'conduct_legal.q1',
        'Counting in your head',
        'In the US, counting cards in your head is...',
        ['Legal', 'A crime', 'Legal only with permission'],
        0,
        'Thinking is not a crime. A casino may still ask you to stop playing.',
      ),
      review: 'conduct_legal.mind',
    ),
    QuizItem(
      ChoiceStep(
        'conduct_legal.q2',
        'A phone at the table',
        'Using a phone counting app at a Nevada casino table...',
        ['May be a crime', 'Is allowed', 'Is allowed on silent'],
        0,
        'Nevada law (NRS 465.075) bans devices that track cards or work out odds.',
      ),
      review: 'conduct_legal.device',
    ),
    QuizItem(
      ChoiceStep(
        'conduct_legal.q3',
        'Being turned away',
        'May a casino refuse your play?',
        ['In many places, yes', 'Never', 'Only if you win'],
        0,
        'Many places let a casino turn players away, even when no law was broken.',
      ),
      review: 'conduct_legal.refuse',
    ),
    QuizItem(
      ChoiceStep(
        'conduct_legal.q4',
        'The practice counter',
        'What is the practice counter for?',
        ['A deck of cards at home', 'The casino', 'Both'],
        0,
        'It is a device, so it must stay away from casino tables.',
      ),
      review: 'conduct_legal.home',
    ),
    QuizItem(
      ChoiceStep(
        'conduct_legal.q5',
        'Asked to leave',
        'You are asked to leave. What do you do?',
        ['Leave politely', 'Refuse', 'Hide your chips and come back'],
        0,
        'Leave calmly. It keeps you safe and on the right side of the law.',
      ),
      review: 'conduct_legal.scenario_asked',
    ),
  ],
);
