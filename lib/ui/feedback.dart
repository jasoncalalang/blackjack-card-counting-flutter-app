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

  static void right(BuildContext context) {
    if (_on(context)) HapticFeedback.lightImpact();
  }

  static void wrong(BuildContext context) {
    if (_on(context)) HapticFeedback.mediumImpact();
  }

  static bool _on(BuildContext context) =>
      SettingsScope.maybeOf(context)?.haptics ?? true;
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

/// [text] with signs a screen reader may skip written out: '−4' is 'minus 4'.
String spokenText(String text) => text
    .replaceAllMapped(RegExp(r'\+(?=\d)'), (_) => 'plus ')
    .replaceAllMapped(RegExp('\u2212(?=\\d)'), (_) => 'minus ');

/// Reads [label] out in place of what [child] says, again each time it changes
/// while [live]. The label has to be on the live node itself: a live region
/// around labelled children stays silent.
class LiveLabel extends StatelessWidget {
  const LiveLabel({
    super.key,
    required this.label,
    this.live = true,
    required this.child,
  });
  final String label;
  final bool live;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: live,
    label: spokenText(label),
    excludeSemantics: true,
    child: child,
  );
}

/// Gives [child] the screen reader's focus when it first appears, for a new
/// page inside the same route.
class FocusOnAppear extends StatefulWidget {
  const FocusOnAppear({super.key, required this.child});
  final Widget child;

  @override
  State<FocusOnAppear> createState() => _FocusOnAppearState();
}

class _FocusOnAppearState extends State<FocusOnAppear> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !SemanticsBinding.instance.semanticsEnabled) return;
      context.findRenderObject()?.sendSemanticsEvent(
        const FocusSemanticEvent(),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Icon + 'Right' or 'Not quite' + message. Announces itself once, unless
/// something else already says it ([announced] false).
class FeedbackPanel extends StatelessWidget {
  const FeedbackPanel({
    super.key,
    required this.correct,
    required this.message,
    this.title,
    this.child,
    this.onTable = false,
    this.announced = true,
  });
  final bool correct, onTable, announced;
  final String message;
  final String? title;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = AceColors.of(context);
    final text = Theme.of(context).textTheme;
    final light = Theme.of(context).brightness == Brightness.light;
    final heading = title ?? (correct ? 'Right' : 'Not quite');
    final Color fill, ink, mark;
    if (onTable) {
      fill = c.tableRaised;
      ink = c.onTable;
      mark = switch ((correct, light)) {
        (true, true) => c.rightContainer,
        (true, false) => c.right,
        (false, true) => c.wrongContainer,
        (false, false) => c.wrong,
      };
    } else {
      fill = correct ? c.rightContainer : c.wrongContainer;
      ink = correct ? c.onRightContainer : c.onWrongContainer;
      mark = ink;
    }
    return _Announced(
      message: spokenText('$heading. $message'),
      aloud: announced,
      child: Container(
        padding: const EdgeInsets.all(Space.m),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(12),
          border: onTable ? Border.all(color: c.tableLine) : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              correct ? Icons.check_circle_outline : Icons.info_outline,
              color: mark,
            ),
            const SizedBox(width: Space.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(heading, style: text.titleSmall!.copyWith(color: ink)),
                  if (message.isNotEmpty)
                    Text(
                      message,
                      semanticsLabel: spokenText(message),
                      style: text.bodyMedium!.copyWith(color: ink),
                    ),
                  if (child case final child?)
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s),
                      child: DefaultTextStyle.merge(
                        style: text.bodyMedium!.copyWith(color: ink),
                        child: child,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rises into place and tells screen readers once per message, either by an
/// announcement or as a live region, never both.
class _Announced extends StatefulWidget {
  const _Announced({
    required this.message,
    required this.aloud,
    required this.child,
  });
  final String message;
  final bool aloud;
  final Widget child;
  @override
  State<_Announced> createState() => _AnnouncedState();
}

class _AnnouncedState extends State<_Announced>
    with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _in.duration = motionOf(context, Motion.feedback);
    _in.forward();
    _say();
  }

  @override
  void didUpdateWidget(_Announced old) {
    super.didUpdateWidget(old);
    if (old.message != widget.message) _say();
  }

  void _say() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && widget.aloud) announce(context, widget.message);
  });

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: widget.aloud && !MediaQuery.supportsAnnounceOf(context),
    child: AnimatedBuilder(
      animation: _in,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _in.value,
        alwaysIncludeSemantics: true,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - _in.value)),
          child: child,
        ),
      ),
    ),
  );
}
