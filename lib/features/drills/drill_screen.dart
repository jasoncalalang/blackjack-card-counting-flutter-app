import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/drills/basic_strategy_drill.dart';
import 'package:ace_count/features/drills/card_flash_drill.dart';
import 'package:ace_count/features/drills/countdown_drill.dart';
import 'package:ace_count/features/drills/deviations_drill.dart';
import 'package:ace_count/features/drills/drill_results.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/features/drills/running_count_drill.dart';
import 'package:ace_count/features/drills/true_count_drill.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Setup, the drill itself, then its results. With a level in [args] it goes
/// straight to the drill unless the settings do not allow it.
class DrillScreen extends StatefulWidget {
  const DrillScreen({super.key, required this.args});
  final DrillArgs args;

  @override
  State<DrillScreen> createState() => _DrillScreenState();
}

class _DrillScreenState extends State<DrillScreen> {
  late DrillLevel _level;
  bool _custom = false;
  int _perFlash = 1, _cards = 20, _pace = 6; // pace in quarter seconds

  bool _useHiLo = false, _allowSurrender = false;

  DrillRun? _run;
  int _runs = 0;
  DrillResult? _result;
  List<DrillMistake> _mistakes = const [];

  bool _opened = false;

  DrillId get _id => widget.args.id;
  List<DrillLevel> get _levels => drillLevels[_id]!;
  CountingSystem get _system => _useHiLo
      ? CountingSystem.hiLo
      : widget.args.system ?? SettingsScope.of(context).system;
  String _variant(DrillLevel level) =>
      variantOf(context, _id, level, system: _system);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) return;
    _opened = true;
    final asked = _levels.where((l) => l.number == widget.args.level);
    _level = asked.firstOrNull ?? _suggested();
    if (widget.args.focus.isNotEmpty && _id == DrillId.basicStrategy) {
      _begin();
    } else if (asked.isNotEmpty && _gate == null) {
      _begin();
    }
  }

  /// The level practised last, or the next one once that is passed.
  DrillLevel _suggested() {
    final stats = AppScope.of(context).stats;
    for (final result in stats.history(id: _id, limit: 300)) {
      // Level 0 is the learner's own pace or a review, not a level.
      final level = _levels.where((l) => l.number == result.level).firstOrNull;
      if (level == null || result.variant != _variant(level)) continue;
      if (!_passed(level)) return level;
      break;
    }
    final reached = _levels.lastIndexWhere(_passed);
    return _levels.elementAtOrNull(reached + 1) ?? _levels.last;
  }

  SkillStatus _status(DrillLevel level) =>
      AppScope.of(context).stats.status(_id, _variant(level), level.number);

  bool _passed(DrillLevel level) => switch (_status(level)) {
    SkillStatus.proficient || SkillStatus.mastered => true,
    _ => false,
  };

  /// Why the chosen level cannot start as things are, and the way round it.
  ({String message, String action, VoidCallback fix})? get _gate {
    void hiLo() => setState(() => _useHiLo = true);
    if (_id == DrillId.trueCount && !_system.usesTrueCount) {
      return (
        message: '${_system.label} does not use a true count.',
        action: 'Practise with Hi-Lo',
        fix: hiLo,
      );
    }
    if (_id == DrillId.deviations && _system != CountingSystem.hiLo) {
      return (
        message:
            'These index numbers are for Hi-Lo. They do not fit '
            '${_system.label}.',
        action: 'Practise with Hi-Lo',
        fix: hiLo,
      );
    }
    if (_id == DrillId.deviations &&
        _level.number == 3 &&
        !_allowSurrender &&
        !SettingsScope.of(context).rules.lateSurrender) {
      return (
        message:
            'These four plays are surrenders, and your rules do not allow '
            'surrender.',
        action: 'Allow it for this drill',
        fix: () => setState(() => _allowSurrender = true),
      );
    }
    return null;
  }

  void _begin() {
    final focus = _id == DrillId.basicStrategy
        ? widget.args.focus
        : const <String>[];
    final level = focus.isNotEmpty
        ? const DrillLevel(0, 'Hands to review', items: 20, pass: 20)
        : _custom
        ? DrillLevel(
            0,
            'Your own pace',
            items: 10,
            pass: 10,
            perFlash: _perFlash,
            cardsPerItem: _cards,
            interval: Duration(milliseconds: _pace * 250),
          )
        : _level;
    _run = DrillRun(
      id: _id,
      level: level,
      system: _system,
      variant: _variant(level),
      focus: focus,
    );
    _runs++;
    _result = null;
  }

  void _finished(DrillResult result, List<DrillMistake> mistakes) {
    if (result.attempts == 0) return _close();
    AppScope.of(context).stats.addDrill(result);
    setState(() {
      _result = result;
      _mistakes = mistakes;
    });
  }

  /// Back to where the learner came from, or to setup if this is the first
  /// screen.
  void _close() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      setState(() => _run = _result = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = _run, result = _result;
    if (run == null) return _setup(context);
    if (result != null) {
      final stats = AppScope.of(context).stats;
      final level = run.level.number;
      return DrillResults(
        run: run,
        result: result,
        mistakes: _mistakes,
        status: stats.status(run.id, result.variant, level),
        best: level == 0 ? null : stats.best(run.id, result.variant, level),
        onAgain: () => setState(_begin),
        onDone: _close,
        onNextLevel: result.qualified && level < _levels.length
            ? () => setState(() {
                _level = _levels[level];
                if (_gate == null) {
                  _begin();
                } else {
                  _run = _result = null;
                }
              })
            : null,
      );
    }
    return KeyedSubtree(
      key: ValueKey(_runs),
      child: switch (run.id) {
        DrillId.cardFlash => CardFlashDrill(run: run, onFinished: _finished),
        DrillId.runningCount => RunningCountDrill(
          run: run,
          onFinished: _finished,
        ),
        DrillId.deckCountdown => CountdownDrill(
          run: run,
          onFinished: _finished,
        ),
        DrillId.trueCount => TrueCountDrill(run: run, onFinished: _finished),
        DrillId.basicStrategy => BasicStrategyDrill(
          run: run,
          onFinished: _finished,
        ),
        DrillId.deviations => DeviationsDrill(run: run, onFinished: _finished),
      },
    );
  }

  static const _intro = {
    DrillId.cardFlash: 'See a card, tap what it counts.',
    DrillId.runningCount:
        'Cards go by, then you give the count. Ten rounds in a run.',
    DrillId.deckCountdown:
        'Count a deck with one card set aside, then work out what that card '
        'is. Under 30 seconds with the right count is a common benchmark.',
    DrillId.trueCount: 'Divide the running count by the decks left.',
    DrillId.basicStrategy: 'Pick the best play for each hand.',
    DrillId.deviations:
        'Decide when the true count changes the play, and when it does not.',
  };

  Widget _setup(BuildContext context) {
    final settings = SettingsScope.of(context);
    final text = Theme.of(context).textTheme;
    final decisions = _id == DrillId.basicStrategy || _id == DrillId.deviations;
    final gate = _gate;
    final selfPaced = isSelfPaced(_variant(_level));
    return StepScaffold(
      title: _id.title,
      onClose: _close,
      body: ListenableBuilder(
        listenable: AppScope.of(context).stats,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.m,
          children: [
            const SizedBox(height: Space.xs),
            Text(_intro[_id]!, style: text.bodyLarge),
            if (selfPaced)
              const NoticeBar(
                message: 'Self-paced while your screen reader is on.',
              ),
            LabelValue(
              decisions ? 'Rules' : 'Counting system',
              decisions ? settings.rules.summary : _system.label,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.settings),
                child: const Text('Change in settings'),
              ),
            ),
            for (final level in _levels) _levelTile(level),
            if (_id == DrillId.runningCount) ...[
              _LevelTile(
                title: 'Your own pace',
                detail: 'Choose the cards and the speed. Practice only.',
                selected: _custom,
                onTap: () => setState(() => _custom = true),
              ),
              if (_custom) ..._customControls(selfPaced),
            ],
            const SizedBox(height: Space.s),
          ],
        ),
      ),
      bottom: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.s,
          children: [
            if (gate != null)
              NoticeBar(
                message: gate.message,
                actionLabel: gate.action,
                onAction: gate.fix,
              ),
            DrillButton(
              'Start drill',
              onPressed: gate == null ? () => setState(_begin) : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _levelTile(DrillLevel level) {
    final best = AppScope.of(context).stats
        .best(_id, _variant(level), level.number);
    return _LevelTile(
      title: 'Level ${level.number}: ${level.summary}',
      detail: levelGoal(_id, level, selfPaced: isSelfPaced(_variant(level))),
      best: best == null ? null : bestLabel(best),
      status: _status(level),
      selected: !_custom && level == _level,
      onTap: () => setState(() {
        _level = level;
        _custom = false;
      }),
    );
  }

  List<Widget> _customControls(bool selfPaced) => [
    _NumberRow(
      label: 'Cards at a time',
      value: _perFlash,
      text: '$_perFlash',
      min: 1,
      max: 4,
      onChanged: (v) => setState(() => _perFlash = v),
    ),
    _NumberRow(
      label: 'Cards per round',
      value: _cards,
      text: '$_cards',
      min: 10,
      max: 50,
      step: 5,
      onChanged: (v) => setState(() => _cards = v),
    ),
    if (!selfPaced)
      _NumberRow(
        label: 'Seconds on screen',
        value: _pace,
        text: (_pace / 4).toStringAsFixed(2),
        min: 2,
        max: 12,
        onChanged: (v) => setState(() => _pace = v),
      ),
  ];
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.title,
    required this.detail,
    this.best,
    this.status = SkillStatus.fresh,
    required this.selected,
    required this.onTap,
  });
  final String title, detail;
  final String? best;
  final SkillStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final word = switch (status) {
      SkillStatus.fresh => null,
      SkillStatus.learning => 'Learning',
      SkillStatus.proficient => 'Proficient',
      SkillStatus.mastered => 'Mastered',
    };
    final passed =
        status == SkillStatus.proficient || status == SkillStatus.mastered;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: AcePanel(
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.m,
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall),
                    Text(
                      detail,
                      style: text.bodyMedium!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (word != null || best != null)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.xs),
                        child: Wrap(
                          spacing: Space.s,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (passed) const TallyMark(size: 16),
                            Text(
                              [?word, ?best].join(', '),
                              style: text.labelMedium,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A label with a value between minus and plus buttons.
class _NumberRow extends StatelessWidget {
  const _NumberRow({
    required this.label,
    required this.value,
    required this.text,
    required this.min,
    required this.max,
    this.step = 1,
    required this.onChanged,
  });
  final String label, text;
  final int value, min, max, step;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodyLarge),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '$label, less',
            onPressed: value <= min ? null : () => onChanged(value - step),
            icon: const Icon(Icons.remove),
          ),
          Semantics(
            liveRegion: true,
            label: '$label, $text',
            excludeSemantics: true,
            child: Text(text, style: Theme.of(context).textTheme.titleMedium),
          ),
          IconButton(
            tooltip: '$label, more',
            onPressed: value >= max ? null : () => onChanged(value + step),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    ],
  );
}
