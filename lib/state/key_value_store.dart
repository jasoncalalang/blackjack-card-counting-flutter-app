import 'package:shared_preferences/shared_preferences.dart';

abstract interface class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

/// SharedPreferencesAsync.
class PrefsKeyValueStore implements KeyValueStore {
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  @override
  Future<String?> read(String key) async {
    try {
      return await _prefs.getString(key);
    } on TypeError {
      // Another type is stored here. Hand it over as text, so that it is
      // treated like any other unreadable value instead of blocking the key.
      final all = await _prefs.getAll(allowList: {key});
      return all[key]?.toString();
    }
  }

  @override
  Future<void> write(String key, String value) => _prefs.setString(key, value);
  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

class MemoryKeyValueStore implements KeyValueStore {
  MemoryKeyValueStore([Map<String, String>? initial]) : values = {...?initial};
  final Map<String, String> values;
  bool failReads = false, failWrites = false;
  @override
  Future<String?> read(String key) async =>
      failReads ? throw StateError('read failed') : values[key];
  @override
  Future<void> write(String key, String value) async {
    if (failWrites) throw StateError('write failed');
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    if (failWrites) throw StateError('write failed');
    values.remove(key);
  }
}
