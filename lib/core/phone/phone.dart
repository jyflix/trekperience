import 'package:flutter/services.dart';

/// The few things the app asks of the phone itself. They are written by hand in
/// `MainActivity.kt` and `AppDelegate.swift`. Where there is no such phone, as in
/// a browser or a test, nothing happens.
abstract final class Phone {
  static const channel = MethodChannel('trekperience/phone');

  /// Turns the phone's own torch on or off. True when it did as told: some
  /// phones have none, and a camera in use keeps it to itself.
  static Future<bool> torch(bool on) async => await _ask<bool>('torch', on) ?? false;

  /// Keeps the screen from going dark. Use [ScreenLight] instead, which lets go
  /// again when the page closes.
  static Future<void> keepAwake(bool on) => _ask('keepAwake', on);

  /// Sets the screen's brightness from 0 to 1. Null hands it back to the phone.
  static Future<void> brightness(double? level) => _ask('brightness', level);

  /// Android 13 and later show the "recording your trek" notice only after
  /// asking. The walk is recorded whatever the answer.
  static Future<void> askToNotify() => _ask('askToNotify');

  static Future<T?> _ask<T>(String method, [Object? value]) async {
    try {
      return await channel.invokeMethod<T>(method, value);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
