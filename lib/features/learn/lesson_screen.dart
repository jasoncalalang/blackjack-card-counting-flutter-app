import 'package:ace_count/core/routes.dart';
import 'package:material_ui/material_ui.dart';

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.args});
  final LessonArgs args;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  // STUB(tutorial-ui)
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.args.lessonId)),
    body: const SizedBox.shrink(),
  );
}
