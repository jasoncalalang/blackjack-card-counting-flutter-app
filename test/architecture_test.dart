import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _directive = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// Path from the repository root, with forward slashes, to source.
Map<String, String> _sources(String root) => {
  for (final file
      in Directory(root)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')))
    file.path.replaceAll(r'\', '/'): file.readAsStringSync(),
};

Iterable<String> _imports(String source) =>
    _directive.allMatches(source).map((m) => m[1]!);

/// The layer a file in lib belongs to, such as `core` or `features/table`.
String _layer(String path) {
  final parts = path.split('/');
  return parts.first == 'features' ? parts.take(2).join('/') : parts.first;
}

void main() {
  const own = 'package:ace_count/';
  final lib = _sources('lib');

  /// Every import in lib that [broken] rejects, as `file -> import`.
  List<String> violations(bool Function(String layer, String import) broken) =>
      [
        for (final MapEntry(key: path, value: source) in lib.entries)
          for (final import in _imports(source))
            if (broken(_layer(path.substring('lib/'.length)), import))
              '$path -> $import',
      ];

  test('there is something to check', () {
    expect(lib, contains('lib/main.dart'));
    expect(_imports(lib['lib/main.dart']!), isNotEmpty);
  });

  test('core is pure Dart', () {
    expect(
      violations(
        (layer, import) =>
            layer == 'core' &&
            !import.startsWith('${own}core/') &&
            !(import.startsWith('dart:') && import != 'dart:ui'),
      ),
      isEmpty,
    );
  });

  test('core takes randomness and time from its caller', () {
    final hidden = RegExp(
      r'\bRandom(\.secure)?\(\)|\bDateTime\.now\b|\bStopwatch\b',
    );
    expect([
      for (final MapEntry(key: path, value: source) in lib.entries)
        if (path.startsWith('lib/core/') && hidden.hasMatch(source)) path,
    ], isEmpty);
  });

  test('Material comes from material_ui', () {
    final sources = {...lib, ..._sources('test')};
    expect([
      for (final MapEntry(key: path, value: source) in sources.entries)
        if (_imports(source).any(
          (i) =>
              i == 'package:flutter/material.dart' ||
              i == 'package:flutter/cupertino.dart',
        ))
          path,
    ], isEmpty);
  });

  test('lib imports itself by package name', () {
    expect(violations((_, import) => !import.contains(':')), isEmpty);
  });

  test('dependencies point one way', () {
    const allowed = {
      'core': {'core'},
      'state': {'core', 'state'},
      'ui': {'core', 'state', 'ui'},
      'app': {'core', 'state', 'ui', 'features', 'app'},
      'main.dart': {'state', 'app'},
    };
    expect(
      violations((layer, import) {
        if (!import.startsWith(own)) return false;
        final target = _layer(import.substring(own.length));
        // A feature may use the shared layers and itself, never another one.
        if (layer.startsWith('features/')) {
          return target != layer && !allowed['ui']!.contains(target);
        }
        return !allowed[layer]!.contains(target.split('/').first);
      }),
      isEmpty,
    );
  });

  test('only the theme defines colours', () {
    final hex = RegExp(r'0x[0-9A-Fa-f]{6,8}\b');
    expect([
      for (final MapEntry(key: path, value: source) in lib.entries)
        if (path != 'lib/ui/theme.dart' && hex.hasMatch(source)) path,
    ], isEmpty);
  });
}
