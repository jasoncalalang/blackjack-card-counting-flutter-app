import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/strategy/deviations.dart';

/// One plain sentence on why [action] is the basic strategy play.
String basicReason(
  HandKey key,
  int up,
  PlayerAction action,
  Set<PlayerAction> legal,
) {
  final total = key.total;
  final name = key.soft ? 'soft $total' : '$total';
  return switch (action) {
    PlayerAction.surrender =>
      'Every other play here loses more than half the bet on average.',
    PlayerAction.split => switch (key.pair) {
      11 => 'Two hands that each start with an ace beat one soft 12.',
      8 => 'One bad hand of 16 becomes two ordinary hands.',
      _ => 'Two hands do better here than one hand of $total.',
    },
    PlayerAction.doubleDown =>
      key.soft
          ? 'The dealer is weak and one card cannot bust you, so bet more now.'
          : 'You are likely to come out ahead and one card is often enough, '
                'so bet more now.',
    PlayerAction.stand => _standReason(key, up),
    PlayerAction.hit when total == 18 && key.soft =>
      'Soft 18 falls short too often against this card, and one card cannot '
          'bust you.',
    PlayerAction.hit when key.soft || total <= 11 =>
      legal.contains(PlayerAction.doubleDown) && !key.soft && total >= 9
          ? 'One card cannot bust you, but you are not far enough ahead to '
                'double.'
          : 'One card cannot bust $name, so try for a better total.',
    PlayerAction.hit when total == 12 && up <= 3 =>
      'Stand on 12 only against 4, 5 or 6.',
    PlayerAction.hit =>
      'The dealer is likely to make a good total, so standing on $total loses '
          'even more often.',
  };
}

String _standReason(HandKey key, int up) {
  final total = key.total;
  if (total >= 21) return 'You cannot improve on 21.';
  if (total >= 19) return 'You already have a strong total.';
  if (key.soft) return 'Soft $total is good enough against this card.';
  if (total == 18 && up == 7) {
    return 'The dealer is most likely to make 17, and you have 18.';
  }
  if (total >= 17) return 'Another card would bust $total too often.';
  if (total == 12) {
    return 'Against 4, 5 or 6, let the dealer take the risk of busting.';
  }
  return 'The dealer is weak, so let the dealer take the risk of busting.';
}

/// '15 against 10: stand at true +4 or higher, otherwise hit.'
String indexRule(Deviation play, {required bool h17}) {
  final pair = play.pair;
  final hand = pair == null ? '${play.total}' : 'Pair of ${pair}s';
  return '$hand against ${play.up == 11 ? 'ace' : play.up}: '
      '${play.atOrAbove.label.toLowerCase()} at true '
      '${signed(play.index(h17: h17))} or higher, otherwise '
      '${play.below.label.toLowerCase()}.';
}

/// 'At true +4 or higher, stand on 15 against 10.'
String deviationReason(
  Deviation play,
  PlayerAction action, {
  required bool h17,
}) {
  final index = signed(play.index(h17: h17));
  final pair = play.pair;
  final hand = pair == null
      ? '${play.total}'
      : 'a pair of ${pair == 11 ? 'aces' : '${pair}s'}';
  final verb = switch (action) {
    PlayerAction.hit => 'hit',
    PlayerAction.stand => 'stand on',
    PlayerAction.doubleDown => 'double',
    PlayerAction.split => 'split',
    PlayerAction.surrender => 'surrender',
  };
  final when = action == play.atOrAbove
      ? 'At true $index or higher'
      : 'Below true $index';
  return '$when, $verb $hand against ${play.up == 11 ? 'ace' : play.up}.';
}
