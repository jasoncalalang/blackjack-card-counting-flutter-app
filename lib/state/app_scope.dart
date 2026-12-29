import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/state/stores.dart';

class AppServices {
  AppServices({
    required this.settings,
    required this.progress,
    required this.stats,
    required this.newRandom,
    required this.now,
  });
  final SettingsStore settings;
  final ProgressStore progress;
  final StatsStore stats;
  final Random Function() newRandom;
  final DateTime Function() now;
  static Future<AppServices> load(
    KeyValueStore store, {
    Random Function()? newRandom,
    DateTime Function()? now,
  }) async {
    final clock = now ?? DateTime.now;
    final services = AppServices(
      settings: SettingsStore(store),
      progress: ProgressStore(store, now: clock),
      stats: StatsStore(store),
      newRandom: newRandom ?? Random.new,
      now: clock,
    );
    await Future.wait([
      services.settings.load(),
      services.progress.load(),
      services.stats.load(),
    ]);
    return services;
  }

  bool get recovered =>
      settings.recovered || progress.recovered || stats.recovered; // any store

  /// Saved data could not be read at launch and is still missing.
  bool get unread => settings.unread || progress.unread || stats.unread;

  /// Tries again to read what is missing.
  Future<void> readAgain() => Future.wait([
    settings.readAgain(),
    progress.readAgain(),
    stats.readAgain(),
  ]);

  /// Deletes progress and statistics and restores the default settings.
  /// Onboarding is not shown again.
  Future<void> resetAll() async {
    settings.update((s) => AppSettings(onboarded: s.onboarded));
    await Future.wait([settings.retrySave(), progress.clear(), stats.clear()]);
  }
}

/// Wraps the app. Also hosts SettingsScope.
class AppScope extends StatelessWidget {
  const AppScope({super.key, required this.services, required this.child});
  final AppServices services;
  final Widget child;
  static AppServices of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<_Services>();
    assert(scope != null, 'No AppScope above this context');
    return scope!.services;
  } // does not subscribe

  @override
  Widget build(BuildContext context) => _Services(
    services: services,
    child: _Settings(notifier: services.settings, child: child),
  );
}

class _Services extends InheritedWidget {
  const _Services({required this.services, required super.child});
  final AppServices services;
  @override
  bool updateShouldNotify(_Services old) => old.services != services;
}

class _Settings extends InheritedNotifier<SettingsStore> {
  const _Settings({required super.notifier, required super.child});
}

abstract final class SettingsScope {
  static AppSettings of(BuildContext context) {
    final settings = maybeOf(context);
    assert(settings != null, 'No AppScope above this context');
    return settings!;
  } // rebuilds on change

  static AppSettings? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Settings>()?.notifier?.value;
}
