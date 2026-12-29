import 'dart:async';
import 'dart:math' as math;

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/features/table/table_actions.dart';
import 'package:ace_count/features/table/table_controller.dart';
import 'package:ace_count/features/table/table_felt.dart';
import 'package:ace_count/features/table/table_sheets.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class TableScreen extends StatelessWidget {
  const TableScreen({
    super.key,
    this.preset = TablePreset.custom,
    this.system,
    this.deviations = false,
  });
  final TablePreset preset;
  final CountingSystem? system;
  final bool deviations;

  @override
  Widget build(BuildContext context) =>
      TablePage(preset: preset, system: system, deviations: deviations);
}

/// The practice table. [system] replaces the learner's own counting system, for
/// lessons that teach one, and with [deviations] the coach starts with the plays
/// that depend on the count. [createShoe] lets a test deal known cards.
class TablePage extends StatefulWidget {
  const TablePage({
    super.key,
    this.preset = TablePreset.custom,
    this.system,
    this.deviations = false,
    this.createShoe,
  });
  final TablePreset preset;
  final CountingSystem? system;
  final bool deviations;
  final ShoeFactory? createShoe;

  @override
  State<TablePage> createState() => _TablePageState();
}

class _TablePageState extends State<TablePage> {
  late final AppServices _services = AppScope.of(context);
  late final TableController _table;
  late final AppLifecycleListener _lifecycle;
  final _keys = FocusNode(debugLabel: 'Practice table');
  bool _ready = false, _flowing = false;
  bool _background = false, _covered = false;

  /// Runs for a moment after the buttons change, so that the second half of a
  /// double tap cannot play whatever took their place.
  Timer? _settling;
  late (RoundPhase, int, bool, bool) _shown;
  (RoundPhase, int, bool, bool) get _buttons =>
      (_table.phase, _table.spokenId, _table.busy, _table.broke);
  int _heard = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      _ready = true;
      final settings = _settings;
      var options = TableOptions.forPreset(widget.preset, settings.table);
      if (widget.deviations) options = options.copyWith(coachDeviations: true);
      final random = _services.newRandom();
      final createShoe = widget.createShoe;
      _table = createShoe == null
          ? TableController(
              settings: settings,
              options: options,
              stats: _services.stats,
              random: random,
            )
          : TableController(
              settings: settings,
              options: options,
              stats: _services.stats,
              random: random,
              createShoe: createShoe,
            );
      _table.addListener(_speak);
      _table.addListener(_settle);
      _shown = _buttons;
      _services.settings.addListener(_settingsChanged);
      _lifecycle = AppLifecycleListener(
        onStateChange: (state) {
          _background = state != AppLifecycleState.resumed;
          _pause();
        },
      );
    }
    final covered = !(ModalRoute.isCurrentOf(context) ?? true);
    if (covered != _covered) {
      _covered = covered;
      _pause();
      // The button that closed a sheet may lie over one of the table's.
      if (!covered) _startSettling();
    }
    _table.instant = MediaQuery.accessibleNavigationOf(context);
  }

  @override
  void dispose() {
    _services.settings.removeListener(_settingsChanged);
    _lifecycle.dispose();
    _settling?.cancel();
    _table.dispose();
    _keys.dispose();
    super.dispose();
  }

  AppSettings get _settings => switch (widget.system) {
    null => _services.settings.value,
    final system => _services.settings.value.copyWith(system: system),
  };

  /// No card may be dealt while the learner cannot see it.
  void _pause() => _table.setPaused(_background || _covered);

  void _settingsChanged() {
    final settings = _settings;
    final saved = settings.table;
    _table.setOptions(
      widget.preset == TablePreset.custom
          ? saved
          : _table.options.copyWith(
              dealSpeed: saved.dealSpeed,
              trayInsteadOfNumber: saved.trayInsteadOfNumber,
            ),
    );
    _table.applySettings(settings);
  }

  void _speak() {
    if (_heard == _table.spokenId) return;
    _heard = _table.spokenId;
    announce(context, _table.announcement);
  }

  // Player input.

  bool get _ignoring => _settling?.isActive ?? false;

  void _settle() {
    if (_buttons == _shown) return;
    _shown = _buttons;
    _startSettling();
  }

  void _startSettling() {
    _settling?.cancel();
    _settling = Timer(settleTime, () {});
  }

  void _deal() {
    if (!_ignoring) _table.deal();
  }

  void _finishDealing() {
    if (!_ignoring) _table.finishReplay();
  }

  void _act(PlayerAction action) {
    if (_ignoring || !_table.legalActions.contains(action)) return;
    _table.act(action);
    _feel();
  }

  void _insure(bool take) {
    if (_ignoring) return;
    _table.resolveInsurance(take: take);
    _feel();
  }

  void _feel() {
    switch (_table.lastPlayRight) {
      case true:
        Haptics.right(context);
      case false:
        Haptics.wrong(context);
      case null:
        break;
    }
  }

  /// Count check, then the shuffle and its summary, then the same bet again.
  /// After a shuffle the learner chooses the bet, since the count is new.
  Future<void> _next({required bool deal}) async {
    if (_flowing || _ignoring || !_table.showsResult) return;
    _flowing = true;
    try {
      if (_table.checkDue) {
        _table.beginCheck();
        _table.endCheck(await showCountCheck(context, _table));
        if (!mounted) return;
      }
      if (_table.nextRound()) {
        await _summary();
      } else if (deal && _table.betFits) {
        _table.deal();
      }
    } finally {
      _flowing = false;
    }
  }

  Future<void> _resetChips() async {
    if (_ignoring) return;
    await _next(deal: false);
    if (mounted) _table.resetChips();
  }

  Future<void> _summary() async {
    final log = _table.lastShoe;
    if (log == null || log.rounds == 0) return;
    await showShoeSummary(context, _table, log, title: 'Shoe summary');
  }

  Future<void> _options() async {
    final choice = await showTableOptions(
      context,
      _table,
      preset: widget.preset,
      fixedSystem: widget.system != null,
      onChanged: _saveOptions,
    );
    if (!mounted) return;
    switch (choice) {
      case TableMenuChoice.newShoe:
        if (!_table.betweenHands) return;
        _table.newShoe();
        await _summary();
      case TableMenuChoice.soFar:
        await showShoeSummary(
          context,
          _table,
          _table.log,
          title: 'This shoe so far',
        );
      case TableMenuChoice.lastShoe:
        await _summary();
      case TableMenuChoice.rules:
        await Navigator.of(context).pushNamed(AppRoutes.settings);
      case null:
        break;
    }
  }

  /// The learner's own setup is kept. A guided stage only keeps what every
  /// stage shares: the speed and how the decks left are shown.
  void _saveOptions(TableOptions options) {
    _table.setOptions(options);
    _services.settings.update(
      (s) => s.copyWith(
        table: widget.preset == TablePreset.custom
            ? options
            : s.table.copyWith(
                dealSpeed: options.dealSpeed,
                trayInsteadOfNumber: options.trayInsteadOfNumber,
              ),
      ),
    );
  }

  Future<void> _leave() async {
    final leave = await confirm(
      context,
      title: 'Leave this hand?',
      message: 'Your bet goes back and this hand is not saved.',
      yes: 'Leave table',
      no: 'Keep playing',
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final action = switch (event.logicalKey) {
      LogicalKeyboardKey.keyH => PlayerAction.hit,
      LogicalKeyboardKey.keyS => PlayerAction.stand,
      LogicalKeyboardKey.keyD => PlayerAction.doubleDown,
      LogicalKeyboardKey.keyP => PlayerAction.split,
      LogicalKeyboardKey.keyR => PlayerAction.surrender,
      _ => null,
    };
    if (action != null) {
      _act(action);
      return KeyEventResult.handled;
    }
    // A focused button keeps its own Enter.
    if (event.logicalKey == LogicalKeyboardKey.enter && node.hasPrimaryFocus) {
      if (_table.busy) {
        _finishDealing();
      } else if (_table.broke) {
        return KeyEventResult.ignored;
      } else if (_table.showsResult) {
        unawaited(_next(deal: true));
      } else {
        _deal();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final c = AceColors.of(context);
    final text = Theme.of(context).textTheme
        .apply(bodyColor: c.onTable, displayColor: c.onTable);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ListenableBuilder(
        listenable: _table,
        builder: (context, _) => PopScope(
          canPop: !_table.midHand,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) unawaited(_leave());
          },
          child: Scaffold(
            backgroundColor: c.table,
            body: Focus(
              focusNode: _keys,
              autofocus: true,
              onKeyEvent: _onKey,
              // A tap while cards are being dealt shows the rest at once.
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                excludeFromSemantics: true,
                onTap: _table.busy ? _finishDealing : null,
                child: DefaultTextStyle.merge(
                  style: text.bodyMedium,
                  child: SafeArea(child: _body(context, text)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, TextTheme text) => LayoutBuilder(
    builder: (context, box) {
      final beside = box.maxWidth > box.maxHeight && box.maxWidth >= 560;
      final actions = TableActions(
        table: _table,
        text: text,
        column: beside,
        preset: widget.preset,
        onAction: _act,
        onInsurance: _insure,
        onDeal: _deal,
        onNext: () => _next(deal: true),
        onChangeBet: () => _next(deal: false),
        onResetChips: _resetChips,
      );
      final felt = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TableBar(
            table: _table,
            text: text,
            onOptions: _options,
            onTray: () => showTray(context, _table),
          ),
          Expanded(
            child: TableFelt(table: _table, text: text, beside: beside),
          ),
          // Where announcements do not work, this line is read out instead.
          if (!MediaQuery.supportsAnnounceOf(context))
            Semantics(
              container: true,
              liveRegion: true,
              label: _table.announcement,
              child: const SizedBox(height: 1),
            ),
        ],
      );
      if (beside) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: felt),
            SizedBox(
              width: math.min(240, box.maxWidth * 0.32),
              child: Padding(
                padding: const EdgeInsets.all(Space.m),
                child: Center(child: actions),
              ),
            ),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: felt),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight * 0.45),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.m,
                Space.s,
                Space.m,
                Space.m,
              ),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: actions,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
