import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/learn/content/lessons.dart';
import 'package:ace_count/features/learn/player/lesson_player.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.args});
  final LessonArgs args;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  @override
  Widget build(BuildContext context) {
    final all = lessons;
    final at = all.indexWhere((l) => l.id == widget.args.lessonId);
    if (at < 0) {
      return Scaffold(
        appBar: AppBar(title: const Text('Lesson')),
        body: Center(
          child: EmptyState(
            message: 'This lesson is not available.',
            actionLabel: 'Back to lessons',
            onAction: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    }
    return LessonPlayer(
      lesson: all[at],
      next: all.elementAtOrNull(at + 1),
      quizOnly: widget.args.quizOnly,
      openSteps: widget.args.steps,
    );
  }
}
