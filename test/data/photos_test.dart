import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
// The plugin's own base class is the only way to stand in for a phone's folders.
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:trekperience/data/photos.dart';
import 'package:trekperience/data/store/reset.dart';
import 'package:trekperience/data/store/session.dart';

import 'phone.dart';

void main() {
  late Directory phoneFolder;

  setUp(() {
    phoneFolder = Directory.systemTemp.createTempSync('photos');
    addTearDown(() {
      if (phoneFolder.existsSync()) phoneFolder.deleteSync(recursive: true);
    });
    PathProviderPlatform.instance = _Folders(phoneFolder.path);
  });

  test('starting the demo afresh deletes the copies of photos, and only those', () async {
    final picked = File('${phoneFolder.path}/picked.jpg')..writeAsStringSync('a picture');
    final kept = [for (final shelf in PhotoShelf.values) await shelf.keep(XFile(picked.path))];
    for (final path in kept) {
      expect(File(path).readAsStringSync(), 'a picture');
    }

    final phone = Phone()..as(DemoAccounts.member);
    await phone.read(demoResetProvider)();
    expect(phone.read(sessionProvider).isSignedIn, isFalse);
    expect([for (final path in kept) File(path).existsSync()], everyElement(isFalse));
    expect(picked.existsSync(), isTrue);
  });

  test('the same picture picked twice is kept twice', () async {
    final picked = File('${phoneFolder.path}/scaled_IMG_0001.jpg')..writeAsStringSync('dawn');
    final first = await PhotoShelf.campfire.keep(XFile(picked.path));
    picked.writeAsStringSync('dusk');
    final second = await PhotoShelf.campfire.keep(XFile(picked.path));
    expect(second, isNot(first));
    expect(second, endsWith('.jpg'));
    await File(second).delete();
    expect(File(first).readAsStringSync(), 'dawn');
  });

  test('a phone that will not say where its folders are starts over all the same', () async {
    PathProviderPlatform.instance = _Folders(null);
    final phone = Phone()..as(DemoAccounts.member);
    await phone.read(demoResetProvider)();
    expect(phone.read(sessionProvider).isSignedIn, isFalse);
  });
}

class _Folders extends PathProviderPlatform {
  _Folders(this.documents);

  final String? documents;

  @override
  Future<String?> getApplicationDocumentsPath() async => documents;
}
