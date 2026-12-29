import 'package:ace_count/core/strategy/charts.dart';

const int insuranceIndex = 3;

class Deviation {
  const Deviation(
    this.id,
    this.total,
    this.up,
    this.indexS17,
    this.indexH17,
    this.atOrAbove,
    this.below, {
    this.pair,
  });
  final String id;
  final int total, up;
  final int? indexS17, indexH17, pair; // null index: plain basic strategy there
  final PlayerAction atOrAbove, below;
  int? index({required bool h17}) => h17 ? indexH17 : indexS17;
  String get handLabel =>
      '${pair == null ? total : '${_name(pair!)},${_name(pair!)}'} vs ${_name(up)}';

  static String _name(int value) =>
      value == 11 ? 'A' : '$value'; // '16 vs 10', '10,10 vs 5'
}

List<Deviation> get illustrious18Plays =>
    const []; // STUB(strategy-core) // 17 plays; insurance is the 18th
List<Deviation> get fab4 => const []; // STUB(strategy-core)
