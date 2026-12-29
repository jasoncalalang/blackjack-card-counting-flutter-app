import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class PracticeCounterScreen extends StatefulWidget {
  const PracticeCounterScreen({super.key});

  @override
  State<PracticeCounterScreen> createState() => _PracticeCounterScreenState();
}

class _PracticeCounterScreenState extends State<PracticeCounterScreen> {
  // STUB(counter-and-reference)
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Practice counter')),
    body: const Text(AppText.practiceOnly),
  );
}
