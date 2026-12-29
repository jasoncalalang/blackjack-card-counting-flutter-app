import 'dart:math' as math;

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/features/table/table_controller.dart';
import 'package:ace_count/features/table/table_text.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Leave, decks left, practice chips, hint and options.
class TableBar extends StatelessWidget {
  const TableBar({
    super.key,
    required this.table,
    required this.text,
    required this.onOptions,
    required this.onTray,
  });
  final TableController table;
  final TextTheme text;
  final VoidCallback onOptions, onTray;

  @override
  Widget build(BuildContext context) {
    final c = AceColors.of(context);
    final decks = '${plural(table.decksLeft, 'deck')} left'.replaceFirst(
      '${table.decksLeft}',
      formatDecks(table.decksLeft),
    );
    return Row(
      children: [
        IconButton(
          tooltip: 'Leave table',
          color: c.onTable,
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: table.options.trayInsteadOfNumber
                ? IconButton(
                    tooltip: 'Look at the discard tray',
                    color: c.onTable,
                    onPressed: onTray,
                    icon: const Icon(Icons.inventory_2_outlined),
                  )
                : Text(
                    decks,
                    style: text.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
        ),
        const SizedBox(width: Space.s),
        ChipAmount(table.bankroll, style: text.titleSmall),
        if (table.options.coach != CoachMode.off)
          IconButton(
            tooltip: 'Hint',
            color: c.onTable,
            disabledColor: c.onTableMuted.withValues(alpha: 0.5),
            onPressed: table.canHint ? table.hint : null,
            icon: const Icon(Icons.lightbulb_outline),
          ),
        IconButton(
          tooltip: 'Table options',
          color: c.onTable,
          onPressed: onOptions,
          icon: const Icon(Icons.tune),
        ),
      ],
    );
  }
}

/// Dealer, count and player. Picks the largest cards that fit; scrolls only
/// when even the smallest do not.
class TableFelt extends StatefulWidget {
  const TableFelt({
    super.key,
    required this.table,
    required this.text,
    required this.beside,
  });
  final TableController table;
  final TextTheme text;
  final bool beside; // actions are in a column at the side

  @override
  State<TableFelt> createState() => _TableFeltState();
}

class _TableFeltState extends State<TableFelt> {
  /// A finished split hand chosen from the strip. The hand itself, so that the
  /// choice ends with its round.
  TableHand? _picked;

  TableController get _table => widget.table;
  TextTheme get _text => widget.text;

  static const double _minCard = 78, _maxCard = 196;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final width = box.maxWidth;
      final hands = _table.hands;
      final split = hands.length > 1;
      // A phone on its side is too short for long hands next to each other.
      final sideBySide =
          split && width >= 600 && box.maxHeight >= 400 && scale < 1.5;
      final strip = split && !sideBySide;
      final chrome =
          48 * scale +
          _middle(context, width, scale) +
          (strip ? 56 * scale.clamp(1, 1.6) : 0) +
          (sideBySide ? 28 * scale : 0) +
          Space.xl;
      final free = box.maxHeight - chrome;
      final pair =
          !sideBySide &&
          ((scale >= 1.5 && (split || !widget.beside)) || free < 2 * _minCard);
      final cardWidth = pair
          ? ((width - 36) / 4.2).clamp(48.0, 72.0)
          : math.min(
              (free / 2).clamp(_minCard, _maxCard) / PlayingCardView.aspect,
              (width - 24) / 3.1,
            );

      final dealer = _dealer(cardWidth);
      final picked = hands.indexWhere((hand) => identical(hand, _picked));
      final shown = picked < 0 ? _table.activeHand : picked;
      final player = sideBySide
          ? _allHands(cardWidth, width)
          : _player(shown, cardWidth);
      return CuedScroll.wide(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: Space.s),
          // The scroll view lets it shrink to its cards, off centre.
          constraints: BoxConstraints(
            minWidth: box.maxWidth,
            minHeight: box.maxHeight,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              if (pair) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: dealer),
                    const SizedBox(width: Space.s),
                    Expanded(child: player),
                  ],
                ),
                if (strip)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.s),
                    child: _strip(shown),
                  ),
              ] else
                dealer,
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s),
                child: _CountArea(table: _table, text: _text),
              ),
              if (strip && !pair) _strip(shown),
              if (!pair) player,
              const SizedBox(height: Space.xs),
            ],
          ),
        ),
      );
    },
  );

  /// Height of the count and of the note with it.
  double _middle(BuildContext context, double width, double scale) {
    final note = _table.note;
    final count = _CountArea.shows(_table) || note == null
        ? 72 * scale.clamp(1.0, 1.6)
        : 0.0;
    if (note == null) return count;
    // Beside the words: page and panel padding, the icon and the close button.
    final room = math.min(480, width - 2 * Space.s) - 24 - 24 - Space.s - 48;
    double lines(String words, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: words, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: math.max(48, room.toDouble()));
      final height = painter.height;
      painter.dispose();
      return height;
    }

    return count +
        lines(note.title, _text.titleSmall!) +
        lines(note.message, _text.bodyMedium!) +
        2 * Space.m +
        2 * Space.s;
  }

  Widget _dealer(double cardWidth) {
    final cards = [
      for (final (i, card) in _table.dealer.indexed)
        if (!(i == 1 && _table.holeHidden)) card,
    ];
    final hidden = _table.dealer.length - cards.length;
    final hand = BlackjackHand(cards);
    final total = cards.length == 1 && cards.first.rank.isAce
        ? 'ace'
        : handTotal(hand);
    return _HandView(
      label: cards.isEmpty ? 'Dealer' : 'Dealer $total',
      cards: cards,
      hidden: hidden,
      covered: _table.checking,
      width: cardWidth,
      text: _text,
      semantics: [
        "Dealer's hand",
        for (final card in cards) card.spoken,
        if (hidden > 0) 'one card face down' else spokenTotal(hand),
      ].join(', '),
    );
  }

  Widget _player(int index, double cardWidth) {
    final hands = _table.hands;
    if (hands.isEmpty) {
      return _HandView(
        label: 'You',
        cards: const [],
        width: cardWidth,
        text: _text,
        semantics: '',
      );
    }
    final hand = hands[index];
    return _hand(index, hand, cardWidth, several: hands.length > 1);
  }

  Widget _hand(
    int index,
    TableHand shown,
    double cardWidth, {
    required bool several,
    bool playing = false,
  }) {
    final hand = shown.hand;
    final name = several ? 'Hand ${index + 1}' : 'You';
    final outcome = shown.outcome;
    final money = several && outcome != null
        ? outcomeWord(outcome, shown.net!)
        : 'bet ${formatChips(shown.bet)}';
    return _HandView(
      key: ValueKey((several, index)),
      label: hand.cards.isEmpty
          ? '$name \u00b7 $money'
          : '$name${several ? ':' : ''} ${handTotal(hand)} \u00b7 $money',
      cards: hand.cards,
      covered: _table.checking,
      width: cardWidth,
      text: _text,
      ticked: index == _table.tickedHand,
      playing: playing,
      semantics: [
        several ? '$name of ${_table.hands.length}' : 'Your hand',
        for (final card in hand.cards) card.spoken,
        spokenTotal(hand),
        if (playing) 'playing',
      ].join(', '),
    );
  }

  /// With room for it, every split hand is on show.
  Widget _allHands(double cardWidth, double width) {
    final hands = _table.hands;
    final cell = (width - 16 - (hands.length - 1) * Space.m) / hands.length;
    final w = math.min(cardWidth, cell / 2.1);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.m,
      children: [
        for (final (i, hand) in hands.indexed)
          Expanded(
            child: _hand(
              i,
              hand,
              w,
              several: true,
              playing: _table.midHand && i == _table.activeHand,
            ),
          ),
      ],
    );
  }

  /// One tile for each split hand; the chosen hand is drawn full size.
  Widget _strip(int shown) {
    // The full size hand has its own tick.
    final ticked = _table.tickedHand == shown ? null : _table.tickedHand;
    final c = AceColors.of(context);
    final result = _table.showsResult;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: Space.s,
        children: [
          for (final (i, hand) in _table.hands.indexed)
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 96),
                child: Semantics(
                  container: true,
                  button: result,
                  selected: i == shown,
                  label:
                      'Hand ${i + 1}, ${_tileWord(i, hand)}'
                      '${i == ticked ? ', right play' : ''}',
                  excludeSemantics: true,
                  onTap: result ? () => setState(() => _picked = hand) : null,
                  child: Material(
                    color: i == shown ? c.tableRaised : c.table,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: i == shown ? c.onTable : c.tableLine,
                        width: i == shown ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: result
                          ? () => setState(() => _picked = hand)
                          : null,
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: 48,
                          minWidth: 64,
                        ),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(Space.xs),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              Text(
                                '${i + 1} \u00b7 ${_tileWord(i, hand)}',
                                style: _text.labelMedium,
                              ),
                              if (i == ticked)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: Space.xs,
                                  ),
                                  child: Icon(
                                    Icons.check_circle_outline,
                                    size: 16,
                                    color: c.onTable,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _tileWord(int i, TableHand hand) {
    if (hand.outcome case final outcome?) {
      return outcomeWord(outcome, hand.net!);
    }
    if (i == _table.activeHand && _table.phase == RoundPhase.playerTurn) {
      return 'playing';
    }
    return handTotal(hand.hand);
  }
}

/// A label and its cards. Without cards, two empty places.
class _HandView extends StatelessWidget {
  const _HandView({
    super.key,
    required this.label,
    required this.cards,
    required this.width,
    required this.text,
    required this.semantics,
    this.hidden = 0,
    this.covered = false,
    this.ticked = false,
    this.playing = false,
  });
  final String label, semantics;
  final List<PlayingCard> cards;
  final int hidden;
  final double width;
  final TextTheme text;
  final bool covered, ticked, playing;

  @override
  Widget build(BuildContext context) {
    final c = AceColors.of(context);
    final empty = cards.isEmpty || covered;
    final slot = Container(
      width: width,
      height: width * PlayingCardView.aspect,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.09),
        border: Border.all(color: c.tableLine.withValues(alpha: 0.5)),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                covered ? label.split(' ').first : label,
                style: text.titleSmall,
                textAlign: TextAlign.center,
              ),
            ),
            if (ticked)
              Padding(
                padding: const EdgeInsets.only(left: Space.xs),
                child: Icon(
                  Icons.check_circle_outline,
                  size: 18,
                  color: c.onTable,
                  semanticLabel: 'Right play',
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.xs),
        Stack(
          alignment: Alignment.topCenter,
          children: [
            if (empty)
              ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [slot, slot],
                ),
              ),
            // Kept while empty, so the first card slides in like the others.
            if (!covered)
              ExcludeSemantics(
                excluding: cards.isEmpty,
                child: CardFan(
                  cards: cards,
                  hidden: hidden,
                  width: width,
                  semanticLabel: semantics,
                ),
              ),
          ],
        ),
        if (playing) ...[
          const SizedBox(height: Space.xs),
          Container(height: 3, color: c.onTable),
          ExcludeSemantics(child: Text('Playing', style: text.labelMedium)),
        ],
      ],
    );
  }
}

/// The count and what the coach has to say.
class _CountArea extends StatelessWidget {
  const _CountArea({required this.table, required this.text});
  final TableController table;
  final TextTheme text;

  /// A note does not hide a count that is on show or can be peeked at: the
  /// learner is following it. A count that stays hidden gives up its place.
  static bool shows(TableController table) =>
      table.options.countDisplay != CountDisplay.hidden ||
      (table.gradesBets && table.note == null);

  @override
  Widget build(BuildContext context) {
    // Large text leaves no room for both, so the note comes first.
    final parts = [
      if (shows(table)) _count(),
      if (table.note case final note?) _note(context, note),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: Space.s,
      children: largeText(context) ? parts.reversed.toList() : parts,
    );
  }

  Widget _note(BuildContext context, TableNote note) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 480),
    child: Row(
      children: [
        Expanded(
          child: FeedbackPanel(
            onTable: true,
            announced: note.hint,
            correct: note.good,
            title: note.title,
            message: note.message,
          ),
        ),
        IconButton(
          tooltip: 'Dismiss',
          color: AceColors.of(context).onTable,
          onPressed: table.dismissNote,
          icon: const Icon(Icons.close),
        ),
      ],
    ),
  );

  Widget _count() {
    final options = table.options;
    final visible = table.countVisible;
    final trueCount = options.showTrueCount && visible
        ? table.trueCountNow
        : null;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CountRail(
                  // The hidden rail never receives the number.
                  value: visible ? table.running : 0,
                  hidden: !visible,
                  label: 'Running count',
                  onTable: true,
                  start: table.system.isBalanced ? null : table.startingCount,
                ),
              ),
              if (options.countDisplay == CountDisplay.peek)
                _PeekButton(table: table),
            ],
          ),
          if (trueCount != null)
            Text(
              'True count ${signed(trueCount)}',
              semanticsLabel: 'True count ${spokenSigned(trueCount)}',
              style: text.bodySmall,
            ),
        ],
      ),
    );
  }
}

/// Tap to show or hide, or hold to look for a moment.
class _PeekButton extends StatefulWidget {
  const _PeekButton({required this.table});
  final TableController table;

  @override
  State<_PeekButton> createState() => _PeekButtonState();
}

class _PeekButtonState extends State<_PeekButton> {
  bool _held = false;
  TableController get table => widget.table;

  void _letGo() {
    // A short tap also ends in a cancelled long press.
    if (!_held) return;
    _held = false;
    table.setPeeking(false);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onLongPressStart: (_) {
      _held = true;
      table.setPeeking(true);
    },
    onLongPressEnd: (_) => _letGo(),
    onLongPressCancel: _letGo,
    child: IconButton(
      color: AceColors.of(context).onTable,
      onPressed: () => table.setPeeking(!table.peeking),
      icon: Icon(
        table.peeking
            ? Icons.visibility_outlined
            : Icons.visibility_off_outlined,
        semanticLabel: table.peeking ? 'Hide the count' : 'Peek at the count',
      ),
    ),
  );
}
