import 'package:material_ui/material_ui.dart';
import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/ui/theme.dart';

/// Painter from ux-reference/playing_card.dart, using core types. Four-colour
/// suits come from SettingsScope.maybeOf. card null or faceDown: the back.
class PlayingCardView extends StatelessWidget {
  const PlayingCardView({
    super.key,
    required this.card,
    required this.width,
    this.faceDown = false,
    this.tag,
    this.selected = false,
    this.onTap,
  });
  final PlayingCard? card;
  final double width;
  final bool faceDown, selected;
  final int? tag; // pill over the bottom edge
  final VoidCallback? onTap;
  static const double aspect = 1.4, compactBelow = 76;
  static double revealFor(double width) =>
      width * (width < compactBelow ? 0.52 : 0.30);
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    final c = AceColors.of(context);
    final card = faceDown ? null : this.card;
    final face = Semantics(
      image: true,
      label: card?.spoken ?? 'Face-down card',
      excludeSemantics: true,
      child: Container(
        width: width,
        height: width * aspect,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: card == null ? c.cardBack : c.cardFace,
          borderRadius: BorderRadius.circular(width * 0.09),
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.primary
                : c.cardEdge,
            width: selected ? 3 : 1,
          ),
        ),
        child: FittedBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (card != null)
                Text(
                  card.label,
                  style: TextStyle(
                    color: card.suit.isRed ? c.cardRose : c.cardInk,
                  ),
                ),
              if (tag case final tag?) TagPill(tag),
            ],
          ),
        ),
      ),
    );
    return onTap == null
        ? face
        : Semantics(
            button: true,
            child: GestureDetector(onTap: onTap, child: face),
          );
  }
}

/// Overlapping row that compresses, then wraps. One semantics node.
class CardFan extends StatelessWidget {
  const CardFan({
    super.key,
    required this.cards,
    required this.width,
    this.hidden = 0,
    required this.semanticLabel,
    this.tags,
  });
  final List<PlayingCard> cards;
  final double width;
  final int hidden; // face-down cards after [cards]
  final String semanticLabel;
  final List<int>? tags;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    return Semantics(
      label: semanticLabel,
      image: true,
      excludeSemantics: true,
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (i, card) in cards.indexed)
            PlayingCardView(
              card: card,
              width: width,
              tag: tags?.elementAtOrNull(i),
            ),
          for (var i = 0; i < hidden; i++)
            PlayingCardView(card: null, width: width),
        ],
      ),
    );
  }
}

/// Wrapped small cards, each with an optional caption under it.
class CardStrip extends StatelessWidget {
  const CardStrip({
    super.key,
    required this.cards,
    this.captions = const [],
    this.width = 44,
  });
  final List<PlayingCard> cards;
  final List<String> captions;
  final double width;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    return Wrap(
      spacing: Space.s,
      runSpacing: Space.s,
      children: [
        for (final (i, card) in cards.indexed)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PlayingCardView(card: card, width: width),
              if (i < captions.length) Text(captions[i]),
            ],
          ),
      ],
    );
  }
}

class TagPill extends StatelessWidget {
  const TagPill(this.value, {super.key});
  final int value;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    final (fill, ink) = AceColors.of(context).forValue(value);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s,
          vertical: Space.xs,
        ),
        child: Text(
          signed(value),
          semanticsLabel: spokenSigned(value),
          style: TextStyle(color: ink),
        ),
      ),
    );
  }
}
