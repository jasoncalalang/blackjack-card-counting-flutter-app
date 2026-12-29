import 'package:material_ui/material_ui.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/ui/ui.dart';

/// What a drill run needs. DrillScreen builds it after setup.
class DrillRun {
  const DrillRun({
    required this.id,
    required this.level,
    required this.system,
    required this.variant,
    this.focus = const [],
  });
  final DrillId id;
  final DrillLevel level;
  final CountingSystem system;
  final String variant;
  final List<String> focus;
}

/// One mistake line on the results screen.
class DrillMistake {
  const DrillMistake(this.question, this.answer, this.given);
  final String question, answer, given;
}

/// Frame for a running drill: X with the leave question, '12 of 20', streak
/// from 3 up, stimulus and answers. onEnd(completed: false) on leaving early.
class DrillFrame extends StatelessWidget {
  const DrillFrame({
    super.key,
    required this.run,
    required this.session,
    required this.stimulus,
    required this.answers,
    this.feedback,
    this.trailing,
    required this.onLeave,
  });
  final DrillRun run;
  final DrillSession session;
  final Widget stimulus, answers;
  final Widget? feedback, trailing;
  final VoidCallback onLeave; // caller finishes the session as not completed
  @override
  Widget build(BuildContext context) {
    // STUB(drills-count): no leave question or streak yet.
    return StepScaffold(
      title: run.id.title,
      onClose: onLeave,
      progressText: '${session.attempts} of ${run.level.items}',
      trailing: trailing,
      exhibit: stimulus,
      body: feedback ?? const SizedBox.shrink(),
      bottom: answers,
    );
  }
}

/// Every drill widget has this shape and calls onFinished exactly once.
/// DrillScreen saves the result and shows the results screen.
typedef DrillFinished = void Function(
  DrillResult result,
  List<DrillMistake> mistakes,
);
