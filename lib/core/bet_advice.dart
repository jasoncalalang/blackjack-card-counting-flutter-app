import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/rules.dart';

class BetAdvice {
  const BetAdvice({
    required this.units,
    required this.reason,
    this.approxEdge,
    this.approximate = false,
  });
  final int units;
  final String reason;
  final double? approxEdge; // fraction; UI labels it 'rough estimate'
  final bool approximate; // true for KO and level-2 scaling; UI says so
}

enum BetGrade { right, fine, off } // exact, one ramp step either side, further

BetAdvice adviseBet({
  required CountingSystem system,
  required GameRules rules,
  int? trueCount,
  int? running,
  int maxUnits = 8,
}) => throw UnimplementedError();
BetGrade gradeBet({required int units, required BetAdvice advice}) =>
    throw UnimplementedError();
const List<int> betRamp = [1, 2, 4, 6, 8];
