import 'package:material_ui/material_ui.dart';
import 'package:ace_count/features/drills/drill_shell.dart';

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
  // STUB(drills-decision)
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
