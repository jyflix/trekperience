import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What people read is written in one hand.
void main() {
  final code = [
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart') && !file.path.endsWith('licence_texts.dart')) file,
  ];

  /// The lines of [file] without their comments.
  Iterable<(int, String)> lines(File file) sync* {
    for (final (i, line) in file.readAsLinesSync().indexed) {
      final text = line.trimLeft();
      if (text.startsWith('//') || text.startsWith('import ')) continue;
      yield (i + 1, line);
    }
  }

  test('apostrophes and quotation marks are curly', () {
    // Lucky\'s, Lucky's in double quotes, ${name}\'s, "a title" in a sentence.
    final straight = RegExp(
      r'''[A-Za-z}]\\'[A-Za-z ]|"[^"']*[A-Za-z}]'[a-z ][^"]*"|'[^'"]*[ (]"[$A-Za-z][^']*'|'"\$''',
    );
    final found = [
      for (final file in code)
        for (final (number, line) in lines(file))
          if (straight.hasMatch(line) && !line.contains('RegExp('))
            '${file.path}:$number ${line.trim()}',
    ];
    expect(found, isEmpty, reason: '\n${found.join('\n')}');
  });

  test('nobody shouts', () {
    final loud = RegExp(r"[a-z]!['\s]");
    final found = [
      for (final file in code)
        for (final (number, line) in lines(file))
          // A sentence, and not the end of something like `trek!`.
          if (RegExp("['\"][^'\"]*[a-z] [^'\"]*!['\"]").hasMatch(line) && loud.hasMatch(line))
            '${file.path}:$number ${line.trim()}',
    ];
    expect(found, isEmpty, reason: '\n${found.join('\n')}');
  });
}
