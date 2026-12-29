import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/glossary.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Manual counter for a real deck at home. The count is not saved.
class PracticeCounterScreen extends StatefulWidget {
  const PracticeCounterScreen({super.key});

  @override
  State<PracticeCounterScreen> createState() => _PracticeCounterScreenState();
}

class _PracticeCounterScreenState extends State<PracticeCounterScreen> {
  /// Up to this many cards can be dropped without asking.
  static const _askAbove = 5;

  RunningCounter? _started;
  RunningCounter get _counter => _started!;

  /// Cards gone from the deck without being entered, set with the stepper.
  /// Negative when the learner says more is left than the entries suggest.
  int _unentered = 0;

  /// The last change was to the decks left, not a card.
  bool _decksChanged = false;

  int get _total => _counter.decks * 52;
  int get _cardsLeft => (_counter.cardsRemaining - _unentered).clamp(0, _total);
  bool get _finished => _counter.cardsSeen >= _total;
  bool get _worthKeeping => _counter.cardsSeen > _askAbove;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _started ??= RunningCounter(
      system: SettingsScope.of(context).system,
      decks: 1,
    );
  }

  void _count(int tag) {
    setState(() {
      _counter.addTag(tag);
      _decksChanged = false;
    });
    Haptics.select(context);
    _say(_finished ? _finishText : null);
  }

  void _undo() {
    setState(() {
      _counter.undo();
      _decksChanged = false;
    });
    Haptics.select(context);
    _say(null);
  }

  void _say(String? more) => announce(
    context,
    'Running count ${spokenSigned(_counter.running)}'
    '${more == null ? '' : '. ${spokenText(more)}'}',
  );

  Future<void> _reset() async {
    if (_worthKeeping) {
      final yes = await confirm(
        context,
        title: 'Reset the count?',
        message: 'You have counted ${_counter.cardsSeen} cards.',
        yes: 'Reset',
        no: 'Keep counting',
      );
      if (!yes || !mounted) return;
    }
    setState(() {
      _counter.reset();
      _unentered = 0;
    });
    _say(null);
  }

  Future<void> _leave() async {
    final yes = await confirm(
      context,
      title: 'Leave the counter?',
      message: 'This count is not saved.',
      yes: 'Leave',
      no: 'Keep counting',
    );
    if (yes && mounted) Navigator.of(context).pop();
  }

  Future<void> _setUp() async {
    var system = _counter.system;
    var decks = _counter.decks;
    final start = await showAceSheet<bool>(
      context,
      title: 'Counter setup',
      builder: (context) => StatefulBuilder(
        builder: (context, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: Space.m),
            Text('System', style: Theme.of(context).textTheme.titleSmall),
            Wrap(
              spacing: Space.s,
              children: [
                for (final s in CountingSystem.values)
                  ChoiceChip(
                    label: Text(s.label),
                    selected: s == system,
                    onSelected: (_) => update(() => system = s),
                  ),
              ],
            ),
            const SizedBox(height: Space.m),
            Text('Decks', style: Theme.of(context).textTheme.titleSmall),
            Wrap(
              spacing: Space.s,
              children: [
                for (final d in GameRules.allowedDecks)
                  ChoiceChip(
                    label: Text(_deckText(d)),
                    selected: d == decks,
                    onSelected: (_) => update(() => decks = d),
                  ),
              ],
            ),
            const SizedBox(height: Space.m),
            const Text('Starting sets the count back to its first value.'),
            const SizedBox(height: Space.m),
          ],
        ),
      ),
      actions: (context) => [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Start counting'),
        ),
      ],
    );
    if (start != true || !mounted) return;
    setState(() {
      _started = RunningCounter(system: system, decks: decks);
      _unentered = 0;
    });
  }

  void _showLegal() => showAceSheet<void>(
    context,
    title: 'Practice only',
    builder: (context) => const Padding(
      padding: EdgeInsets.symmetric(vertical: Space.m),
      child: Text(AppText.legal),
    ),
    actions: (context) => [
      FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
    ],
  );

  static String _deckText(int decks) => decks == 1 ? '1 deck' : '$decks decks';

  String get _finishText {
    final system = _counter.system;
    final end =
        system.initialRunningCount(_counter.decks) +
        system.fullDeckSum * _counter.decks;
    return _counter.running == end
        ? 'All $_total cards counted. The count ends at ${signed(end)}, as it should.'
        : 'All $_total cards counted. The count should end at ${signed(end)}, so a card was missed or misread.';
  }

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: !_worthKeeping,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
    },
    child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close),
        ),
        title: const Text('Practice counter'),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PracticeNotice(onInfo: _showLegal),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final beside =
                      box.maxWidth > box.maxHeight && box.maxWidth >= 480;
                  final short = box.maxHeight < 480;
                  final numbers = _pane(
                    _numbers(context, decks: !beside, short: short),
                    tight: short,
                  );
                  // On its side a phone is short, so the decks go with the
                  // other controls.
                  final controls = _pane(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _controls(context),
                        if (beside && _counter.system.usesTrueCount) ...[
                          const SizedBox(height: Space.m),
                          ..._decks(context),
                        ],
                      ],
                    ),
                  );
                  if (beside) {
                    return Row(
                      children: [
                        Expanded(child: Center(child: numbers)),
                        const VerticalDivider(),
                        Expanded(child: Center(child: controls)),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: numbers),
                      const Divider(),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: box.maxHeight * 0.45,
                        ),
                        child: controls,
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _pane(Widget child, {bool tight = false}) =>
      CuedScroll(padding: tight ? Space.xs : Space.m, child: child);

  Widget _numbers(
    BuildContext context, {
    required bool decks,
    required bool short,
  }) {
    final system = _counter.system;
    final gap = SizedBox(height: short ? Space.xs : Space.m);
    final announced = MediaQuery.supportsAnnounceOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: TextButton.icon(
            onPressed: _setUp,
            icon: const Icon(Icons.tune),
            label: Text(
              '${system.label}, ${_deckText(_counter.decks)}',
              semanticsLabel:
                  'Change setup: ${system.label}, ${_deckText(_counter.decks)}',
            ),
          ),
        ),
        if (!short) const SizedBox(height: Space.s),
        // The number speaks for both, so the rail is left out for screen
        // readers.
        if (!short)
          ExcludeSemantics(
            child: CountRail(
              value: _counter.running,
              label: 'Running count',
              start: system.isBalanced
                  ? null
                  : system.initialRunningCount(_counter.decks),
            ),
          ),
        if (!short) const SizedBox(height: Space.s),
        // Live only where announcements are not available. The place makes
        // every card heard, also one that leaves the count as it was.
        if (announced)
          CountReadout(value: _counter.running, label: 'Running count')
        else
          LiveLabel(
            label: [
              'Running count ${signed(_counter.running)}',
              'Card ${_counter.cardsSeen} of $_total',
              if (_finished) _finishText,
            ].join('. '),
            child: CountReadout(
              value: _counter.running,
              label: 'Running count',
            ),
          ),
        gap,
        if (system.usesTrueCount) ...[
          _trueCount(context),
          if (decks) ...[
            if (!short) const SizedBox(height: Space.s),
            ..._decks(context),
          ],
        ] else
          Text(
            '${system.label} does not use a true count. Read the running count on its own.',
            textAlign: TextAlign.center,
          ),
        gap,
        Text(
          'Cards seen ${_counter.cardsSeen} of $_total',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium!
              .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
        if (_finished) ...[
          const SizedBox(height: Space.s),
          Text(
            _finishText,
            semanticsLabel: spokenText(_finishText),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  // Half decks, because that is what the stepper shows.
  static const _estimate = DeckEstimate.half;

  int get _trueNow => trueCount(
    running: _counter.running,
    cardsRemaining: _cardsLeft,
    rounding: SettingsScope.of(context).rounding,
    estimate: _estimate,
  );

  Widget _trueCount(BuildContext context) => LiveLabel(
    label: 'True count ${spokenSigned(_trueNow)}',
    // After a card the running count is read out instead.
    live: _decksChanged && !MediaQuery.supportsAnnounceOf(context),
    child: Text(
      'True count ${signed(_trueNow)}',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.headlineMedium!
          .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );

  List<Widget> _decks(BuildContext context) {
    return [
      DeckStepper(
        decks: estimatedCards(_cardsLeft, _estimate) / 52,
        max: _counter.decks.toDouble(),
        onChanged: (decks) {
          setState(() {
            _unentered = _counter.cardsRemaining - cardsFromDecks(decks);
            _decksChanged = true;
          });
          announce(context, 'True count ${spokenSigned(_trueNow)}');
        },
      ),
      if (_unentered != 0)
        Center(
          child: TextButton(
            onPressed: () => setState(() => _unentered = 0),
            child: const Text('Use cards seen'),
          ),
        ),
    ];
  }

  Widget _controls(BuildContext context) {
    final system = _counter.system;
    final undo = OutlinedButton.icon(
      onPressed: _counter.cardsSeen == 0 ? null : _undo,
      icon: const Icon(Icons.undo),
      label: const Text('Undo'),
    );
    final reset = OutlinedButton.icon(
      onPressed: _counter.cardsSeen == 0 && _unentered == 0 ? null : _reset,
      icon: const Icon(Icons.restart_alt),
      label: const Text('Reset'),
    );
    final tags = SignedChoiceBar(
      values: system.distinctTags,
      captions: {
        for (final tag in system.distinctTags)
          tag: '${_group(tag)}\n${tagRanks(system, tag)}',
      },
      minHeight: 88,
      onChosen: _finished ? null : _count,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // With large text the area scrolls, so the main buttons come first.
        if (largeText(context)) ...[
          tags,
          const SizedBox(height: Space.m),
          undo,
          const SizedBox(height: Space.s),
          reset,
        ] else ...[
          Row(
            children: [
              Expanded(child: undo),
              const SizedBox(width: Space.s),
              Expanded(child: reset),
            ],
          ),
          const SizedBox(height: Space.m),
          tags,
        ],
      ],
    );
  }

  static String _group(int tag) => switch (tag) {
    > 0 => 'Low',
    < 0 => 'High',
    _ => 'Neutral',
  };
}

/// Always on screen; it cannot be dismissed.
class _PracticeNotice extends StatelessWidget {
  const _PracticeNotice({required this.onInfo});
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerHigh,
    child: ContentWidth(
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s),
              child: Text(
                AppText.practiceOnly,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Why practice only',
            onPressed: onInfo,
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
    ),
  );
}
