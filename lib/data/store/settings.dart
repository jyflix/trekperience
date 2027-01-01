import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import 'audit.dart';
import 'persisted_notifier.dart';

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class SettingsNotifier extends PersistedNotifier<AppSettings> {
  @override
  String storeKey() => 'settings';

  @override
  AppSettings seed() => const AppSettings();

  @override
  AppSettings decode(Object json) => AppSettings.fromJson(json as Map<String, Object?>);

  @override
  Object encode(AppSettings value) => value.toJson();

  void change(AppSettings Function(AppSettings settings) edit) => state = edit(state);

  /// Adds a trek to the side-by-side pair or takes it out. A third pick
  /// pushes out the oldest.
  void toggleCompare(String trekId) {
    final picked = state.compareIds;
    final next = picked.contains(trekId)
        ? [
            for (final id in picked)
              if (id != trekId) id,
          ]
        : [...picked.skip(picked.length > 1 ? picked.length - 1 : 0), trekId];
    state = state.copyWith(compareIds: next);
  }
}

final flagsProvider = NotifierProvider<FlagsNotifier, AppFlags>(FlagsNotifier.new);

class FlagsNotifier extends PersistedNotifier<AppFlags> {
  @override
  String storeKey() => 'flags';

  @override
  AppFlags seed() => const AppFlags();

  @override
  AppFlags decode(Object json) => AppFlags.fromJson(json as Map<String, Object?>);

  @override
  Object encode(AppFlags value) => value.toJson();

  void set(AppFlags flags) {
    guard.require(Permission.manageFlags);
    final before = state;
    if (flags == before) return;
    state = flags;
    final audit = peek(auditProvider.notifier);
    void note(String name, bool was, bool isNow) {
      if (was != isNow) audit.record('Turned $name ${isNow ? 'on' : 'off'}');
    }

    note('booking', before.bookingOpen, flags.bookingOpen);
    note('the campfire', before.campfireOpen, flags.campfireOpen);
    note('SOS drills', before.sosDrill, flags.sosDrill);
    note('new sign-ups', before.newSignups, flags.newSignups);
  }
}
