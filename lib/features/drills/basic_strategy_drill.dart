import 'package:ace_count/features/drills/decision_view.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:material_ui/material_ui.dart';

/// The right play from the charts. Levels 1 to 3 filter to hard, soft and pair
/// hands; a run with a focus asks only the hands the learner has missed.
class BasicStrategyDrill extends StatefulWidget {
  const BasicStrategyDrill({
    super.key,
    required this.run,
    required this.onFinished,
  });
  final DrillRun run;
  final DrillFinished onFinished;
  @override
  State<BasicStrategyDrill> createState() => _BasicStrategyDrillState();
}

class _BasicStrategyDrillState extends State<BasicStrategyDrill> {
  @override
  Widget build(BuildContext context) => DecisionView(
    run: widget.run,
    deviations: false,
    onFinished: widget.onFinished,
  );
}
