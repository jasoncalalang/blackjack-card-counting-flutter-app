import 'dart:math' as math;

import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/ui/feedback.dart';
import 'package:ace_count/ui/layout.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Chart from chartCode(). Fits ten columns from 320 wide; with large text it
/// scrolls sideways under fixed row labels. The dealer row stays in view while
/// the page scrolls.
class StrategyGrid extends StatelessWidget {
  const StrategyGrid({
    super.key,
    required this.table,
    required this.rules,
    this.onTap,
    this.highlight,
    this.marks = const {},
    this.showHighlight = false,
  });
  final ChartTable table;
  final GameRules rules;
  final void Function(int row, int up)? onTap;
  final ({int row, int up})? highlight;
  final bool showHighlight; // scroll the page to the highlighted square
  final Map<({int row, int up}), bool> marks; // answered cells: right or wrong

  static const _ups = [2, 3, 4, 5, 6, 7, 8, 9, 10, 11];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    final rows = chartRows(table);
    final headerW = math.max(44.0, scaler.scale(44));
    final cellH = math.max(32.0, scaler.scale(18) + 12);
    final style = text.labelMedium!.copyWith(
      color: scheme.onSurface,
      height: 1.2,
    );

    Widget heading(String label, double width) => Container(
      width: width,
      height: cellH,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        border: Border.all(color: scheme.outlineVariant, width: 0.5),
      ),
      child: Text(label, maxLines: 1, softWrap: false, style: style),
    );

    return LayoutBuilder(
      builder: (context, box) {
        final room = box.maxWidth.isFinite ? box.maxWidth : 0.0;
        final cellW = [
          (room - headerW) / 10,
          24.0,
          scaler.scale(13) * 1.8,
        ].reduce(math.max);
        final dealerRow = ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final up in _ups) heading(up == 11 ? 'A' : '$up', cellW),
            ],
          ),
        );
        final cells = _pinned(
          context,
          cellH: cellH,
          header: dealerRow,
          rows: [
            for (final row in rows)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final up in _ups)
                    _cell(context, row, up, Size(cellW, cellH), style),
                ],
              ),
          ],
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.only(left: headerW, bottom: Space.xs),
              child: Text(
                'Dealer shows',
                style: text.labelMedium!.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: _pinned(
                    context,
                    cellH: cellH,
                    header: heading('', headerW),
                    rows: [
                      for (final row in rows)
                        heading(rowName(table, row), headerW),
                    ],
                  ),
                ),
                Expanded(
                  child: _SidewaysScroll(
                    show: switch (highlight) {
                      null => null,
                      (row: _, :final up) => (
                        (up - _ups.first) * cellW,
                        (up - _ups.first + 1) * cellW,
                      ),
                    },
                    child: cells,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _pinned(
    BuildContext context, {
    required double cellH,
    required Widget header,
    required List<Widget> rows,
  }) => Stack(
    clipBehavior: Clip.none,
    children: [
      Padding(
        padding: EdgeInsets.only(top: cellH),
        child: Column(mainAxisSize: MainAxisSize.min, children: rows),
      ),
      Positioned.fill(
        child: _Sticky(
          grid: context,
          limit: cellH * (rows.length - 1),
          // A tap on the header is not meant for the square under it.
          child: AbsorbPointer(child: header),
        ),
      ),
    ],
  );

  Widget _cell(
    BuildContext context,
    int row,
    int up,
    Size size,
    TextStyle style,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final code = chartCode(table, row, up, rules);
    final (fill, ink) = chartColors(context, code);
    final at = (row: row, up: up);
    final lit = highlight == at;
    final mark = marks[at];
    final onTap = this.onTap;
    final cell = Ink(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        color: fill,
        border: lit
            ? Border.all(color: scheme.primary, width: 3)
            : Border.all(color: scheme.outlineVariant, width: 0.5),
      ),
      // The second ring keeps the highlight clear on dark fills.
      child: Container(
        alignment: Alignment.center,
        decoration: lit ? BoxDecoration(border: Border.all(color: ink)) : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (mark != null)
              Icon(mark ? Icons.check : Icons.close, size: 10, color: ink),
            Text(
              code,
              maxLines: 1,
              softWrap: false,
              style: style.copyWith(
                color: ink,
                height: mark == null ? null : 1,
              ),
            ),
          ],
        ),
      ),
    );
    final square = Semantics(
      container: true,
      button: onTap == null ? null : true,
      selected: lit ? true : null,
      label: [
        describeCell(table, row, up),
        describeCode(code),
        if (mark != null) mark ? 'you were right' : 'you missed this',
      ].join(', '),
      onTap: onTap == null ? null : () => onTap(row, up),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null
            ? cell
            : InkWell(onTap: () => onTap(row, up), child: cell),
      ),
    );
    // The dealer row covers the top of the page.
    return lit && showHighlight
        ? Reveal(above: size.height, child: square)
        : square;
  }
}

/// Scrolls sideways, and brings the span [show] into view when it first
/// appears and whenever it changes.
class _SidewaysScroll extends StatefulWidget {
  const _SidewaysScroll({required this.show, required this.child});
  final (double, double)? show;
  final Widget child;

  @override
  State<_SidewaysScroll> createState() => _SidewaysScrollState();
}

class _SidewaysScrollState extends State<_SidewaysScroll> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bring());
  }

  @override
  void didUpdateWidget(_SidewaysScroll old) {
    super.didUpdateWidget(old);
    if (old.show != widget.show) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bring());
    }
  }

  void _bring() {
    final show = widget.show;
    if (show == null || !mounted || !_scroll.hasClients) return;
    final at = _scroll.position;
    final (left, right) = show;
    if (left >= at.pixels && right <= at.pixels + at.viewportDimension) return;
    final middle = (left + right - at.viewportDimension) / 2;
    _scroll.jumpTo(middle.clamp(0, at.maxScrollExtent).toDouble());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    child: widget.child,
  );
}

/// Keeps the dealer row where the page is. The page only tells when it is
/// scrolled, not when a layout moved it, so the place is compared after every
/// frame. That is one comparison, and it asks for no frames of its own.
class _Sticky extends StatefulWidget {
  const _Sticky({required this.grid, required this.limit, required this.child});
  final BuildContext grid;
  final double limit;
  final Widget child;

  @override
  State<_Sticky> createState() => _StickyState();
}

class _StickyState extends State<_Sticky> {
  final _drawnAt = _DrawnAt();
  ScrollPosition? _page;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_check);
  }

  void _check(Duration _) {
    if (!mounted) return;
    if (_page case final page? when page.hasPixels) _drawnAt.check(page.pixels);
    WidgetsBinding.instance.addPostFrameCallback(_check);
  }

  @override
  void dispose() {
    _drawnAt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _page = Scrollable.maybeOf(widget.grid, axis: Axis.vertical)?.position;
    return Flow(
      clipBehavior: Clip.none,
      delegate: _StickyDelegate(
        page: _page,
        drawnAt: _drawnAt,
        grid: widget.grid,
        limit: widget.limit,
      ),
      children: [widget.child],
    );
  }
}

/// Where the page was when the header was last painted.
class _DrawnAt extends ChangeNotifier {
  double? pixels;
  void check(double now) {
    if (pixels != now) notifyListeners();
  }
}

/// Paints the header lower by however far the grid's top has scrolled out of
/// the page, so it stays in view.
class _StickyDelegate extends FlowDelegate {
  _StickyDelegate({
    required this.page,
    required this.drawnAt,
    required this.grid,
    required this.limit,
  }) : super(repaint: Listenable.merge([page, drawnAt]));
  final ScrollPosition? page;
  final _DrawnAt drawnAt;
  final BuildContext grid;
  final double limit;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      constraints.loosen();

  @override
  void paintChildren(FlowPaintingContext context) {
    var down = 0.0;
    final box = grid.mounted ? grid.findRenderObject() : null;
    if (page != null && page!.hasPixels && box is RenderBox && box.attached) {
      drawnAt.pixels = page!.pixels;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport != null) {
        // The rows start below the 'Dealer shows' caption.
        final top = viewport.getOffsetToReveal(box, 0).offset;
        final caption = box.size.height - context.size.height;
        down = (page!.pixels - top - caption).clamp(0, limit);
      }
    }
    context.paintChild(0, transform: Matrix4.translationValues(0, down, 0));
  }

  @override
  bool shouldRepaint(_StickyDelegate old) =>
      old.page != page || old.grid != grid || old.limit != limit;
}

/// The letters used under [rules], with their meaning in words.
class StrategyLegend extends StatelessWidget {
  const StrategyLegend({super.key, required this.rules});
  final GameRules rules;

  static const _order = ['H', 'S', 'D', 'Ds', 'P', 'Rh', 'Rs', 'Rp'];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    final used = {
      for (final table in ChartTable.values)
        for (final row in chartRows(table))
          for (final up in StrategyGrid._ups) chartCode(table, row, up, rules),
    };
    return Wrap(
      spacing: Space.l,
      runSpacing: Space.s,
      children: [
        for (final code in _order.where(used.contains))
          Semantics(
            container: true,
            label: _sentence(describeCode(code)),
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: scaler.scale(13) + 17,
                  height: scaler.scale(18) + 6,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: chartColors(context, code).$1,
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                  child: Text(
                    code,
                    maxLines: 1,
                    softWrap: false,
                    style: text.labelMedium!.copyWith(
                      color: chartColors(context, code).$2,
                    ),
                  ),
                ),
                const SizedBox(width: Space.s),
                Flexible(
                  child: Text(
                    _sentence(describeCode(code)),
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static String _sentence(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// One line with its last point labelled.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    required this.endLabel,
    required this.semanticLabel,
  });
  final List<double> values; // 0..1
  final String endLabel, semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: semanticLabel,
    excludeSemantics: true,
    child: Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 40,
            child: CustomPaint(
              painter: _SparkPainter(
                values,
                Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
        const SizedBox(width: Space.s),
        Text(
          endLabel,
          style: Theme.of(context).textTheme.titleSmall!
              .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    ),
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.colour);
  final List<double> values;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const pad = 5.0;
    final w = size.width - 2 * pad, h = size.height - 2 * pad;
    Offset at(int i) => Offset(
      pad + (values.length == 1 ? w : w * i / (values.length - 1)),
      pad + h * (1 - values[i].clamp(0, 1)),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(at(values.length - 1), 4, Paint()..color = colour);
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.colour != colour || !identical(old.values, values);
}

/// Horizontal labelled bars, no axis. When any value is negative, all bars
/// start from a zero line in the middle and negative ones run left.
class BarList extends StatelessWidget {
  const BarList({super.key, required this.bars});
  final List<({String label, double value, String text})> bars;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final most = bars.fold(0.0, (m, b) => math.max(m, b.value.abs()));
    final signedBars = bars.any((b) => b.value < 0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.m,
      children: [
        for (final bar in bars)
          Semantics(
            container: true,
            label: '${spokenText(bar.label)}, ${spokenText(bar.text)}',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: Space.m,
                  children: [
                    Text(bar.label, style: text.bodyMedium),
                    Text(
                      bar.text,
                      style: text.titleSmall!.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.xs),
                SizedBox(
                  height: 12,
                  child: CustomPaint(
                    painter: _BarPainter(
                      share: most == 0 ? 0 : bar.value / most,
                      fromMiddle: signedBars,
                      colour: scheme.primary,
                      zero: scheme.outline,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.share,
    required this.fromMiddle,
    required this.colour,
    required this.zero,
  });
  final double share;
  final bool fromMiddle;
  final Color colour, zero;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = fromMiddle ? size.width / 2 : 0.0;
    final end = origin + share * (size.width - origin);
    final bar = Rect.fromLTRB(
      math.min(origin, end),
      0,
      math.max(origin, end),
      size.height,
    );
    canvas.drawRect(bar, Paint()..color = colour);
    canvas.drawLine(
      Offset(origin, -2),
      Offset(origin, size.height + 2),
      Paint()
        ..color = zero
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.share != share ||
      old.fromMiddle != fromMiddle ||
      old.colour != colour ||
      old.zero != zero;
}
