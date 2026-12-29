import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  // STUB(home-settings-stats)
  @override
  Widget build(BuildContext context) =>
      const DestinationScaffold(title: 'Progress', body: SizedBox.shrink());
}
