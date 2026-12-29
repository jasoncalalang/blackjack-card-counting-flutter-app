import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/advisor.dart';
import 'package:ace_count/core/strategy/charts.dart';

class DecisionProblem {
  const DecisionProblem({
    required this.hand,
    required this.dealerUp,
    required this.legal,
    this.running,
    this.decksLeft,
    this.trueCount,
    required this.advice,
    required this.cell,
    this.insurance = false,
    this.insuranceAnswer = false,
  });
  final BlackjackHand hand;
  final PlayingCard dealerUp;
  final Set<PlayerAction> legal;
  final int? running, trueCount;
  final double? decksLeft;
  final PlayAdvice advice;
  final String cell; // cellKey
  final bool insurance, insuranceAnswer; // a yes/no insurance question
}

class DecisionProblemGenerator {
  DecisionProblemGenerator(
    Random random, {
    required GameRules rules,
    double Function(String cell)? weakness,
  });

  /// [focus]: only these cell keys, for 'Hands to review'.
  DecisionProblem basic(DrillLevel level, {List<String> focus = const []}) =>
      throw UnimplementedError();
  DecisionProblem deviation(DrillLevel level) => throw UnimplementedError();
}
