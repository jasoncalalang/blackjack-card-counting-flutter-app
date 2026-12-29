import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  // STUB(drills-count)
  @override
  Widget build(BuildContext context) =>
      const DestinationScaffold(title: 'Practice', body: SizedBox.shrink());
}
