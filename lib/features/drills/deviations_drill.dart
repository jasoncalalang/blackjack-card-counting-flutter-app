import 'package:ace_count/features/drills/decision_view.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:material_ui/material_ui.dart';

/// Plays that depend on the Hi-Lo true count, insurance included.
class DeviationsDrill extends StatefulWidget {
  const DeviationsDrill({
    super.key,
    required this.run,
    required this.onFinished,
  });
  final DrillRun run;
  final DrillFinished onFinished;
  @override
  State<DeviationsDrill> createState() => _DeviationsDrillState();
}

class _DeviationsDrillState extends State<DeviationsDrill> {
  @override
  Widget build(BuildContext context) => DecisionView(
    run: widget.run,
    deviations: true,
    onFinished: widget.onFinished,
  );
}
