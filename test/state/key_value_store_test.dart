import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
// The in-memory platform is only published by these packages, which come with
// shared_preferences.
// ignore_for_file: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  void mock(Map<String, Object> data) =>
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData(data);

  test('reads, writes and removes preferences', () async {
    mock({});
    final store = PrefsKeyValueStore();
    expect(await store.read('a'), isNull);
    await store.write('a', '1');
    await store.write('b', '2');
    expect(await PrefsKeyValueStore().read('a'), '1');
    await store.remove('a');
    expect(await store.read('a'), isNull);
    expect(await store.read('b'), '2');
  });

  test('the app state survives a restart', () async {
    mock({});
    final first = await AppServices.load(PrefsKeyValueStore());
    first.settings.update((s) => s.copyWith(onboarded: true));
    first.progress.setStep('l1', 'a');
    first.stats.recordCell('S17', 'c', false);
    await pumpEventQueue();
    final second = await AppServices.load(PrefsKeyValueStore());
    expect(second.recovered, isFalse);
    expect(second.settings.value.onboarded, isTrue);
    expect(second.progress.of('l1').stepId, 'a');
    expect(second.stats.mostMissed('S17').single.cell, 'c');
  });

  test('a preference of another type is recovered, not fatal', () async {
    mock({'ace_count.settings': 5});
    final services = await AppServices.load(PrefsKeyValueStore());
    expect(services.settings.recovered, isTrue);
    expect(services.recovered, isTrue);
    services.settings.update((s) => s.copyWith(onboarded: true));
    await pumpEventQueue();
    expect(services.settings.saveFailed.value, isFalse);
    final again = await AppServices.load(PrefsKeyValueStore());
    expect(again.recovered, isFalse);
    expect(again.settings.value.onboarded, isTrue);
    expect(await PrefsKeyValueStore().read('ace_count.settings.backup'), '5');
  });
}
