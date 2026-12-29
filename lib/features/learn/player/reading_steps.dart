import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/glossary.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/exhibits.dart';
import 'package:ace_count/features/learn/player/step_frame.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class ExplainView extends StatelessWidget {
  const ExplainView(this.step, {super.key});
  final ExplainStep step;

  @override
  Widget build(BuildContext context) {
    final exhibit = step.exhibit;
    // Charts and tables follow the text that introduces them. Cards, rails
    // and trays take the picture side.
    final inText = exhibit is BarsExhibit || exhibit is GridExhibit;
    final terms = [for (final id in step.terms) ?glossaryById(id)];
    return StepFrame(
      title: step.title,
      done: true,
      exhibit: exhibit == null || inText ? null : ExhibitView(exhibit),
      body: [
        step.callout ? AcePanel(child: Prose(step.body)) : Prose(step.body),
        if (exhibit != null && inText) ExhibitView(exhibit),
        if (step.note case final note?)
          Text(
            note,
            semanticsLabel: spokenText(note),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (terms.isNotEmpty)
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final entry in terms)
                ActionChip(
                  label: Text(entry.term),
                  tooltip: 'What does ${entry.term} mean?',
                  onPressed: () => showAceSheet<void>(
                    context,
                    title: entry.term,
                    builder: (_) => Prose(entry.definition),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Tap every item to see its other side.
class RevealView extends StatefulWidget {
  const RevealView(this.step, {super.key});
  final RevealStep step;

  @override
  State<RevealView> createState() => _RevealViewState();
}

class _RevealViewState extends State<RevealView> {
  final Set<int> _open = {};

  void _tap(int i) {
    if (_open.contains(i)) return;
    Haptics.select(context);
    setState(() => _open.add(i));
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final left = step.items.length - _open.length;
    return StepFrame(
      title: step.title,
      done: left == 0,
      body: [
        Prose(step.body),
        for (final (i, item) in step.items.indexed)
          _RevealTile(
            item: item,
            number: step.ordered ? i + 1 : null,
            open: _open.contains(i),
            onTap: _open.contains(i) || (step.ordered && i > _open.length)
                ? null
                : () => _tap(i),
          ),
        if (left > 0)
          Text(
            left == 1 ? 'One more to tap.' : '$left more to tap.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}

class _RevealTile extends StatelessWidget {
  const _RevealTile({
    required this.item,
    required this.number,
    required this.open,
    required this.onTap,
  });
  final RevealItem item;
  final int? number;
  final bool open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cards = PlayingCard.parseAll(item.cards);
    final count = cards.fold(0, (n, c) => n + CountingSystem.hiLo.tag(c.rank));
    // With one side only, the tile starts covered.
    final covered = !open && item.front.isEmpty && cards.isEmpty;
    final oneSided = item.back.isEmpty && cards.isEmpty;
    final panel = AcePanel(
      onTap: onTap,
      child: Row(
        children: [
          if (number != null) ...[
            Text('$number', style: text.headlineSmall),
            const SizedBox(width: Space.m),
          ],
          if (cards.isNotEmpty) ...[
            CardFan(cards: cards, width: 48, semanticLabel: spokenCards(cards)),
            const SizedBox(width: Space.m),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.front.isNotEmpty && (open || !oneSided))
                  Text(item.front, style: text.titleMedium),
                if (!open)
                  Text(
                    covered || oneSided ? 'Tap to show' : 'Tap to see',
                    style: text.bodySmall,
                  )
                else if (item.back.isNotEmpty)
                  Text(item.back, style: text.bodyLarge)
                else if (cards.isNotEmpty)
                  TagPill(count),
              ],
            ),
          ),
        ],
      ),
    );
    if (!open) return panel;
    return LiveLabel(
      label: [
        if (number case final number?) '$number',
        if (cards.isNotEmpty) spokenCards(cards),
        if (item.front.isNotEmpty) item.front,
        if (item.back.isNotEmpty)
          item.back
        else if (cards.isNotEmpty)
          signed(count),
      ].join('. '),
      child: panel,
    );
  }
}

/// Opens [target]. The future ends when the learner comes back.
Future<void> openTarget(BuildContext context, LaunchTarget target) {
  final navigator = Navigator.of(context);
  final drill = target.drill;
  return drill != null
      ? navigator.pushNamed<void>(AppRoutes.drill, arguments: drill)
      : navigator.pushNamed<void>(AppRoutes.table, arguments: target.table);
}

class LaunchView extends StatefulWidget {
  const LaunchView(this.step, {super.key});
  final LaunchStep step;

  @override
  State<LaunchView> createState() => _LaunchViewState();
}

class _LaunchViewState extends State<LaunchView> {
  bool _returned = false;

  Future<void> _open() async {
    await openTarget(context, widget.step.target);
    if (mounted) setState(() => _returned = true);
  }

  @override
  Widget build(BuildContext context) {
    final host = StepHost.of(context);
    return StepFrame(
      title: widget.step.title,
      done: true,
      body: [
        Prose(widget.step.body),
        OutlinedButton(
          onPressed: _open,
          child: Text(widget.step.target.label, textAlign: TextAlign.center),
        ),
      ],
      primaryLabel: _returned ? null : 'Skip for now',
      onPrimary: _returned ? null : host.onNext,
    );
  }
}
