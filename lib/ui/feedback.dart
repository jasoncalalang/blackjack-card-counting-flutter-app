import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Respect the haptics setting.
abstract final class Haptics {
  static void select(BuildContext context) {
    if (_on(context)) HapticFeedback.selectionClick();
  }

  static bool _on(BuildContext context) =>
      SettingsScope.maybeOf(context)?.haptics ?? true;
  static void right(BuildContext context) {
    if (_on(context)) HapticFeedback.lightImpact();
  }

  static void wrong(BuildContext context) {
    if (_on(context)) HapticFeedback.mediumImpact();
  }
}

/// SemanticsService.sendAnnouncement when supported; otherwise does nothing
/// and returns false, so the caller's widget should be a live region.
bool announce(BuildContext context, String message) {
  if (!MediaQuery.supportsAnnounceOf(context)) return false;
  SemanticsService.sendAnnouncement(
    View.of(context),
    message,
    Directionality.of(context),
  );
  return true;
}

/// Icon + 'Right' or 'Not quite' + message. Announces itself once.
class FeedbackPanel extends StatelessWidget {
  const FeedbackPanel({
    super.key,
    required this.correct,
    required this.message,
    this.title,
    this.child,
    this.onTable = false,
  });
  final bool correct, onTable;
  final String message;
  final String? title;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    final c = AceColors.of(context);
    final ink = correct ? c.onRightContainer : c.onWrongContainer;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(Space.m),
        decoration: BoxDecoration(
          color: correct ? c.rightContainer : c.wrongContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              correct ? Icons.check_circle_outline : Icons.info_outline,
              color: ink,
            ),
            const SizedBox(width: Space.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title ?? (correct ? 'Right' : 'Not quite'),
                    style: Theme.of(context).textTheme.titleSmall!
                        .copyWith(color: ink),
                  ),
                  Text(message, style: TextStyle(color: ink)),
                  ?child,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
