import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  // STUB(tutorial-ui)
  @override
  Widget build(BuildContext context) =>
      const DestinationScaffold(title: 'Learn', body: SizedBox.shrink());
}
