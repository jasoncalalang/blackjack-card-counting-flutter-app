import 'dart:math' as math;

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/features/settings/setting_tiles.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppServices get _services => AppScope.of(context);

  void _update(AppSettings Function(AppSettings s) change) =>
      _services.settings.update(change);
  void _rules(GameRules Function(GameRules r) change) =>
      _update((s) => s.copyWith(rules: change(s.rules)));
  void _table(TableOptions Function(TableOptions t) change) =>
      _update((s) => s.copyWith(table: change(s.table)));

  @override
  Widget build(BuildContext context) {
    final s = SettingsScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: Space.l),
          child: ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _counting(s),
                _tableRules(s.rules),
                _practice(s.table),
                _display(s),
                _data(),
                _about(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _counting(AppSettings s) => SettingGroup(
    title: 'Counting',
    children: [
      ChoiceTile<CountingSystem>(
        title: 'Counting system',
        value: s.system,
        note:
            'Lessons teach Hi-Lo. Drills, the table and the practice counter '
            'use your choice.',
        choices: const [
          Choice(
            CountingSystem.hiLo,
            'Hi-Lo',
            'The one the lessons teach. Best place to start',
          ),
          Choice(
            CountingSystem.ko,
            'KO',
            'No true count, so there is no division',
          ),
          Choice(
            CountingSystem.hiOptI,
            'Hi-Opt I',
            'Aces and twos count as zero',
          ),
          Choice(
            CountingSystem.omegaII,
            'Omega II',
            'Harder: some cards count as two',
          ),
          Choice(
            CountingSystem.zen,
            'Zen',
            'Harder: some cards count as two, and aces count',
          ),
        ],
        onChanged: (v) => _update((s) => s.copyWith(system: v)),
      ),
      ChoiceTile<TrueCountRounding>(
        title: 'True count rounding',
        value: s.rounding,
        note: s.system.usesTrueCount
            ? null
            : '${s.system.label} does not use a true count, so this has no '
                  'effect for now.',
        choices: [
          Choice(
            TrueCountRounding.floor,
            'Round down',
            '${signed(-1.5)} becomes ${signed(-2)}. Lessons use this',
          ),
          Choice(
            TrueCountRounding.truncate,
            'Drop the decimals',
            '${signed(-1.5)} becomes ${signed(-1)}. Lessons still round down',
          ),
        ],
        onChanged: (v) => _update((s) => s.copyWith(rounding: v)),
      ),
      ChoiceTile<DeckEstimate>(
        title: 'Decks left',
        value: s.estimate,
        note:
            'How closely the app reads the decks left when it works out the '
            'true count.',
        choices: const [
          Choice(
            DeckEstimate.half,
            'Nearest half deck',
            'What the lessons teach',
          ),
          Choice(DeckEstimate.whole, 'Nearest whole deck', 'Easier to do'),
          Choice(
            DeckEstimate.exact,
            'Exact card count',
            'Closer than anyone can judge by eye',
          ),
        ],
        onChanged: (v) => _update((s) => s.copyWith(estimate: v)),
      ),
    ],
  );

  Widget _tableRules(GameRules r) => SettingGroup(
    title: 'Table rules',
    children: [
      Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Text(
          'The practice table, strategy drills and charts follow these rules. '
          'Lessons always use ${GameRules.lesson.summary}.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
      ChoiceTile<int>(
        title: 'Decks',
        value: r.decks,
        note: 'Strategy charts are for games with several decks.',
        choices: [
          for (final n in GameRules.allowedDecks)
            Choice(n, n == 1 ? '1 deck' : '$n decks'),
        ],
        onChanged: (v) => _rules(
          (r) => r.copyWith(
            decks: v,
            penetration: math.min(r.penetration, _maxPenetration(v)),
          ),
        ),
      ),
      ChoiceTile<double>(
        title: 'Cards dealt before a shuffle',
        value: r.penetration,
        note:
            'Counting works better the deeper the shoe is dealt.'
            '${r.decks <= 2 ? ' With one or two decks, 75% is the most.' : ''}',
        choices: [
          for (final p in _penetrations(r))
            Choice(p, '${(p * 100).round()}% of the shoe'),
        ],
        onChanged: (v) => _rules((r) => r.copyWith(penetration: v)),
      ),
      ToggleTile(
        title: 'Dealer hits soft 17',
        detail: r.hitSoft17
            ? 'H17. Slightly worse for you, and a few plays change'
            : 'S17. The dealer stands on every 17',
        value: r.hitSoft17,
        onChanged: (v) => _rules((r) => r.copyWith(hitSoft17: v)),
      ),
      ChoiceTile<BlackjackPayout>(
        title: 'Blackjack pays',
        value: r.payout,
        choices: const [
          Choice(BlackjackPayout.threeToTwo, '3:2', 'A bet of 10 wins 15'),
          Choice(
            BlackjackPayout.sixToFive,
            '6:5',
            'A bet of 10 wins 12. Costs you about 1.4% more',
          ),
        ],
        onChanged: (v) => _rules((r) => r.copyWith(payout: v)),
      ),
      ToggleTile(
        title: 'Double after split',
        detail: r.doubleAfterSplit
            ? 'You may double on a split hand'
            : 'You may not double on a split hand, so you split less often',
        value: r.doubleAfterSplit,
        onChanged: (v) => _rules((r) => r.copyWith(doubleAfterSplit: v)),
      ),
      ToggleTile(
        title: 'Late surrender',
        detail: r.lateSurrender
            ? 'You may give up half your bet after the dealer checks for '
                  'blackjack'
            : 'Surrender is not offered',
        value: r.lateSurrender,
        onChanged: (v) => _rules((r) => r.copyWith(lateSurrender: v)),
      ),
    ],
  );

  static double _maxPenetration(int decks) => decks <= 2 ? 0.75 : 0.85;

  /// Steps of 5%, plus a saved value that falls between them.
  static List<double> _penetrations(GameRules r) => {
    for (var p = 50; p <= (_maxPenetration(r.decks) * 100).round(); p += 5)
      p / 100,
    r.penetration,
  }.toList()..sort();

  Widget _practice(TableOptions t) => SettingGroup(
    title: 'Practice',
    children: [
      ChoiceTile<CoachMode>(
        title: 'Coach feedback',
        value: t.coach,
        note:
            'Used when you play with your own setup. The guided stages of '
            'the table choose for you.',
        choices: const [
          Choice(CoachMode.rightAway, 'Right away', 'After each decision'),
          Choice(CoachMode.afterHand, 'After the hand', 'All at once'),
          Choice(CoachMode.off, 'Off', 'No feedback and no hints'),
        ],
        onChanged: (v) => _table((t) => t.copyWith(coach: v)),
      ),
      ChoiceTile<double>(
        title: 'Dealing speed',
        value: t.dealSpeed,
        choices: [
          const Choice(0.5, 'Slow'),
          const Choice(1.0, 'Normal'),
          const Choice(1.5, 'Fast'),
          const Choice(2.0, 'Very fast'),
          if (!const [0.5, 1.0, 1.5, 2.0].contains(t.dealSpeed))
            Choice(t.dealSpeed, '${t.dealSpeed} times normal'),
        ],
        onChanged: (v) => _table((t) => t.copyWith(dealSpeed: v)),
      ),
    ],
  );

  Widget _display(AppSettings s) => SettingGroup(
    title: 'Display',
    children: [
      ChoiceTile<AppThemeMode>(
        title: 'Theme',
        value: s.theme,
        choices: const [
          Choice(AppThemeMode.system, 'System', 'Follows your phone'),
          Choice(AppThemeMode.light, 'Light'),
          Choice(AppThemeMode.dark, 'Dark'),
        ],
        onChanged: (v) => _update((s) => s.copyWith(theme: v)),
      ),
      ToggleTile(
        title: 'Four-colour suits',
        detail:
            'Diamonds turn blue and clubs turn teal, so suits are easier '
            'to tell apart',
        value: s.fourColourSuits,
        onChanged: (v) => _update((s) => s.copyWith(fourColourSuits: v)),
      ),
      ToggleTile(
        title: 'Reduce motion',
        detail: 'Cards and the count appear in place instead of moving',
        value: s.reduceMotion,
        onChanged: (v) => _update((s) => s.copyWith(reduceMotion: v)),
      ),
      ToggleTile(
        title: 'Vibration',
        detail: 'A light tap when you answer. It never gives the count away',
        value: s.haptics,
        onChanged: (v) => _update((s) => s.copyWith(haptics: v)),
      ),
    ],
  );

  Widget _data() => SettingGroup(
    title: 'Your data',
    children: [
      _reset(
        title: 'Reset practice chips',
        detail:
            'Back to ${formatChips(startingBankroll)}. Nothing else '
            'changes',
        question: 'Reset your practice chips?',
        warning:
            'You will have ${formatChips(startingBankroll)} chips again. Your '
            'statistics stay.',
        done: 'Practice chips reset.',
        action: () async => _services.stats.resetBankroll(),
        failed: _services.stats.saveFailed,
      ),
      _reset(
        title: 'Reset lessons',
        detail: 'Every lesson goes back to not started',
        question: 'Reset your lessons?',
        warning:
            'Your place and quiz scores in every lesson are erased. This '
            'cannot be undone.',
        done: 'Lessons reset.',
        action: () => _services.progress.clear(),
        failed: _services.progress.saveFailed,
      ),
      _reset(
        title: 'Reset statistics',
        detail:
            'Erases drill results, bests, hands to review and table '
            'figures',
        question: 'Reset your statistics?',
        warning:
            'Drill results, bests, hands to review and table figures are '
            'erased, and your practice chips start again at '
            '${formatChips(startingBankroll)}. This cannot be undone.',
        done: 'Statistics reset.',
        action: () => _services.stats.clear(),
        failed: _services.stats.saveFailed,
      ),
      _reset(
        title: 'Reset everything',
        detail: 'Lessons, statistics and all settings on this page',
        question: 'Reset everything?',
        warning:
            'Lessons and statistics are erased and every setting goes back to '
            'its default. This cannot be undone.',
        done: 'Everything reset.',
        action: () => _services.resetAll(),
      ),
    ],
  );

  Widget _reset({
    required String title,
    required String detail,
    required String question,
    required String warning,
    required String done,
    required Future<void> Function() action,
    ValueListenable<bool>? failed,
  }) => ListTile(
    title: Text(title),
    subtitle: Text(detail),
    onTap: () async {
      final services = _services;
      final messenger = ScaffoldMessenger.of(context);
      final sure = await confirm(
        context,
        title: question,
        message: warning,
        yes: 'Reset',
      );
      if (!sure) return;
      await action();
      final notSaved =
          failed?.value ??
          (services.settings.saveFailed.value ||
              services.progress.saveFailed.value ||
              services.stats.saveFailed.value);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              notSaved
                  ? 'The reset could not be saved. Your old data may come back '
                        'next time.'
                  : done,
            ),
          ),
        );
    },
  );

  Widget _about() => SettingGroup(
    title: 'About',
    children: [
      ListTile(
        title: const Text('About Ace Count'),
        subtitle: const Text('The law, responsible play, help and licences'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.about),
      ),
      const ListTile(title: Text('Privacy'), subtitle: Text(AppText.privacy)),
    ],
  );
}
