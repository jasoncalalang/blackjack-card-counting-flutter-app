import 'dart:math' as math;

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Largest card that fits [count] in one row, up to [max].
double cardWidthFor(double available, int count, {double max = 96}) {
  if (!available.isFinite) return max;
  final gaps = Space.s * (count - 1);
  return ((available - gaps) / count).clamp(44, max);
}

/// Spoken text for a row of cards.
String spokenCards(Iterable<PlayingCard> cards) =>
    cards.map((c) => c.spoken).join(', ');

/// The count after each card.
List<int> runningTotals(
  List<PlayingCard> cards, {
  int start = 0,
  CountingSystem system = CountingSystem.hiLo,
}) {
  var total = start;
  return [for (final card in cards) total += system.tag(card.rank)];
}

class ExhibitView extends StatelessWidget {
  const ExhibitView(this.exhibit, {super.key});
  final Exhibit exhibit;

  @override
  Widget build(BuildContext context) => switch (exhibit) {
    CardsExhibit(:final cards, :final showTags, showRunning: false) =>
      _TaggedCards(PlayingCard.parseAll(cards), showTags: showTags),
    CardsExhibit(:final cards) => _RunningCards(PlayingCard.parseAll(cards)),
    BarsExhibit(:final bars, :final note) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BarList(bars: bars),
        if (note != null) ...[
          const SizedBox(height: Space.s),
          Text(
            note,
            semanticsLabel: spokenText(note),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    ),
    RailExhibit(:final values) => _SteppedRail(values),
    TrayExhibit(:final totalDecks, :final decksInTray) => DeckTray(
      totalDecks: totalDecks,
      decksInTray: decksInTray,
    ),
    GridExhibit(:final header, :final rows) => _Grid(header, rows),
  };
}

/// Cards at a readable size, with their values when asked for.
class _TaggedCards extends StatelessWidget {
  const _TaggedCards(this.cards, {required this.showTags});
  final List<PlayingCard> cards;
  final bool showTags;

  @override
  Widget build(BuildContext context) {
    final tags = [for (final c in cards) CountingSystem.hiLo.tag(c.rank)];
    return LayoutBuilder(
      builder: (context, box) => CardFan(
        cards: cards,
        width: cardWidthFor(box.maxWidth, cards.length),
        tags: showTags ? tags : null,
        semanticLabel: showTags
            ? [
                for (final (i, c) in cards.indexed)
                  '${c.spoken} ${spokenSigned(tags[i])}',
              ].join(', ')
            : spokenCards(cards),
      ),
    );
  }
}

/// Adds one card per tap and keeps the running count beside it.
class _RunningCards extends StatefulWidget {
  const _RunningCards(this.cards);
  final List<PlayingCard> cards;

  @override
  State<_RunningCards> createState() => _RunningCardsState();
}

class _RunningCardsState extends State<_RunningCards> {
  int _shown = 1;

  @override
  Widget build(BuildContext context) {
    final totals = runningTotals(widget.cards);
    final more = _shown < widget.cards.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CardStrip(
          cards: widget.cards.take(_shown).toList(),
          captions: [for (final n in totals.take(_shown)) signed(n)],
        ),
        const SizedBox(height: Space.m),
        CountRail(value: totals[_shown - 1], label: 'Running count'),
        TextButton(
          onPressed: () => setState(() => _shown = more ? _shown + 1 : 1),
          child: Text(more ? 'Add the next card' : 'Play it again'),
        ),
      ],
    );
  }
}

class _SteppedRail extends StatefulWidget {
  const _SteppedRail(this.values);
  final List<int> values;

  @override
  State<_SteppedRail> createState() => _SteppedRailState();
}

class _SteppedRailState extends State<_SteppedRail> {
  int _at = 0;

  @override
  Widget build(BuildContext context) {
    final values = widget.values;
    final more = _at < values.length - 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CountRail(value: values[_at], label: 'Count'),
        if (values.length > 1)
          TextButton(
            onPressed: () => setState(() => _at = more ? _at + 1 : 0),
            child: Text(
              more
                  ? 'Move from ${signed(values[_at])} to ${signed(values[_at + 1])}'
                  : 'Show it again',
              semanticsLabel: more
                  ? 'Move from ${spokenSigned(values[_at])} to '
                        '${spokenSigned(values[_at + 1])}'
                  : null,
            ),
          ),
      ],
    );
  }
}

/// A small table. It becomes a list of rows when text is large or when a column
/// would be narrower than its longest word.
class _Grid extends StatelessWidget {
  const _Grid(this.header, this.rows);
  final List<String> header;
  final List<List<String>> rows;

  /// Width of the longest word in each column, with its padding.
  List<double> _wordWidths(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bold = MediaQuery.boldTextOf(context)
        ? const TextStyle(fontWeight: FontWeight.bold)
        : null;
    double width(String cell, TextStyle style) {
      var most = 0.0;
      for (final word in cell.split(' ')) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style.merge(bold)),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        most = math.max(most, painter.width);
        painter.dispose();
      }
      return most.ceilToDouble() + 2 * Space.xs;
    }

    return [
      for (final (i, head) in header.indexed)
        rows.fold(
          width(head, text.labelMedium!),
          (most, row) => math.max(most, width(row[i], text.bodyMedium!)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final words = _wordWidths(context);
    final needed = words.fold(0.0, (sum, w) => sum + w);
    return LayoutBuilder(
      builder: (context, box) => _table(
        context,
        words,
        list: largeText(context) || needed > box.maxWidth,
      ),
    );
  }

  Widget _table(
    BuildContext context,
    List<double> words, {
    required bool list,
  }) {
    final text = Theme.of(context).textTheme;
    if (list) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const Divider(),
            Text(row.first, style: text.titleSmall),
            for (var c = 1; c < row.length; c++)
              LabelValue(header.elementAtOrNull(c) ?? '', row[c]),
          ],
        ],
      );
    }
    final line = BorderSide(
      color: Theme.of(context).colorScheme.outlineVariant,
    );
    TableRow tableRow(
      List<String> cells,
      TextStyle? style, {
      bool head = false,
    }) => TableRow(
      children: [
        for (final cell in cells)
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: Space.s,
              horizontal: Space.xs,
            ),
            child: Semantics(
              header: head,
              child: Text(cell, semanticsLabel: spokenText(cell), style: style),
            ),
          ),
      ],
    );
    return Table(
      border: TableBorder(horizontalInside: line),
      columnWidths: {
        for (final (i, word) in words.indexed)
          i: MaxColumnWidth(
            FlexColumnWidth(i == 0 && header.length > 3 ? 1.6 : 1),
            FixedColumnWidth(word),
          ),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        tableRow(header, text.labelMedium, head: true),
        for (final row in rows) tableRow(row, text.bodyMedium),
      ],
    );
  }
}

/// A picture with the numbers a question depends on, kept together so that
/// they are the first thing on a short screen.
class CountedExhibit extends StatelessWidget {
  const CountedExhibit({super.key, required this.counts, required this.child});
  final List<(String, String)> counts;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      child,
      const SizedBox(height: Space.s),
      for (final (label, value) in counts) LabelValue(label, value),
    ],
  );
}

/// What [HandsView] shows, in one sentence for each side.
String spokenHands(
  List<PlayingCard> player,
  List<PlayingCard> dealer, {
  int dealerHidden = 0,
}) => [
  if (dealer.isNotEmpty) _spokenSide('Dealer', dealer, dealerHidden),
  if (player.isNotEmpty) _spokenSide('You', player, 0),
].join('. ');

String _spokenSide(String who, List<PlayingCard> cards, int hidden) =>
    '$who: ${spokenCards(cards)}'
    '${hidden > 0 ? ', one card face down' : ''}${_about(cards)}';

String _about(List<PlayingCard> cards) =>
    cards.length > 1 ? ', ${BlackjackHand(cards).describe}' : '';

/// The dealer's upcard and the learner's hand, with a word about each.
class HandsView extends StatelessWidget {
  const HandsView({
    super.key,
    required this.player,
    required this.dealer,
    this.dealerHidden = 0,
    this.onTable = false,
  });
  final List<PlayingCard> player, dealer;
  final int dealerHidden;
  final bool onTable;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleSmall!
        .copyWith(color: onTable ? AceColors.of(context).onTable : null);
    Widget side(String who, List<PlayingCard> cards, int hidden) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text('$who${_about(cards)}', style: style)),
        const SizedBox(height: Space.s),
        CardFan(
          cards: cards,
          hidden: hidden,
          width: 76,
          semanticLabel: _spokenSide(who, cards, hidden),
        ),
      ],
    );
    return Wrap(
      spacing: Space.xl,
      runSpacing: Space.l,
      children: [
        if (dealer.isNotEmpty) side('Dealer', dealer, dealerHidden),
        if (player.isNotEmpty) side('You', player, 0),
      ],
    );
  }
}

/// Cards with the count written under each one: the worked replay.
class WorkedCount extends StatelessWidget {
  const WorkedCount({
    super.key,
    required this.cards,
    this.start = 0,
    this.system = CountingSystem.hiLo,
  });
  final List<PlayingCard> cards;
  final int start;
  final CountingSystem system;

  @override
  Widget build(BuildContext context) => CardStrip(
    cards: cards,
    captions: [
      for (final n in runningTotals(cards, start: start, system: system))
        signed(n),
    ],
  );
}
