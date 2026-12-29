import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/ui/feedback.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Big number with its name under it. hidden: an eye-off icon and no value in
/// the picture or the semantics.
class CountReadout extends StatelessWidget {
  const CountReadout({
    super.key,
    required this.value,
    required this.label,
    this.hidden = false,
    this.onTable = false,
  });
  final int value;
  final String label;
  final bool hidden, onTable;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final c = AceColors.of(context);
    final style = text.displayLarge!.copyWith(
      color: onTable ? c.onTable : scheme.onSurface,
      fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.w500 : null,
    );
    return Semantics(
      container: true,
      label: hidden ? '$label, hidden' : label,
      value: hidden ? null : spokenSigned(value),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: hidden
                ? SizedBox(
                    height: MediaQuery.textScalerOf(context).scale(68),
                    child: Icon(
                      Icons.visibility_off_outlined,
                      size: 40,
                      color: style.color,
                    ),
                  )
                : Text(signed(value), maxLines: 1, style: style),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(
              color: onTable ? c.onTableMuted : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// An amount of practice chips. Neutral colour: money is never right or wrong.
class ChipAmount extends StatelessWidget {
  const ChipAmount(this.amount, {super.key, this.style});
  final Cents amount;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text(
    formatChips(amount),
    semanticsLabel: '${spokenText(formatChips(amount))} practice chips',
    style: (style ?? Theme.of(context).textTheme.titleSmall!).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

/// Four strokes and a fifth across them: the app's mark for something done.
class TallyMark extends StatelessWidget {
  const TallyMark({super.key, this.size = 24, this.color, this.semanticLabel});
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    image: semanticLabel == null ? null : true,
    child: CustomPaint(
      size: Size.square(size),
      painter: _TallyPainter(color ?? Theme.of(context).colorScheme.primary),
    ),
  );
}

class _TallyPainter extends CustomPainter {
  _TallyPainter(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final p = Paint()
      ..color = colour
      ..strokeWidth = s * .09
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final x = s * (.23 + i * .18);
      canvas.drawLine(Offset(x, s * .16), Offset(x, s * .84), p);
    }
    canvas.drawLine(Offset(s * .07, s * .7), Offset(s * .93, s * .3), p);
  }

  @override
  bool shouldRepaint(_TallyPainter old) => old.colour != colour;
}

/// End of a drill, quiz or shoe: score, one plain sentence, how it compares,
/// then anything the caller adds, such as mistakes.
class ResultSummary extends StatelessWidget {
  const ResultSummary({
    super.key,
    required this.score,
    required this.message,
    this.comparison,
    this.newBest = false,
    this.child,
  });
  final String score; // '18 of 20'
  final String message;
  final String? comparison; // 'Best so far: 94%'
  final bool newBest;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // It takes the place of the last question, so it asks for the focus.
        // One node, so that the sentence is read with the score.
        FocusOnAppear(
          child: Semantics(
            container: true,
            header: true,
            label: spokenText('$score. $message'),
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(score, style: text.displaySmall),
                const SizedBox(height: Space.s),
                Text(message, style: text.bodyLarge),
              ],
            ),
          ),
        ),
        if (newBest)
          Padding(
            padding: const EdgeInsets.only(top: Space.m),
            child: Row(
              children: [
                const TallyMark(),
                const SizedBox(width: Space.s),
                Expanded(child: Text('New best', style: text.titleSmall)),
              ],
            ),
          ),
        if (comparison case final comparison?)
          Padding(
            padding: const EdgeInsets.only(top: Space.s),
            child: Text(
              comparison,
              semanticsLabel: spokenText(comparison),
              style: text.bodyMedium!.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        if (child case final child?)
          Padding(
            padding: const EdgeInsets.only(top: Space.xl),
            child: child,
          ),
      ],
    );
  }
}
