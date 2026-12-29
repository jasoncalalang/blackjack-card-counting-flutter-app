import 'package:material_ui/material_ui.dart';
import 'package:ace_count/features/drills/drill_shell.dart';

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
  // STUB(drills-decision)
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
