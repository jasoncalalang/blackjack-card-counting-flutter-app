import 'dart:convert';

import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter/foundation.dart';

/// One value kept as `{"v":n,"data":...}` under one key.
///
/// Text this version cannot use is moved to `<key>.backup` and replaced by the
/// fallback. [decode] should repair single bad fields itself and throw only
/// when nothing can be used.
class JsonDocument<T> {
  JsonDocument({
    required this.store,
    required this.key,
    required this.version,
    required this.fallback,
    required this.decode,
    required this.encode,
    this.migrations = const {},
  });
  final KeyValueStore store;
  final String key;
  final int version;
  final T Function() fallback;
  final T Function(Object? json) decode;
  final Object? Function(T value) encode;

  /// `migrations[n]` turns data of version n into version n + 1.
  final Map<int, Object? Function(Object? data)> migrations;

  String get backupKey => '$key.backup';

  static const _readTries = 3;

  bool _recovered = false, _unread = false;
  bool _backupPending = false;
  // Null when idle, so no future outlives the zone that made it.
  Future<void>? _tail;

  /// Unreadable data was backed up and replaced, or nothing could be read.
  bool get recovered => _recovered;

  /// The last [load] could not read the store, so what is saved there may be
  /// fine. Try [load] again before saving over it.
  bool get unread => _unread;

  /// Never throws.
  Future<T> load() => _enqueue(_load);

  /// Never throws; false on failure. Writes stay in order, and each one stores
  /// [value] as it is at the time of the call.
  Future<bool> save(T value) => _write(value, erase: false);

  /// Like [save], but also deletes what is left of older data.
  Future<bool> reset(T value) => _write(value, erase: true);

  Future<R> _enqueue<R>(Future<R> Function() job) {
    final previous = _tail;
    final result = previous == null ? job() : previous.then((_) => job());
    late final Future<void> tail;
    tail = result.then((_) {
      if (identical(_tail, tail)) _tail = null;
    });
    _tail = tail;
    return result;
  }

  Future<T> _load() async {
    _recovered = _unread = false;
    _backupPending = false;
    final String? raw;
    try {
      raw = await _read();
    } on Object catch (error) {
      // The stored data may be fine, so the next save must not destroy it.
      debugPrint('Could not read $key: $error');
      _recovered = _unread = _backupPending = true;
      return fallback();
    }
    if (raw == null) return fallback();
    try {
      return _parse(raw);
    } on Object catch (error) {
      debugPrint('Could not use the saved $key: $error');
    }
    _recovered = _backupPending = true;
    try {
      await _backUp(raw);
      await store.remove(key);
      _backupPending = false;
    } on Object catch (error) {
      debugPrint('Could not back up $key: $error');
    }
    return fallback();
  }

  Future<String?> _read() async {
    for (var left = _readTries - 1; left > 0; left--) {
      try {
        return await store.read(key);
      } on Object catch (error) {
        debugPrint('Could not read $key, trying again: $error');
      }
    }
    return store.read(key);
  }

  /// The first backup is the one most likely to hold real data, so it stays.
  Future<void> _backUp(String raw) async {
    if (await store.read(backupKey) == null) await store.write(backupKey, raw);
  }

  T _parse(String raw) {
    final json = jsonDecode(raw);
    if (json is! Map || !json.containsKey('data')) {
      throw const FormatException('not a versioned document');
    }
    final stored = json['v'];
    if (stored is! int || stored < 1 || stored > version) {
      throw FormatException('unsupported version $stored');
    }
    Object? data = json['data'];
    for (var v = stored; v < version; v++) {
      final migrate = migrations[v];
      if (migrate == null) throw FormatException('no migration from $v');
      data = migrate(data);
    }
    return decode(data);
  }

  Future<bool> _write(T value, {required bool erase}) async {
    final String text;
    try {
      text = jsonEncode({'v': version, 'data': encode(value)});
    } on Object catch (error) {
      debugPrint('Could not encode $key: $error');
      return false;
    }
    return _enqueue(() async {
      try {
        if (_backupPending && !erase) {
          final old = await store.read(key);
          if (old != null) await _backUp(old);
        }
        _backupPending = _unread = false;
        await store.write(key, text);
        if (erase) await store.remove(backupKey);
        return true;
      } on Object catch (error) {
        debugPrint('Could not save $key: $error');
        return false;
      }
    });
  }
}
