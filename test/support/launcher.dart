import 'package:flutter/foundation.dart';
import 'package:quick_actions/quick_actions.dart';
// The plugin's own base class is the only way to stand in for a launcher.
// ignore: depend_on_referenced_packages
import 'package:quick_actions_platform_interface/platform_interface/quick_actions_platform.dart';

/// The phone's home screen.
class Launcher extends QuickActionsPlatform {
  /// Puts one in the place of the phone's own.
  static Launcher install() {
    final launcher = Launcher();
    QuickActionsPlatform.instance = launcher;
    return launcher;
  }

  List<ShortcutItem> items = const [];

  /// The shortcut that started the app, if one did, and how long the phone
  /// takes to say so.
  String? startedWith;
  Duration takes = Duration.zero;
  ValueChanged<String>? _onTap;

  void tap(String type) => _onTap!(type);

  @override
  Future<void> initialize(QuickActionHandler handler) async {
    _onTap = handler;
    if (startedWith case final type?) {
      await Future<void>.delayed(takes);
      // Android's plugin tells it twice.
      handler(type);
      handler(type);
    }
  }

  @override
  Future<void> setShortcutItems(List<ShortcutItem> items) async => this.items = items;
}
