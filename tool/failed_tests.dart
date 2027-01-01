// Reads what `flutter test --file-reporter json:<file>` wrote and names every
// test that failed, as annotations that GitHub shows on the page of the run:
//
//   dart run tool/failed_tests.dart build/tests.json

import 'dart:convert';
import 'dart:io';

/// GitHub cuts longer messages.
const _mostLines = 30;

void main(List<String> args) {
  final suites = <int, String>{}, names = <int, String>{}, files = <int, String>{};
  final said = <int, StringBuffer>{};

  for (final line in File(args.single).readAsLinesSync()) {
    final event = switch (line.startsWith('{') ? jsonDecode(line) : null) {
      final Map<String, Object?> event => event,
      _ => const <String, Object?>{},
    };
    switch (event) {
      case {'type': 'suite', 'suite': {'id': final int id, 'path': final String path}}:
        suites[id] = path;
      case {
        'type': 'testStart',
        'test': {'id': final int id, 'name': final String name, 'suiteID': final int suite},
      }:
        names[id] = name;
        files[id] = suites[suite] ?? '';
      case {'type': 'print', 'testID': final int id, 'message': final String message}:
        (said[id] ??= StringBuffer()).writeln(message);
      case {'type': 'error', 'testID': final int id, 'error': final String error}:
        (said[id] ??= StringBuffer()).writeln(error);
      case {'type': 'testDone', 'testID': final int id, 'result': 'failure' || 'error'}:
        final file = files[id]!.replaceFirst('${Directory.current.path}/', '');
        final words = '${said[id] ?? ''}'.trim().split('\n').take(_mostLines).join('\n');
        stdout.writeln(
          '::error file=${_plain(file)},title=${_plain(names[id]!)}::${_message(words)}',
        );
    }
  }
}

String _message(String text) =>
    text.replaceAll('%', '%25').replaceAll('\r', '%0D').replaceAll('\n', '%0A');

/// Inside a property a comma or a colon would end it.
String _plain(String text) => _message(text).replaceAll(':', '%3A').replaceAll(',', '%2C');
