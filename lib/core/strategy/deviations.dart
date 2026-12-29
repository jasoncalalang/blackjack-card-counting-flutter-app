import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/strategy/charts.dart';

/// Take insurance at this Hi-Lo true count or higher.
const int insuranceIndex = 3;

/// The same for each system: a true count rounded down, or the running count
/// for KO. Above it, more than a third of the cards left are tens.
int insuranceIndexFor(CountingSystem system) => switch (system) {
  CountingSystem.hiLo ||
  CountingSystem.ko ||
  CountingSystem.hiOptI => insuranceIndex,
  CountingSystem.omegaII || CountingSystem.zen => 5,
};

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
  final int total, up, indexS17, indexH17;
  final int? pair;
  final PlayerAction atOrAbove, below;
  int index({required bool h17}) => h17 ? indexH17 : indexS17;
  String get handLabel =>
      '${pair == null ? total : '${_name(pair!)},${_name(pair!)}'} vs ${_name(up)}';

  static String _name(int value) =>
      value == 11 ? 'A' : '$value'; // '16 vs 10', '10,10 vs 5'
}

const _hit = PlayerAction.hit;
const _stand = PlayerAction.stand;
const _double = PlayerAction.doubleDown;
const _split = PlayerAction.split;
const _surrender = PlayerAction.surrender;

/// 17 plays in order of value; insurance is the 18th and comes first.
/// Hi-Lo indices, true count rounded down.
List<Deviation> get illustrious18Plays => const [
  Deviation('16vT', 16, 10, 0, 0, _stand, _hit),
  Deviation('15vT', 15, 10, 4, 4, _stand, _hit),
  Deviation('TTv5', 20, 5, 5, 5, _split, _stand, pair: 10),
  Deviation('TTv6', 20, 6, 4, 4, _split, _stand, pair: 10),
  Deviation('10vT', 10, 10, 4, 4, _double, _hit),
  Deviation('12v3', 12, 3, 2, 2, _stand, _hit),
  Deviation('12v2', 12, 2, 3, 3, _stand, _hit),
  Deviation('11vA', 11, 11, 1, -1, _double, _hit),
  Deviation('9v2', 9, 2, 1, 1, _double, _hit),
  Deviation('10vA', 10, 11, 4, 3, _double, _hit),
  Deviation('9v7', 9, 7, 3, 3, _double, _hit),
  Deviation('16v9', 16, 9, 5, 5, _stand, _hit),
  Deviation('13v2', 13, 2, -1, -1, _stand, _hit),
  Deviation('12v4', 12, 4, 0, 0, _stand, _hit),
  Deviation('12v5', 12, 5, -2, -2, _stand, _hit),
  Deviation('12v6', 12, 6, -1, -3, _stand, _hit),
  Deviation('13v3', 13, 3, -2, -2, _stand, _hit),
];

/// The four surrender plays, for late surrender.
List<Deviation> get fab4 => const [
  Deviation('R14vT', 14, 10, 3, 3, _surrender, _hit),
  Deviation('R15vT', 15, 10, 0, 0, _surrender, _hit),
  Deviation('R15v9', 15, 9, 2, 2, _surrender, _hit),
  Deviation('R15vA', 15, 11, 1, -1, _surrender, _hit),
];
