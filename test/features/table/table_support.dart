import 'dart:convert';
import 'dart:math';

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/shoe.dart';
import 'package:ace_count/features/table/table_controller.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';

/// Deals [codes] first, then eights (which count zero in Hi-Lo) until the shoe
/// has [size] cards. Order of a deal: player, dealer up, player, dealer hole.
ShoeFactory stacked(
  String codes, {
  int size = 312,
  double penetration = 1,
  String then = '8c',
}) => (GameRules rules, Random random) {
  final cards = PlayingCard.parseAll(codes);
  return Shoe.stacked(
    [
      ...cards,
      for (var i = cards.length; i < size; i++) PlayingCard.parse(then),
    ],
    decks: rules.decks,
    penetration: penetration,
    random: random,
  );
};

/// What is saved after play has left [bankroll].
MemoryKeyValueStore withChips(Cents bankroll) => MemoryKeyValueStore({
  'ace_count.stats': jsonEncode({
    'v': 1,
    'data': {
      'table': {'bankroll': bankroll},
    },
  }),
});

/// A controller that shows every card at once.
Future<(TableController, AppServices)> newTable(
  String codes, {
  AppSettings settings = const AppSettings(),
  TableOptions? options,
  ShoeFactory? shoe,
  bool instant = true,
  Cents? bankroll,
}) async {
  final services = await AppServices.load(MemoryKeyValueStore());
  if (bankroll != null) {
    services.stats.addRound(
      hands: 0,
      decisions: 0,
      correct: 0,
      net: bankroll - startingBankroll,
    );
  }
  final table = TableController(
    settings: settings,
    options: options ?? settings.table,
    stats: services.stats,
    random: Random(1),
    createShoe: shoe ?? stacked(codes),
  )..instant = instant;
  return (table, services);
}
