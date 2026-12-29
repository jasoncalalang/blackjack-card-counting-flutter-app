import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/rules.dart';

enum AppThemeMode { system, light, dark }

enum CountDisplay { always, peek, hidden }

enum CoachMode { off, afterHand, rightAway }

enum BetAdviceMode { off, before, after }

enum StartPoint { newcomer, player, counter }

class TableOptions {
  const TableOptions({
    this.countDisplay = CountDisplay.always,
    this.showTrueCount = true,
    this.coach = CoachMode.rightAway,
    this.coachDeviations = false,
    this.betAdvice = BetAdviceMode.before,
    this.checkEvery = 0,
    this.trayInsteadOfNumber = false,
    this.dealSpeed = 1.0,
  });
  final CountDisplay countDisplay;
  final bool showTrueCount, coachDeviations, trayInsteadOfNumber;
  final CoachMode coach;
  final BetAdviceMode betAdvice;
  final int checkEvery; // rounds; 0 = never
  final double dealSpeed; // 0.5 to 2

  /// custom returns [saved].
  static TableOptions forPreset(TablePreset preset, TableOptions saved) =>
      switch (preset) {
        TablePreset.playOnly => saved.copyWith(
          countDisplay: CountDisplay.hidden,
          showTrueCount: false,
          coach: CoachMode.rightAway,
          coachDeviations: false,
          betAdvice: BetAdviceMode.off,
          checkEvery: 0,
        ),
        TablePreset.followAlong => saved.copyWith(
          countDisplay: CountDisplay.always,
          showTrueCount: true,
          coach: CoachMode.rightAway,
          coachDeviations: false,
          betAdvice: BetAdviceMode.before,
          checkEvery: 0,
        ),
        TablePreset.count => saved.copyWith(
          countDisplay: CountDisplay.peek,
          showTrueCount: false,
          coach: CoachMode.rightAway,
          coachDeviations: false,
          betAdvice: BetAdviceMode.before,
          checkEvery: 3,
        ),
        TablePreset.bet => saved.copyWith(
          countDisplay: CountDisplay.hidden,
          showTrueCount: false,
          coach: CoachMode.rightAway,
          coachDeviations: false,
          betAdvice: BetAdviceMode.after,
          checkEvery: 4,
        ),
        TablePreset.full => saved.copyWith(
          countDisplay: CountDisplay.hidden,
          showTrueCount: false,
          coach: CoachMode.off,
          coachDeviations: true,
          betAdvice: BetAdviceMode.off,
          checkEvery: 6,
        ),
        TablePreset.custom => saved,
      };
  TableOptions copyWith({
    CountDisplay? countDisplay,
    bool? showTrueCount,
    CoachMode? coach,
    bool? coachDeviations,
    BetAdviceMode? betAdvice,
    int? checkEvery,
    bool? trayInsteadOfNumber,
    double? dealSpeed,
  }) => TableOptions(
    countDisplay: countDisplay ?? this.countDisplay,
    showTrueCount: showTrueCount ?? this.showTrueCount,
    coach: coach ?? this.coach,
    coachDeviations: coachDeviations ?? this.coachDeviations,
    betAdvice: betAdvice ?? this.betAdvice,
    checkEvery: checkEvery ?? this.checkEvery,
    trayInsteadOfNumber: trayInsteadOfNumber ?? this.trayInsteadOfNumber,
    dealSpeed: dealSpeed ?? this.dealSpeed,
  );
  Map<String, Object?> toJson() => {
    'countDisplay': countDisplay.name,
    'showTrueCount': showTrueCount,
    'coach': coach.name,
    'coachDeviations': coachDeviations,
    'betAdvice': betAdvice.name,
    'checkEvery': checkEvery,
    'trayInsteadOfNumber': trayInsteadOfNumber,
    'dealSpeed': dealSpeed,
  };
  static TableOptions fromJson(Object? json) {
    const d = TableOptions();
    if (json is! Map) return d;
    final every = json['checkEvery'], speed = json['dealSpeed'];
    return TableOptions(
      countDisplay:
          CountDisplay.values.asNameMap()[json['countDisplay']] ??
          d.countDisplay,
      showTrueCount: json['showTrueCount'] is bool
          ? json['showTrueCount'] as bool
          : d.showTrueCount,
      coach: CoachMode.values.asNameMap()[json['coach']] ?? d.coach,
      coachDeviations: json['coachDeviations'] is bool
          ? json['coachDeviations'] as bool
          : d.coachDeviations,
      betAdvice:
          BetAdviceMode.values.asNameMap()[json['betAdvice']] ?? d.betAdvice,
      checkEvery: every is int && every >= 0 && every <= 20
          ? every
          : d.checkEvery,
      trayInsteadOfNumber: json['trayInsteadOfNumber'] is bool
          ? json['trayInsteadOfNumber'] as bool
          : d.trayInsteadOfNumber,
      dealSpeed: speed is num && speed >= 0.5 && speed <= 2
          ? speed.toDouble()
          : d.dealSpeed,
    );
  }
}

class AppSettings {
  const AppSettings({
    this.rules = const GameRules(),
    this.system = CountingSystem.hiLo,
    this.rounding = TrueCountRounding.floor,
    this.estimate = DeckEstimate.half,
    this.table = const TableOptions(),
    this.theme = AppThemeMode.system,
    this.start = StartPoint.newcomer,
    this.onboarded = false,
    this.fourColourSuits = false,
    this.reduceMotion = false,
    this.haptics = true,
  });
  final GameRules rules;
  final CountingSystem system;
  final TrueCountRounding rounding;
  final DeckEstimate estimate;
  final TableOptions table;
  final AppThemeMode theme;
  final StartPoint start;
  final bool onboarded, fourColourSuits, reduceMotion, haptics;
  AppSettings copyWith({
    GameRules? rules,
    CountingSystem? system,
    TrueCountRounding? rounding,
    DeckEstimate? estimate,
    TableOptions? table,
    AppThemeMode? theme,
    StartPoint? start,
    bool? onboarded,
    bool? fourColourSuits,
    bool? reduceMotion,
    bool? haptics,
  }) => AppSettings(
    rules: rules ?? this.rules,
    system: system ?? this.system,
    rounding: rounding ?? this.rounding,
    estimate: estimate ?? this.estimate,
    table: table ?? this.table,
    theme: theme ?? this.theme,
    start: start ?? this.start,
    onboarded: onboarded ?? this.onboarded,
    fourColourSuits: fourColourSuits ?? this.fourColourSuits,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    haptics: haptics ?? this.haptics,
  );
  Map<String, Object?> toJson() => {
    'rules': rules.toJson(),
    'system': system.name,
    'rounding': rounding.name,
    'estimate': estimate.name,
    'table': table.toJson(),
    'theme': theme.name,
    'start': start.name,
    'onboarded': onboarded,
    'fourColourSuits': fourColourSuits,
    'reduceMotion': reduceMotion,
    'haptics': haptics,
  };
  static AppSettings fromJson(Object? json) {
    const d = AppSettings();
    if (json is! Map) return d;
    return AppSettings(
      rules: GameRules.fromJson(json['rules']),
      system: CountingSystem.values.asNameMap()[json['system']] ?? d.system,
      rounding:
          TrueCountRounding.values.asNameMap()[json['rounding']] ?? d.rounding,
      estimate: DeckEstimate.values.asNameMap()[json['estimate']] ?? d.estimate,
      table: TableOptions.fromJson(json['table']),
      theme: AppThemeMode.values.asNameMap()[json['theme']] ?? d.theme,
      start: StartPoint.values.asNameMap()[json['start']] ?? d.start,
      onboarded: json['onboarded'] is bool
          ? json['onboarded'] as bool
          : d.onboarded,
      fourColourSuits: json['fourColourSuits'] is bool
          ? json['fourColourSuits'] as bool
          : d.fourColourSuits,
      reduceMotion: json['reduceMotion'] is bool
          ? json['reduceMotion'] as bool
          : d.reduceMotion,
      haptics: json['haptics'] is bool ? json['haptics'] as bool : d.haptics,
    );
  } // sanitises field by field
}
