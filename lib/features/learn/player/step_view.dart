import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/choice_steps.dart';
import 'package:ace_count/features/learn/player/count_steps.dart';
import 'package:ace_count/features/learn/player/decision_steps.dart';
import 'package:ace_count/features/learn/player/guided_hand.dart';
import 'package:ace_count/features/learn/player/reading_steps.dart';
import 'package:ace_count/features/learn/player/true_count_steps.dart';
import 'package:material_ui/material_ui.dart';

/// The screen for [step]. Generated steps must be resolved first.
class StepView extends StatelessWidget {
  const StepView(this.step, {super.key});
  final LessonStep step;

  @override
  Widget build(BuildContext context) => switch (step) {
    final ExplainStep s => ExplainView(s),
    final RevealStep s => RevealView(s),
    final ChoiceStep s => ChoiceView(s),
    final TagStep s => TagView(s),
    final CountStep s => CountView(s),
    final CancelStep s => CancelView(s),
    final TrayStep s => TrayView(s),
    final TrueCountStep s => TrueCountView(s),
    final DecisionStep s => DecisionView(s),
    final InsuranceStep s => InsuranceView(s),
    final BetStep s => BetView(s),
    final ChartStep s => ChartView(s),
    final GuidedHandStep s => GuidedHandView(s),
    final LaunchStep s => LaunchView(s),
    GeneratedCountStep() || GeneratedTagStep() => throw ArgumentError.value(
      step.id,
      'step',
      'resolve generated steps before showing them',
    ),
  };
}
