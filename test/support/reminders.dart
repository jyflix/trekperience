import 'package:flutter/foundation.dart';
import 'package:trekperience/data/reminders/reminder_board.dart';
import 'package:trekperience/data/reminders/reminders.dart';

/// Keeps reminders where a test can read them, and taps them.
class PaperBoard implements ReminderBoard {
  /// What the phone answers when it is asked for permission.
  bool allowed = true;
  int settingsOpened = 0;
  List<Reminder> up = const [];
  ValueChanged<String>? _onTap;

  void tap(Reminder reminder) => _onTap!(reminder.route);

  @override
  Future<void> open(ValueChanged<String> onTap) async => _onTap = onTap;

  @override
  Future<bool> ask() async => allowed;

  @override
  Future<bool> mayShow() async => allowed;

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<void> put(List<Reminder> reminders) async => up = reminders;
}
