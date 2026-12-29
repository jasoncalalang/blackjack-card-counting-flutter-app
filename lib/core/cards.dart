enum Suit {
  clubs,
  diamonds,
  hearts,
  spades;

  bool get isRed => this == Suit.diamonds || this == Suit.hearts;
  String get symbol => switch (this) {
    Suit.clubs => '♣',
    Suit.diamonds => '♦',
    Suit.hearts => '♥',
    Suit.spades => '♠',
  };
}

enum Rank {
  two(2, '2'),
  three(3, '3'),
  four(4, '4'),
  five(5, '5'),
  six(6, '6'),
  seven(7, '7'),
  eight(8, '8'),
  nine(9, '9'),
  ten(10, '10'),
  jack(10, 'J'),
  queen(10, 'Q'),
  king(10, 'K'),
  ace(11, 'A');

  const Rank(this.value, this.label);
  final int value; // blackjack value, ace = 11
  final String label;

  /// 10, J, Q and K.
  bool get isTen => value == 10;
  bool get isAce => this == Rank.ace;
}

/// Value type with == and hashCode.
class PlayingCard {
  const PlayingCard(this.rank, this.suit);
  final Rank rank;
  final Suit suit;
  int get value => rank.value;

  /// 'Q♠'.
  String get label => '${rank.label}${suit.symbol}';

  /// 'queen of spades', for screen readers.
  String get spoken {
    final name = switch (rank) {
      Rank.jack || Rank.queen || Rank.king || Rank.ace => rank.name,
      _ => rank.label,
    };
    return '$name of ${suit.name}';
  }

  /// 'Ts', 'AH', '10d'. FormatException otherwise.
  static PlayingCard parse(String code) {
    final c = code.trim().toUpperCase();
    if (c.length < 2) throw FormatException('Not a card', code);
    final rankCode = c.substring(0, c.length - 1);
    final label = rankCode == 'T' ? '10' : rankCode;
    final suit = switch (c[c.length - 1]) {
      'C' => Suit.clubs,
      'D' => Suit.diamonds,
      'H' => Suit.hearts,
      'S' => Suit.spades,
      _ => throw FormatException('Unknown suit', code),
    };
    for (final rank in Rank.values) {
      if (rank.label == label) return PlayingCard(rank, suit);
    }
    throw FormatException('Unknown rank', code);
  }

  /// Space separated; '' gives an empty list.
  static List<PlayingCard> parseAll(String codes) => [
    for (final c in codes.split(RegExp(r'\s+')))
      if (c.isNotEmpty) parse(c),
  ];

  /// The 52 cards in a fixed order: suit by suit, two to ace.
  static List<PlayingCard> deck() => [
    for (final s in Suit.values)
      for (final r in Rank.values) PlayingCard(r, s),
  ];

  @override
  bool operator ==(Object other) =>
      other is PlayingCard && other.rank == rank && other.suit == suit;
  @override
  int get hashCode => Object.hash(rank, suit);
  @override
  String toString() => label;
}
