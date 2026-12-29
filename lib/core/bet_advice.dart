import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/rules.dart';

class BetAdvice {
  const BetAdvice({
    required this.units,
    required this.reason,
    this.approxEdge,
    this.approximate = false,
    this.caution,
  });
  final int units;
  final String reason;
  final double? approxEdge; // fraction; UI labels it 'rough estimate'
  final bool approximate; // true for KO and level-2 scaling; UI says so

  /// Set when the rules move the ramp. Says nothing about the count now.
  final String? caution;
}

enum BetGrade { right, fine, off } // exact, one ramp step either side, further

/// KO running count where the player is about level. 4 decks is interpolated.
const Map<int, int> _koKeyCount = {1: 2, 2: 1, 4: -1, 6: -4, 8: -6};

/// KO running count from which the largest bet is right. A KO count of +4 is
/// always a true count of about +4.
const int _koTop = 4;

/// Paying 6:5 costs about 1.4%, close to three true counts, so every bet on
/// the ramp comes that much later.
const int _sixToFiveShift = 3;

/// Units to bet on the count before the deal. A guide for practice, not a
/// promise of profit. With no count given, the smallest bet.
BetAdvice adviseBet({
  required CountingSystem system,
  required GameRules rules,
  int? trueCount,
  int? running,
  int maxUnits = 8,
}) {
  final ko = system == CountingSystem.ko;
  final approximate = ko || system.hiLoScale != 1;
  final count = ko ? running : trueCount;
  if (count == null) {
    return BetAdvice(
      units: 1,
      reason: 'Without a count, make the smallest bet.',
      approximate: approximate,
    );
  }
  int cap(int units) => units.clamp(1, maxUnits < 1 ? 1 : maxUnits);
  final sixToFive = rules.payout == BlackjackPayout.sixToFive;
  if (ko) {
    // At 6:5 the player is level near true +4, which is +4 in KO, and needs
    // about four more true counts for the top bet, here half a shoe deep.
    final key = sixToFive
        ? _koTop
        : _koKeyCount[rules.decks] ?? 4 - rules.decks;
    final top = sixToFive ? _koTop + 2 * rules.decks : _koTop;
    final caution = sixToFive ? _caution('running ${signed(key)}') : null;
    if (count < key) {
      return BetAdvice(
        units: 1,
        reason:
            'Running ${signed(count)} is below the key count of '
            '${signed(key)}, so make the smallest bet.',
        approximate: true,
        caution: caution,
      );
    }
    final units = count >= top
        ? cap(betRamp.last)
        : cap(betRamp[1 + (count - key) * 3 ~/ (top - key)]);
    return BetAdvice(
      units: units,
      reason:
          'Running ${signed(count)} is at or above the key count of '
          '${signed(key)}, so bet ${_units(units)}.',
      approximate: true,
      caution: caution,
    );
  }
  // Tenths keep the division in whole numbers.
  final scaled = count * 10, scale = (system.hiLoScale * 10).round();
  final t = (scaled - scaled % scale) ~/ scale;
  final level = 1 + (sixToFive ? _sixToFiveShift : 0);
  final units = t <= level ? 1 : cap(2 * (t - level));
  // In tenths of a percent.
  final edge = 5 * t - 5 - (sixToFive ? 14 : 0);
  return BetAdvice(
    units: units,
    reason: t <= level
        ? 'At true ${signed(count)} you have no clear edge, so make the '
              'smallest bet.'
        : 'At true ${signed(count)} the shoe is rich in high cards, so bet '
              '${_units(units)}.',
    approxEdge: edge / 1000,
    approximate: approximate,
    // The count from which this system's ramp leaves the smallest bet.
    caution: sixToFive
        ? _caution('true ${signed((scale * (level + 1) / 10).ceil())}')
        : null,
  );
}

String _caution(String from) =>
    'Blackjack pays 6:5 here, so raise your bet only from $from.';

String _units(int units) => units == 1 ? '1 unit' : '$units units';

/// Right: the advised bet. Fine: up to one step of [betRamp] either side.
BetGrade gradeBet({required int units, required BetAdvice advice}) {
  final best = advice.units;
  if (units == best) return BetGrade.right;
  final low = betRamp.lastWhere((u) => u < best, orElse: () => best);
  final high = betRamp.firstWhere((u) => u > best, orElse: () => best);
  return units >= low && units <= high ? BetGrade.fine : BetGrade.off;
}

const List<int> betRamp = [1, 2, 4, 6, 8];
