/// Virtual chips in hundredths. No doubles in money.
typedef Cents = int;
const Cents chip = 100;
const Cents unitCents = 1000; // 10 chips
const Cents startingBankroll = 100000; // 1,000 chips
const int maxBetUnits = 10;

String formatChips(Cents c) {
  final whole = '${c.abs() ~/ chip}'.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => ',',
  );
  final part = c.abs() % chip;
  return '${c < 0 ? '\u2212' : ''}$whole${part == 0 ? '' : '.${'$part'.padLeft(2, '0')}'}';
} // '1,240', '12.50', '-5' uses U+2212

enum BlackjackPayout {
  threeToTwo(3, 2, '3:2'),
  sixToFive(6, 5, '6:5');

  const BlackjackPayout(this.numerator, this.denominator, this.label);
  final int numerator, denominator;
  final String label;
  Cents winnings(Cents bet) => bet * numerator ~/ denominator;
}

/// Value type. Fixed: double any two cards, split aces one card, dealer peeks.
class GameRules {
  const GameRules({
    this.decks = 6,
    this.hitSoft17 = false,
    this.payout = BlackjackPayout.threeToTwo,
    this.doubleAfterSplit = true,
    this.lateSurrender = false,
    this.penetration = 0.75,
  });
  final int decks;
  final bool hitSoft17, doubleAfterSplit, lateSurrender;
  final BlackjackPayout payout;
  final double penetration; // 0.50 to 0.85; at most 0.75 for 1 or 2 decks

  static const allowedDecks = [1, 2, 4, 6, 8];
  static const maxHands = 4;

  /// Lessons always use this.
  static const lesson = GameRules();
  String get summary => [
    decks == 1 ? '1 deck' : '$decks decks',
    hitSoft17 ? 'H17' : 'S17',
    payout.label,
    doubleAfterSplit ? 'DAS' : 'no DAS',
    lateSurrender ? 'late surrender' : 'no surrender',
  ].join(', '); // '6 decks, S17, 3:2, DAS, no surrender'
  String get statKey => [
    hitSoft17 ? 'H17' : 'S17',
    doubleAfterSplit ? 'DAS' : 'NDAS',
    lateSurrender ? 'LS' : 'NS',
  ].join('-'); // 'S17-DAS-LS'; only what changes the strategy
  GameRules copyWith({
    int? decks,
    bool? hitSoft17,
    BlackjackPayout? payout,
    bool? doubleAfterSplit,
    bool? lateSurrender,
    double? penetration,
  }) => GameRules(
    decks: decks ?? this.decks,
    hitSoft17: hitSoft17 ?? this.hitSoft17,
    payout: payout ?? this.payout,
    doubleAfterSplit: doubleAfterSplit ?? this.doubleAfterSplit,
    lateSurrender: lateSurrender ?? this.lateSurrender,
    penetration: penetration ?? this.penetration,
  );
  Map<String, Object?> toJson() => {
    'decks': decks,
    'hitSoft17': hitSoft17,
    'payout': payout.name,
    'doubleAfterSplit': doubleAfterSplit,
    'lateSurrender': lateSurrender,
    'penetration': penetration,
  };
  static GameRules fromJson(Object? json) {
    const d = GameRules();
    if (json is! Map) return d;
    bool flag(String key, bool fallback) =>
        json[key] is bool ? json[key] as bool : fallback;
    final decks = allowedDecks.contains(json['decks'])
        ? json['decks'] as int
        : d.decks;
    final pen = json['penetration'];
    final ok = pen is num && pen >= 0.5 && pen <= 0.85;
    final penetration = ok ? pen.toDouble() : d.penetration;
    return GameRules(
      decks: decks,
      hitSoft17: flag('hitSoft17', d.hitSoft17),
      payout: BlackjackPayout.values.asNameMap()[json['payout']] ?? d.payout,
      doubleAfterSplit: flag('doubleAfterSplit', d.doubleAfterSplit),
      lateSurrender: flag('lateSurrender', d.lateSurrender),
      penetration: decks <= 2 && penetration > 0.75 ? 0.75 : penetration,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GameRules &&
      other.decks == decks &&
      other.hitSoft17 == hitSoft17 &&
      other.payout == payout &&
      other.doubleAfterSplit == doubleAfterSplit &&
      other.lateSurrender == lateSurrender &&
      other.penetration == penetration;
  @override
  int get hashCode => Object.hash(
    decks,
    hitSoft17,
    payout,
    doubleAfterSplit,
    lateSurrender,
    penetration,
  ); // sanitises field by field, never throws
}
