import 'package:ace_count/core/tutorial/lesson_model.dart';

const whyItWorksLesson = Lesson(
  id: 'why_it_works',
  number: 1,
  title: 'Why counting works',
  summary: 'The one idea behind card counting, and what it can really do.',
  minutes: 4,
  outcome: 'You can explain why the cards that are left matter, and what counting can and cannot do.',
  steps: [
    ExplainStep(
      'why_it_works.hook',
      'Cards have a memory',
      'In roulette each spin starts fresh. In blackjack, cards already dealt, such as these, are gone until the shuffle.\n\nWhat is left changes, and sometimes it favours you.',
      exhibit: CardsExhibit('5h Kc 2d'),
      terms: ['shoe'],
    ),
    ChoiceStep(
      'why_it_works.which_deck',
      'Pick a deck',
      'Deck A has lost ten low cards (2 to 6). Deck B has lost ten high cards (10 to ace). Which would you rather be dealt from?',
      ['Deck A', 'Deck B', 'No difference'],
      0,
      'Deck A is rich in tens and aces, because low cards have gone. Those are the cards that help you most.',
      wrongNotes: {
        1: 'Deck B has lost tens and aces, the cards you want to be dealt.',
        2: 'Both decks have 42 cards, but not the same mix. Which one still has its tens and aces?',
      },
    ),
    ExplainStep(
      'why_it_works.natural_chance',
      'Same game, different odds',
      'A blackjack is an ace and a ten-value card on your first two cards. The chance of one depends on what is left in the deck.',
      exhibit: BarsExhibit([
        (label: 'Full deck', value: 4.8, text: '4.8%'),
        (label: 'Deck A', value: 7.4, text: '7.4%'),
        (label: 'Deck B', value: 1.9, text: '1.9%'),
      ], note: 'Here deck B lost 2 aces and 8 ten-value cards.'),
      terms: ['natural'],
    ),
    RevealStep(
      'why_it_works.why_you',
      'Why it helps you more',
      'The aim is to get closer to 21 than the dealer without going over. The dealer gets high cards too, so why do they help you more? Tap each one.',
      [
        RevealItem(
          cards: 'Ah Kd',
          front: 'Blackjack',
          back: 'Your blackjack wins one and a half times your bet. The dealer\'s only takes your bet.',
        ),
        RevealItem(
          cards: '6s 5d',
          front: 'Doubling',
          back: 'You can double: twice the bet for exactly one more card. Here a ten makes 21. The dealer cannot double.',
        ),
        RevealItem(
          cards: 'Tc 6h',
          front: 'Going over 21',
          back: 'Going over 21 loses, and is called a bust. The dealer must take a card on 16, and a high one busts it. You may stop.',
        ),
      ],
    ),
    ExplainStep(
      'why_it_works.one_number',
      'You keep one number',
      'You do not memorise cards. You keep one number.\n\nLow card seen: add 1. High card seen: subtract 1. A positive number means more high cards than usual are left.',
      exhibit: CardsExhibit('5c Kh', showTags: true),
      terms: ['running_count'],
    ),
    ChoiceStep(
      'why_it_works.check_direction',
      'Which way?',
      'These low cards have just been dealt. The remaining cards are now...',
      ['Richer in high cards', 'Richer in low cards', 'Unchanged'],
      0,
      'Low cards have left, so high cards make up more of what remains. The count goes up.',
      cards: '4d 2s 6h 5c 3d',
      wrongNotes: {
        1: 'Think about what is left, not what was dealt. The low cards have gone.',
        2: 'Dealt cards do not come back until the shuffle, so the mix has changed.',
      },
    ),
    ExplainStep(
      'why_it_works.honest',
      'What to expect',
      'Skilled counters with a good betting spread have an edge of roughly 0.5% to 1.5%.\n\nSwings are large, and most of the hands you play will not be winners. Nothing here is a promise of profit.',
      callout: true,
      terms: ['spread', 'variance'],
    ),
    ExplainStep(
      'why_it_works.practice_only',
      'Practice only',
      'Ace Count is for practice at home. Do not use it, or any device, at a casino table. In some places, including Nevada, that is a crime.\n\nLesson 12 covers this.',
      callout: true,
    ),
  ],
  quiz: [
    QuizItem(
      ChoiceStep(
        'why_it_works.q1',
        'What makes it work',
        'Counting works because...',
        [
          'Dealt cards stay out until the shuffle',
          'The dealer follows patterns',
          'Wins come after losses',
        ],
        0,
        'Each dealt card changes the mix that is left. That is the only thing a counter uses.',
      ),
      review: 'why_it_works.hook',
    ),
    QuizItem(
      ChoiceStep(
        'why_it_works.q2',
        'Good cards for you',
        'Which cards left in the shoe help you most?',
        ['Tens and aces', '5s and 6s', '7s to 9s'],
        0,
        'Tens and aces make blackjacks, help when you double your bet, and take the dealer over 21 more often.',
      ),
      review: 'why_it_works.why_you',
    ),
    QuizItem(
      ChoiceStep(
        'why_it_works.q3',
        'What to remember',
        'What does a counter remember?',
        ['One running number', 'Every card', 'Only the aces'],
        0,
        'One small number, moved up or down by each card. No card is memorised.',
      ),
      review: 'why_it_works.one_number',
    ),
    QuizItem(
      ChoiceStep(
        'why_it_works.q4',
        'A high count',
        'The count is high. Your next hand is...',
        [
          'Slightly better than usual, but far from certain',
          'A sure win',
          'No different from any other',
        ],
        0,
        'A high count shifts the odds a little. Any single hand can still lose.',
      ),
      review: 'why_it_works.honest',
    ),
    QuizItem(
      ChoiceStep(
        'why_it_works.q5',
        'Where to practise',
        'Where may this app be used?',
        [
          'For practice, away from the casino',
          'Quietly at the table',
          'At the table, if the sound is off',
        ],
        0,
        'Practice at home only. Using a device at a casino table is a crime in some places.',
      ),
      review: 'why_it_works.practice_only',
    ),
  ],
);
