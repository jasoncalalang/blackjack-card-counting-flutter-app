import 'package:ace_count/features/learn/player/step_frame.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Answer flow shared by the question steps. In a lesson the first wrong
/// answer gives a hint and another try, and the second shows the worked
/// answer. In a quiz there is one try.
mixin TwoTries<T extends StatefulWidget> on State<T> {
  int _tries = 0;
  bool _allFirst = true; // until a first try is wrong anywhere in the step
  bool _reported = false;
  bool? _ok; // the latest answer; null before one
  bool _settled = false;
  String _message = '';

  /// The current question is finished, right or not.
  bool get settled => _settled;

  /// A wrong first answer in a lesson: there is a hint and another try.
  bool get tryAgain => _ok == false && !_settled;

  /// Settled on a wrong answer, so the worked answer should be on screen.
  bool get showWorked => _settled && _ok == false;

  /// Grades one answer. Set [last] when no question follows in this step.
  void grade(
    bool ok, {
    required String right,
    required String hint,
    required String worked,
    bool last = true,
  }) {
    if (_settled) return;
    final host = StepHost.of(context);
    setState(() {
      _tries++;
      _ok = ok;
      if (!ok) _allFirst = false;
      _settled = ok || host.quiz || _tries > 1;
      _message = ok ? right : (_settled ? worked : hint);
    });
    ok ? Haptics.right(context) : Haptics.wrong(context);
    if (_settled && last) report();
  }

  /// Tells the player this step is finished. Later calls do nothing.
  void report() {
    if (_reported) return;
    _reported = true;
    StepHost.of(context).onAnswered(_allFirst);
  }

  /// Clears the answer for the next question of the same step. Call inside
  /// setState.
  void nextQuestion() {
    _tries = 0;
    _ok = null;
    _settled = false;
    _message = '';
  }

  /// The panel for the latest answer, or null before one.
  Widget? feedbackPanel({Widget? child}) {
    final ok = _ok;
    if (ok == null) return null;
    return FeedbackPanel(
      key: ValueKey('$_tries $_message'),
      correct: ok,
      message: _message,
      child: child,
    );
  }
}
