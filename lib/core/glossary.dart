import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';

class GlossaryEntry {
  const GlossaryEntry(this.id, this.term, this.definition);
  final String id, term, definition; // one or two sentences
}

/// Alphabetical by term. Lessons link to the ids.
List<GlossaryEntry> get glossary => _entries;

GlossaryEntry? glossaryById(String id) {
  for (final entry in glossary) {
    if (entry.id == id) return entry;
  }
  return null;
}

/// The ranks [system] gives [tag] to, as short text: '2 to 6', '8, 9' or
/// '2, 7 to 9, A'. Runs of three or more are shortened.
String tagRanks(CountingSystem system, int tag) {
  final parts = <String>[];
  final run = <Rank>[];
  void close() {
    if (run.length > 2) {
      parts.add('${run.first.label} to ${run.last.label}');
    } else {
      parts.addAll(run.map((r) => r.label));
    }
    run.clear();
  }

  for (final rank in Rank.values) {
    if (system.tag(rank) == tag) {
      run.add(rank);
    } else {
      close();
    }
  }
  close();
  return parts.join(', ');
}

const _entries = [
  GlossaryEntry(
    'balanced',
    'Balanced count',
    'A counting system whose tags add up to zero over a full deck. Hi-Lo, Hi-Opt I, Omega II and Zen are balanced and use a true count.',
  ),
  GlossaryEntry(
    'bankroll',
    'Bankroll',
    'The money set aside only for playing, kept apart from everything else. It should be an amount you can afford to lose.',
  ),
  GlossaryEntry(
    'basic_strategy',
    'Basic strategy',
    'The best play for each hand against each dealer card when you know nothing about the count. It depends on the table rules.',
  ),
  GlossaryEntry(
    'bust',
    'Bust',
    'A hand over 21. It loses at once, even if the dealer busts later.',
  ),
  GlossaryEntry(
    'cut_card',
    'Cut card',
    'A plain card placed near the back of the shoe. When it comes out, the current round is finished and then the cards are shuffled.',
  ),
  GlossaryEntry(
    'das',
    'DAS',
    'Double after split. You may double down on a hand made by splitting a pair, which makes more splits worthwhile.',
  ),
  GlossaryEntry(
    'decks_left',
    'Decks left',
    'How many decks have not been dealt yet, usually judged by looking at the discard tray. You divide the running count by it to get the true count.',
  ),
  GlossaryEntry(
    'deviation',
    'Deviation',
    'A play that differs from basic strategy because the count has changed which play is better.',
  ),
  GlossaryEntry(
    'double',
    'Double',
    'Doubling your bet in return for exactly one more card.',
  ),
  GlossaryEntry(
    'fab_4',
    'Fab 4',
    'The four surrender decisions that gain the most from the Hi-Lo true count. They only matter where late surrender is offered.',
  ),
  GlossaryEntry(
    'h17',
    'H17',
    'The dealer hits soft 17. This is a little worse for the player than S17 and changes a few strategy cells.',
  ),
  GlossaryEntry(
    'hard_hand',
    'Hard hand',
    'A hand with no ace, or one where every ace has to count as 1. A hard hand of 12 or more can go over 21 with one card.',
  ),
  GlossaryEntry('hit', 'Hit', 'Taking another card.'),
  GlossaryEntry(
    'hole_card',
    'Hole card',
    'The dealer\u2019s face-down card. Add it to your count only when it is turned over.',
  ),
  GlossaryEntry(
    'illustrious_18',
    'Illustrious 18',
    'A well-known list of the 18 Hi-Lo deviations worth the most, starting with insurance.',
  ),
  GlossaryEntry(
    'index',
    'Index',
    'The true count at which a deviation starts. At the index or higher you make one play, below it the other.',
  ),
  GlossaryEntry(
    'insurance',
    'Insurance',
    'A side bet of up to half your bet that the dealer has blackjack, offered when the dealer shows an ace. It pays 2 to 1 and is a poor bet unless many tens are left.',
  ),
  GlossaryEntry(
    'key_count',
    'Key count',
    'In KO, the running count at which the player starts to have a small edge. It depends on the number of decks, and is about \u22124 with 6 decks.',
  ),
  GlossaryEntry(
    'late_surrender',
    'Late surrender',
    'Giving up your first two cards for half your bet, after the dealer has checked for blackjack.',
  ),
  GlossaryEntry(
    'natural',
    'Natural',
    'An ace and a ten-value card as your first two cards, also called blackjack. It pays 3:2 at a good table and 6:5 at a worse one.',
  ),
  GlossaryEntry(
    'penetration',
    'Penetration',
    'The share of the shoe dealt before the shuffle. Deeper penetration gives the count more time to become useful.',
  ),
  GlossaryEntry(
    'push',
    'Push',
    'A tie with the dealer. Your bet is returned and nothing is won or lost.',
  ),
  GlossaryEntry(
    'risk_of_ruin',
    'Risk of ruin',
    'The chance of losing your whole bankroll before your edge has time to show. Smaller bets for the same bankroll lower it.',
  ),
  GlossaryEntry(
    'running_count',
    'Running count',
    'The total of the tags of every card you have seen since the shuffle.',
  ),
  GlossaryEntry(
    's17',
    'S17',
    'The dealer stands on every 17, including soft 17. This is a little better for the player than H17.',
  ),
  GlossaryEntry(
    'shoe',
    'Shoe',
    'The box that holds the shuffled decks, and also the cards in it. Six and eight decks are common.',
  ),
  GlossaryEntry(
    'soft_hand',
    'Soft hand',
    'A hand with an ace that counts as 11. One more card cannot take it over 21, because the ace can become 1.',
  ),
  GlossaryEntry(
    'spread',
    'Spread',
    'The range between your smallest and largest bet, such as 1 to 8 units. A wider spread earns more from good counts and brings larger swings.',
  ),
  GlossaryEntry(
    'stand',
    'Stand',
    'Taking no more cards and keeping your total.',
  ),
  GlossaryEntry(
    'stiff_hand',
    'Stiff hand',
    'A hard hand from 12 to 16. It can go over 21 with one card, and is too low to win unless the dealer goes over.',
  ),
  GlossaryEntry(
    'tag',
    'Tag',
    'The number a counting system gives a card, such as +1 for a 5 in Hi-Lo.',
  ),
  GlossaryEntry(
    'true_count',
    'True count',
    'The running count divided by the decks left. It shows how rich the remaining cards are, whatever the size of the shoe.',
  ),
  GlossaryEntry(
    'unbalanced',
    'Unbalanced count',
    'A counting system whose tags do not add up to zero over a full deck. KO is unbalanced, so it is used without a true count.',
  ),
  GlossaryEntry(
    'unit',
    'Unit',
    'Your smallest bet. Bet sizes are given in units so they work for any amount.',
  ),
  GlossaryEntry(
    'upcard',
    'Upcard',
    'The dealer\u2019s face-up card. Your play depends on it.',
  ),
  GlossaryEntry(
    'variance',
    'Variance',
    'How widely results swing around the average. In blackjack the swings are large next to the edge, so good play can still lose for a long time.',
  ),
];
