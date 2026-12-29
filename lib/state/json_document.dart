import 'package:ace_count/state/key_value_store.dart';

/// Stored as {"v":n,"data":{}}. Rules in ARCH section 7.
class JsonDocument<T> {
  JsonDocument({
    required KeyValueStore store,
    required String key,
    required int version,
    required T Function() fallback,
    required T Function(Object? json) decode,
    required Object? Function(T value) encode,
    Map<int, Object? Function(Object? data)> migrations = const {},
  });
  bool get recovered => false; // STUB(state-persistence) // unreadable data was backed up and replaced
  Future<T> load() => throw UnimplementedError(); // never throws
  Future<bool> save(T value) => throw UnimplementedError(); // never throws; false on failure; writes stay in order
}
