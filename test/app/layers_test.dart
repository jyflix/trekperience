import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Keeps the folders of `lib/` from growing into each other. What may lean on
/// what is explained in `docs/ARCHITECTURE.md`.
void main() {
  /// Folder to the folders it may import, besides itself.
  const allowed = {
    // A role is a cap colour, so the stones have to know the five roles.
    'core': {'domain/dates.dart', 'domain/role.dart'},
    'domain': {'core/scenery/scene_spec.dart'},
    'data': {'core', 'domain', 'app/routes.dart'},
    'common': {'core', 'domain', 'data', 'app/routes.dart', 'app/tabs.dart'},
    'features': {'core', 'domain', 'data', 'common', 'app/routes.dart', 'app/tabs.dart'},
  };

  final import = RegExp(r"^(?:import|export) '([^']+)'", multiLine: true);

  /// Every import of the app's own files, as paths below `lib/`.
  Iterable<(String from, String to)> imports() sync* {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final from = Uri.parse(file.path.substring('lib/'.length));
      for (final match in import.allMatches(file.readAsStringSync())) {
        final to = match[1]!;
        if (!to.contains(':')) yield (from.path, from.resolve(to).path);
      }
    }
  }

  test('folders lean only on what is below them', () {
    final wrong = [
      for (final (from, to) in imports())
        if (allowed[from.split('/').first] case final may?)
          if (to.split('/').first != from.split('/').first &&
              !may.any((path) => to == path || to.startsWith('$path/')))
            '$from imports $to',
    ];
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });

  test('features never import each other', () {
    final wrong = [
      for (final (from, to) in imports())
        if (from.startsWith('features/') &&
            to.startsWith('features/') &&
            from.split('/')[1] != to.split('/')[1])
          '$from imports $to',
    ];
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });

  test('nobody uses the deprecated material library or the wall clock', () {
    final wrong = [
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart'))
          for (final (index, line) in file.readAsLinesSync().indexed)
            if (line.contains("'package:flutter/material.dart'") ||
                line.contains("'package:flutter/cupertino.dart'") ||
                (line.contains('DateTime.now(') && !_ownsTheClock.contains(file.path)))
              '${file.path}:${index + 1}: ${line.trim()}',
    ];
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });
}

/// The one place where the time of day comes from.
const _ownsTheClock = {'lib/data/store/clock.dart'};
