// Stays on the computer while integration_test/phone_test.dart runs on the
// phone. Saves the pictures it took to build/phone and says what it found. On
// GitHub both also stand on the page of the run.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';
import 'package:integration_test/common.dart';

Future<void> main() async {
  final phone = await FlutterDriver.connect();
  final answer = Response.fromJson(
    await phone.requestData(null, timeout: const Duration(minutes: 60)),
  );
  await phone.close();

  final {'notes': List<Object?> notes, 'pictures': Map<String, Object?> pictures} = answer.data!;
  final folder = Directory('build/phone')..createSync(recursive: true);
  for (final MapEntry(:key, :value) in pictures.entries) {
    final name = key.replaceAll(RegExp('[^a-z0-9-]+'), '_');
    File('${folder.path}/$name.png').writeAsBytesSync(base64Decode(value! as String));
  }
  _say(
    'notice',
    'On ${Platform.operatingSystem == 'macos' ? 'an iPhone' : 'Android'}',
    notes.join('\n'),
  );
  for (final failure in answer.failureDetails ?? const <Failure>[]) {
    _say('error', failure.methodName, failure.details ?? 'Nothing more is known.');
  }
  exit(answer.allTestsPassed ? 0 : 1);
}

/// GitHub cuts longer messages.
const _mostLines = 40;

void _say(String kind, String title, String text) {
  final short = text.trim().split('\n').take(_mostLines).join('\n');
  stdout.writeln(
    Platform.environment.containsKey('GITHUB_ACTIONS')
        ? '::$kind title=$title::${short.replaceAll('%', '%25').replaceAll('\r', '').replaceAll('\n', '%0A')}'
        : '$title\n$short\n',
  );
}
