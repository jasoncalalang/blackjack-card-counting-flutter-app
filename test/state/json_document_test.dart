import 'dart:async';
import 'dart:convert';

import 'package:ace_count/state/json_document.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Holds every write until released, to expose ordering mistakes.
class _SlowStore extends MemoryKeyValueStore {
  final List<Completer<void>> gates = [];
  final List<String> written = [];
  @override
  Future<void> write(String key, String value) async {
    final gate = Completer<void>();
    gates.add(gate);
    await gate.future;
    written.add(value);
    await super.write(key, value);
  }
}

class _FlakyStore extends MemoryKeyValueStore {
  _FlakyStore(this.failures);
  int failures;
  @override
  Future<String?> read(String key) {
    if (failures-- > 0) throw StateError('busy');
    return super.read(key);
  }
}

JsonDocument<int> _doc(
  KeyValueStore store, {
  int version = 1,
  Map<int, Object? Function(Object?)> migrations = const {},
}) => JsonDocument(
  store: store,
  key: 'k',
  version: version,
  fallback: () => -1,
  decode: (json) => json as int,
  encode: (value) => value,
  migrations: migrations,
);

void main() {
  test('missing data gives the fallback and is not a recovery', () async {
    final store = MemoryKeyValueStore();
    final doc = _doc(store);
    expect(await doc.load(), -1);
    expect(doc.recovered, isFalse);
    expect(store.values, isEmpty);
  });

  test('saves with a version and loads again', () async {
    final store = MemoryKeyValueStore();
    expect(await _doc(store).save(7), isTrue);
    expect(jsonDecode(store.values['k']!), {'v': 1, 'data': 7});
    expect(await _doc(store).load(), 7);
  });

  for (final (name, raw) in [
    ('cut-off JSON', '{"v":1,"da'),
    ('empty text', ''),
    ('no envelope', '5'),
    ('no data', '{"v":1}'),
    ('no version', '{"data":5}'),
    ('version zero', '{"v":0,"data":5}'),
    ('version of the wrong type', '{"v":"1","data":5}'),
    ('a newer version', '{"v":2,"data":5}'),
    ('data that does not decode', '{"v":1,"data":"x"}'),
  ]) {
    test('$name is backed up and replaced', () async {
      final store = MemoryKeyValueStore({'k': raw});
      final doc = _doc(store);
      expect(await doc.load(), -1);
      expect(doc.recovered, isTrue);
      expect(store.values, {'k.backup': raw});

      final next = _doc(store);
      expect(await next.load(), -1);
      expect(next.recovered, isFalse, reason: 'reported once');
      expect(store.values['k.backup'], raw);
    });
  }

  test('a second bad document does not replace the first backup', () async {
    final store = MemoryKeyValueStore({'k': 'good data once'});
    await _doc(store).load();
    store.values['k'] = 'more rubbish';
    await _doc(store).load();
    expect(store.values['k.backup'], 'good data once');
  });

  test('one failed read is tried again', () async {
    final store = _FlakyStore(2)..values['k'] = '{"v":1,"data":5}';
    final doc = _doc(store);
    expect(await doc.load(), 5);
    expect((doc.recovered, doc.unread), (false, false));
  });

  test('migrations run in order; a gap or a throw is a recovery', () async {
    const raw = '{"v":1,"data":5}';
    int run(Object? d) => (d as int) * 10;
    final ok = _doc(
      MemoryKeyValueStore({'k': raw}),
      version: 3,
      migrations: {1: (d) => (d as int) + 1, 2: run},
    );
    expect(await ok.load(), 60);
    expect(ok.recovered, isFalse);

    for (final bad in <Map<int, Object? Function(Object?)>>[
      {1: run},
      {1: run, 2: (_) => throw StateError('bug')},
    ]) {
      final store = MemoryKeyValueStore({'k': raw});
      final doc = _doc(store, version: 3, migrations: bad);
      expect(await doc.load(), -1);
      expect(doc.recovered, isTrue);
      expect(store.values['k.backup'], raw);
    }
  });

  test('a failed read never destroys the stored data', () async {
    const raw = '{"v":1,"data":5}';
    final store = MemoryKeyValueStore({'k': raw})..failReads = true;
    final doc = _doc(store);
    expect(await doc.load(), -1);
    expect(doc.recovered, isTrue);
    expect(await doc.save(1), isFalse);
    expect(store.values, {'k': raw});

    store.failReads = false;
    expect(await doc.save(2), isTrue);
    expect(store.values, {'k': '{"v":1,"data":2}', 'k.backup': raw});
    expect(await doc.save(3), isTrue);
    expect(store.values['k.backup'], raw, reason: 'backed up only once');
  });

  test('a failed backup is tried again before the data is replaced', () async {
    final store = MemoryKeyValueStore({'k': 'junk'})..failWrites = true;
    final doc = _doc(store);
    expect(await doc.load(), -1);
    expect(store.values, {'k': 'junk'});
    store.failWrites = false;
    expect(await doc.save(4), isTrue);
    expect(store.values, {'k': '{"v":1,"data":4}', 'k.backup': 'junk'});
  });

  test('a failed write or encode returns false and later saves work', () async {
    final store = MemoryKeyValueStore()..failWrites = true;
    final doc = _doc(store);
    expect(await doc.save(1), isFalse);
    store.failWrites = false;
    expect(await doc.save(2), isTrue);

    final odd = JsonDocument<double>(
      store: store,
      key: 'odd',
      version: 1,
      fallback: () => 0,
      decode: (json) => json as double,
      encode: (value) => value,
    );
    expect(await odd.save(double.nan), isFalse);
    expect(await odd.save(1.5), isTrue);
  });

  test('writes stay in order and loads wait for them', () async {
    final store = _SlowStore();
    final doc = _doc(store);
    final saves = [doc.save(1), doc.save(2), doc.save(3)];
    final loaded = doc.load();
    for (var i = 0; i < 3; i++) {
      await pumpEventQueue();
      expect(store.gates, hasLength(i + 1), reason: 'one write at a time');
      store.gates[i].complete();
    }
    expect(await Future.wait(saves), [true, true, true]);
    expect(store.written.map((t) => (jsonDecode(t) as Map)['data']), [1, 2, 3]);
    expect(await loaded, 3);
  });

  test('a save stores the value as it was when called', () async {
    final store = _SlowStore();
    final doc = JsonDocument<List<int>>(
      store: store,
      key: 'k',
      version: 1,
      fallback: () => [],
      decode: (json) => (json as List).cast<int>(),
      encode: (value) => value,
    );
    final list = [1];
    final first = doc.save(list);
    final second = doc.save(list);
    list.add(2);
    await pumpEventQueue();
    store.gates[0].complete();
    await pumpEventQueue();
    store.gates[1].complete();
    await Future.wait([first, second]);
    expect(store.written, everyElement('{"v":1,"data":[1]}'));
  });

  test('reset also deletes the backup', () async {
    final store = MemoryKeyValueStore({'k': 'junk'});
    final doc = _doc(store);
    await doc.load();
    expect(store.values, contains('k.backup'));
    expect(await doc.reset(0), isTrue);
    expect(store.values, {'k': '{"v":1,"data":0}'});
  });
}
