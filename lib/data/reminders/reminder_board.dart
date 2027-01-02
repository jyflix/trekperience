import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' show TZDateTime, UTC;

import '../store/settings.dart';
import 'reminders.dart';

/// Where reminders are put up: the phone's own notifications, or a list in
/// tests. The phone keeps them and shows each at its time, with the app closed
/// and no internet.
abstract interface class ReminderBoard {
  /// Call once at the start. [onTap] gets the route of a reminder that was
  /// tapped, also of the one that started the app.
  Future<void> open(ValueChanged<String> onTap);

  /// Asks for the phone's permission. False when nothing will be shown.
  Future<bool> ask();

  /// Whether the phone would show a reminder now. Nobody is asked anything.
  Future<bool> mayShow();

  /// Opens the page of the phone's settings where this is decided.
  Future<void> openSettings();

  /// Puts up [reminders] in place of all that are still waiting.
  Future<void> put(List<Reminder> reminders);
}

final reminderBoardProvider = Provider<ReminderBoard>((ref) => PhoneReminderBoard());

/// Whether the phone lets reminders through. Anybody can change their mind in
/// the phone's settings, so it is looked up whenever a switch for reminders
/// comes up and whenever the app comes back to the front.
final remindersAllowedProvider = FutureProvider.autoDispose<bool>((ref) {
  final life = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(life.dispose);
  return ref.watch(reminderBoardProvider).mayShow();
});

/// Turns reminders on or off. The answer is false when the phone will not show
/// any, and they stay off then.
final reminderSwitchProvider = Provider<Future<bool> Function(bool on)>(
  (ref) => (on) async {
    final may = !on || await ref.read(reminderBoardProvider).ask();
    if (may) {
      ref.read(settingsProvider.notifier).change((settings) => settings.copyWith(reminders: on));
      ref.invalidate(remindersAllowedProvider);
    }
    return may;
  },
);

/// The notifications of Android and iOS. Anywhere else, and whenever the phone
/// has trouble with them, nothing happens: a reminder is a courtesy, and no
/// reason to stop anyone.
class PhoneReminderBoard implements ReminderBoard {
  /// The kind of notification as Android lists it in the settings of the app,
  /// where it can be turned off by itself.
  static const _channel = 'trips';

  final _plugin = FlutterLocalNotificationsPlugin();

  /// One after the other, so that two changes in a row cannot mix.
  Future<void> _last = Future.value();

  static bool get _works =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> open(ValueChanged<String> onTap) => _quietly(null, () async {
    void tapped(NotificationResponse? response) {
      if (response?.payload case final route?) onTap(route);
    }

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        // Asked for in [ask], when someone wants to be reminded.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: tapped,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch != null && launch.didNotificationLaunchApp) tapped(launch.notificationResponse);
  });

  /// The phone asks once. Whoever wants to know meanwhile waits for the same
  /// answer.
  Future<bool>? _asking;

  @override
  Future<bool> ask() => _asking ??= _ask().whenComplete(() => _asking = null);

  Future<bool> _ask() => _quietly(false, () async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  });

  @override
  Future<bool> mayShow() => _quietly(true, () async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      if (await android.areNotificationsEnabled() == false) return false;
      final channels = await android.getNotificationChannels() ?? const [];
      return !channels.any(
        (channel) => channel.id == _channel && channel.importance == Importance.none,
      );
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return (await ios?.checkPermissions())?.isEnabled ?? true;
  });

  @override
  Future<void> openSettings() => _quietly(null, _plugin.openAppNotificationSettings);

  @override
  Future<void> put(List<Reminder> reminders) => _last = _last.then(
    (_) => _quietly(null, () async {
      await _plugin.cancelAllPendingNotifications();
      for (final (id, reminder) in reminders.indexed) {
        await _plugin.zonedSchedule(
          id: id,
          title: reminder.title,
          body: reminder.body,
          payload: reminder.route,
          scheduledDate: TZDateTime.from(reminder.at, UTC),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _channel,
              'Before a trip',
              channelDescription: 'A week before you leave and on the evening before',
              importance: Importance.high,
              priority: Priority.high,
              // Or a longer text is cut after the first line.
              styleInformation: BigTextStyleInformation(reminder.body),
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          // A few minutes either way do no harm, and exact alarms need a
          // permission of their own.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }),
  );

  static Future<T> _quietly<T>(T otherwise, Future<T> Function() work) async {
    if (!_works) return otherwise;
    try {
      return await work();
    } on Object catch (error) {
      debugPrint('Reminders: $error');
      return otherwise;
    }
  }
}
