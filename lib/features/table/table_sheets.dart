import 'dart:math' as math;

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/features/table/table_controller.dart';
import 'package:ace_count/features/table/table_text.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for the running count, then the true count where the system has one.
/// Gives back the answers; an empty list means the check was skipped.
Future<List<CountAnswer>> showCountCheck(
  BuildContext context,
  TableController table,
) async {
  final check = _Check(table);
  await showAceSheet<void>(
    context,
    title: 'Count check',
    builder: (context) => ListenableBuilder(
      listenable: check,
      builder: (context, _) => _CheckBody(check: check),
    ),
    actions: (context) => [
      ListenableBuilder(
        listenable: check,
        builder: (context, _) => _CheckButtons(check: check),
      ),
    ],
  );
  return check.answers;
}

class _Check extends ChangeNotifier {
  _Check(this.table);
  final TableController table;
  final List<CountAnswer> answers = [];
  int? value; // null until the learner sets one
  bool askingTrue = false, answered = false;

  bool get last => askingTrue || !table.system.usesTrueCount;
  CountAnswer get answer => answers.last;

  /// Wide enough for any likely count, whatever the count is now.
  (int, int) get range {
    if (askingTrue) {
      final reach = math.max(20, table.trueCountNow!.abs());
      return (-reach, reach);
    }
    final start = table.startingCount;
    final reach = 20 * table.system.level;
    return (
      math.min(start - 10, math.min(-reach, table.running)),
      math.max(reach, table.running),
    );
  }

  void set(int v) {
    value = v;
    notifyListeners();
  }

  void submit() {
    final given = value!;
    answers.add(
      askingTrue ? table.checkTrue(given) : table.checkRunning(given),
    );
    answered = true;
    notifyListeners();
  }

  void askTrue() {
    askingTrue = true;
    answered = false;
    value = null;
    notifyListeners();
  }
}

class _CheckBody extends StatelessWidget {
  const _CheckBody({required this.check});
  final _Check check;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (min, max) = check.range;
    final name = check.askingTrue ? 'true count' : 'running count';
    final table = check.table;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.m,
      children: [
        Text('What is the $name?', style: text.bodyLarge),
        if (check.askingTrue)
          Text(
            'Running count ${signed(table.running)}, '
            'about ${decksText(table.decksLeft)} left.',
            semanticsLabel:
                'Running count ${spokenSigned(table.running)}, '
                'about ${DeckTray.spokenDecks(table.decksLeft)} left.',
            style: text.bodyMedium,
          ),
        AskRail(
          key: ValueKey(check.askingTrue),
          label: check.askingTrue ? 'True count' : 'Running count',
          value: check.value,
          start: check.askingTrue ? 0 : table.startingCount,
          min: min,
          max: max,
          onChanged: check.answered ? null : check.set,
        ),
        if (check.answered)
          _Reveal(
            key: ValueKey(check.answers.length),
            child: _feedback(check.answer),
          ),
      ],
    );
  }

  Widget _feedback(CountAnswer a) => FeedbackPanel(
    correct: a.exact,
    title: a.exact
        ? 'Right'
        : a.within1
        ? 'Close'
        : 'Not quite',
    message: a.exact
        ? '${signed(a.correct)} is right.'
        : [
            'It is ${signed(a.correct)}. You said ${signed(a.given)}.',
            ?a.hint,
          ].join(' '),
  );
}

/// Scrolls [child] into view when it appears, for small screens.
class _Reveal extends StatefulWidget {
  const _Reveal({super.key, required this.child});
  final Widget child;
  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context, alignment: 1);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _CheckButtons extends StatelessWidget {
  const _CheckButtons({required this.check});
  final _Check check;

  @override
  Widget build(BuildContext context) {
    void close() => Navigator.of(context).pop();
    return TapGuard(
      token: (check.askingTrue, check.answered),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s,
        children: !check.answered
            ? [
                FilledButton(
                  onPressed: check.value == null ? null : check.submit,
                  child: const Text('Submit'),
                ),
                TextButton(onPressed: close, child: const Text('Skip')),
              ]
            : [
                FilledButton(
                  onPressed: check.last ? close : check.askTrue,
                  child: Text(check.last ? 'Continue' : 'Now the true count'),
                ),
              ],
      ),
    );
  }
}

/// How the shoe went. Decisions first, chips last.
Future<void> showShoeSummary(
  BuildContext context,
  TableController table,
  ShoeLog log, {
  required String title,
}) async {
  final weakest = log.weakest;
  final drill = await showAceSheet<DrillId>(
    context,
    title: title,
    builder: (context) => _Summary(table: table, log: log, weakest: weakest),
    actions: (context) => [
      if (weakest != null)
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(weakest),
          child: Text('Practise ${weakest.title.toLowerCase()}'),
        ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Back to the table'),
      ),
    ],
  );
  if (drill == null || !context.mounted) return;
  await Navigator.of(context).pushNamed(
    AppRoutes.drill,
    arguments: DrillArgs(
      drill,
      system: log.system,
      focus: drill == DrillId.basicStrategy ? log.cells.toList() : const [],
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.table,
    required this.log,
    required this.weakest,
  });
  final TableController table;
  final ShoeLog log;
  final DrillId? weakest;

  static const _mostSlips = 10;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (log.rounds == 0) {
      return Text('No hands from this shoe yet.', style: text.bodyLarge);
    }
    final small = text.bodySmall!.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final more = log.slips.length - _mostSlips;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          weakest == null
              ? 'Everything that was scored is on target.'
              : 'Most to gain now: ${weakest!.trains.toLowerCase()}.',
          style: text.bodyLarge,
        ),
        const SizedBox(height: Space.s),
        LabelValue('Rounds', '${log.rounds}'),
        if (log.decisions > 0)
          LabelValue('Plays right', '${log.correct} of ${log.decisions}'),
        if (log.checks > 0) ...[
          LabelValue(
            'Count checks exact',
            '${log.checksExact} of ${log.checks}',
          ),
          if (log.checksClose > 0)
            LabelValue('Count checks within 1', '${log.checksClose}'),
        ],
        if (log.bets > 0)
          LabelValue(
            'Bets that fit the count',
            '${log.betsGood} of ${log.bets}',
          ),
        if (log.peeks > 0) LabelValue('Peeks at the count', '${log.peeks}'),
        if (log.hints > 0) LabelValue('Hints, not scored', '${log.hints}'),
        if (log.slips.isNotEmpty) ...[
          const SizedBox(height: Space.m),
          const SectionTitle('Plays to look at'),
          for (final slip in log.slips.take(_mostSlips))
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: Text(
                slip,
                semanticsLabel: spokenText(slip),
                style: text.bodyMedium,
              ),
            ),
          if (more > 0)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: Text('and $more more', style: text.bodyMedium),
            ),
        ],
        if (table.options.coachDeviations && log.system != CountingSystem.hiLo)
          Padding(
            padding: const EdgeInsets.only(top: Space.m),
            child: Text(_hiLoOnly(log.system), style: small),
          ),
        const SizedBox(height: Space.m),
        Text(
          'Practice chips: ${log.net > 0 ? '+' : ''}${formatChips(log.net)}. '
          'Short-run results are mostly luck.',
          semanticsLabel:
              'Practice chips: '
              '${log.net >= 0 ? 'up' : 'down'} ${formatChips(log.net.abs())}. '
              'Short-run results are mostly luck.',
          style: small,
        ),
      ],
    );
  }
}

String _hiLoOnly(CountingSystem system) =>
    'The count-based plays here are for Hi-Lo. With ${system.label} the coach '
    'uses basic strategy, and the count only for insurance.';

/// The discard tray, large enough to judge.
Future<void> showTray(BuildContext context, TableController table) =>
    showAceSheet<void>(
      context,
      title: 'Discard tray',
      builder: (context) => Column(
        spacing: Space.m,
        children: [
          DeckTray(
            totalDecks: table.rules.decks,
            decksInTray: table.rules.decks - table.cardsRemaining / 52,
          ),
          Text(
            'The shoe started with '
            '${plural(table.rules.decks, 'deck')}. What is not in the tray '
            'is still to come.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );

enum TableMenuChoice { newShoe, soFar, lastShoe, rules }

Future<TableMenuChoice?> showTableOptions(
  BuildContext context,
  TableController table, {
  required TablePreset preset,
  required bool fixedSystem,
  required ValueChanged<TableOptions> onChanged,
}) => showAceSheet<TableMenuChoice>(
  context,
  title: 'Table options',
  builder: (context) => ListenableBuilder(
    listenable: table,
    builder: (context, _) => _Options(
      table: table,
      preset: preset,
      fixedSystem: fixedSystem,
      onChanged: onChanged,
    ),
  ),
);

class _Options extends StatelessWidget {
  const _Options({
    required this.table,
    required this.preset,
    required this.fixedSystem,
    required this.onChanged,
  });
  final TableController table;
  final TablePreset preset;
  final bool fixedSystem;
  final ValueChanged<TableOptions> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final small = text.bodySmall!.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final o = table.options;
    final system = table.system;
    void choose(TableMenuChoice choice) => Navigator.of(context).pop(choice);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (preset != TablePreset.custom)
          Text(
            '${preset.title}: changes to the coach and the count last until '
            'you leave the table.',
            style: small,
          ),
        _Choice(
          title: 'Running count',
          options: const {
            CountDisplay.always: 'Always shown',
            CountDisplay.peek: 'Peek',
            CountDisplay.hidden: 'Hidden',
          },
          value: o.countDisplay,
          onChanged: (v) => onChanged(o.copyWith(countDisplay: v)),
        ),
        if (system.usesTrueCount)
          _Toggle(
            title: 'True count',
            subtitle: 'Shown under the running count when that is visible.',
            value: o.showTrueCount,
            onChanged: (v) => onChanged(o.copyWith(showTrueCount: v)),
          ),
        _Toggle(
          title: 'Judge decks left yourself',
          subtitle: 'Shows a discard tray in place of the number.',
          value: o.trayInsteadOfNumber,
          onChanged: (v) => onChanged(o.copyWith(trayInsteadOfNumber: v)),
        ),
        _Choice(
          title: 'Coach',
          options: const {
            CoachMode.off: 'Off',
            CoachMode.afterHand: 'After the hand',
            CoachMode.rightAway: 'Right away',
          },
          value: o.coach,
          onChanged: (v) => onChanged(o.copyWith(coach: v)),
        ),
        _Toggle(
          title: 'Include plays that depend on the count',
          subtitle: system == CountingSystem.hiLo
              ? 'Such as standing on 16 against 10 when the count is up.'
              : _hiLoOnly(system),
          value: o.coachDeviations,
          onChanged: (v) => onChanged(o.copyWith(coachDeviations: v)),
        ),
        _Choice(
          title: 'Bet advice',
          options: const {
            BetAdviceMode.off: 'Off',
            BetAdviceMode.before: 'Before the bet',
            BetAdviceMode.after: 'After the bet',
          },
          value: o.betAdvice,
          onChanged: (v) => onChanged(o.copyWith(betAdvice: v)),
        ),
        _Choice(
          title: 'Count check',
          options: {
            0: 'Never',
            1: 'Every round',
            for (final n in {
              2,
              3,
              4,
              6,
              10,
              if (o.checkEvery > 1) o.checkEvery,
            })
              n: 'Every $n',
          },
          value: o.checkEvery,
          onChanged: (v) => onChanged(o.copyWith(checkEvery: v)),
        ),
        _Choice(
          title: 'Deal speed',
          options: {0.5: 'Slow', 1.0: 'Normal', 1.5: 'Fast', 2.0: 'Fastest'},
          value: o.dealSpeed,
          onChanged: (v) => onChanged(o.copyWith(dealSpeed: v)),
        ),
        const SizedBox(height: Space.l),
        const Divider(),
        const SizedBox(height: Space.m),
        Text('Rules', style: text.titleSmall),
        Text('${system.label}. ${table.rules.summary}.'),
        if (table.rules.decks <= 2)
          Text(
            'The coach uses a multi-deck chart. Small differences apply.',
            style: small,
          ),
        if (fixedSystem)
          Text(
            'The lesson that opened this table teaches ${system.label}.',
            style: small,
          ),
        const SizedBox(height: Space.xs),
        Text(
          table.newRulesWaiting
              ? 'Your new rules start with the next shoe.'
              : 'A change of rules or counting system applies from the next '
                    'shoe.',
          style: small,
        ),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            OutlinedButton(
              onPressed: () => choose(TableMenuChoice.rules),
              child: const Text('Change rules'),
            ),
            OutlinedButton(
              onPressed: table.betweenHands
                  ? () => choose(TableMenuChoice.newShoe)
                  : null,
              child: const Text('Start a new shoe'),
            ),
            OutlinedButton(
              onPressed: () => choose(TableMenuChoice.soFar),
              child: const Text('This shoe so far'),
            ),
            if (table.lastShoe case final last? when last.rounds > 0)
              OutlinedButton(
                onPressed: () => choose(TableMenuChoice.lastShoe),
                child: const Text('Last shoe'),
              ),
          ],
        ),
        const SizedBox(height: Space.l),
        Text('${AppText.practiceOnly} ${AppText.chips}', style: small),
      ],
    );
  }
}

/// A question with a few short answers, wrapped as chips.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: title,
    explicitChildNodes: true,
    child: Padding(
      padding: const EdgeInsets.only(top: Space.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Text(title, style: Theme.of(context).textTheme.titleSmall),
          ),
          Wrap(
            spacing: Space.s,
            children: [
              for (final MapEntry(:key, value: label) in options.entries)
                ChoiceChip(
                  label: Text(label),
                  selected: key == value,
                  onSelected: (_) {
                    Haptics.select(context);
                    onChanged(key);
                  },
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title, style: Theme.of(context).textTheme.titleSmall),
    subtitle: Text(subtitle),
    value: value,
    onChanged: onChanged,
  );
}
