import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/common/outside.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  for (final (phone, link) in const [
    (TargetPlatform.android, 'sms:+919812345678?body=Help%2C%2030.1%20%26%2079.5'),
    (TargetPlatform.iOS, 'sms:+919812345678&body=Help%2C%2030.1%20%26%2079.5'),
  ]) {
    test('a message is typed in on ${phone.name}', () {
      debugDefaultTargetPlatformOverride = phone;
      expect('${Outside.smsLink('+91 98123 45678', 'Help, 30.1 & 79.5')}', link);
    });
  }

  test('also without a number', () {
    expect('${Outside.smsLink('', 'Help')}', 'sms:?body=Help');
  });
}
