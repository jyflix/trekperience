import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../domain/domain.dart';
import 'audit.dart';
import 'notices.dart';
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

  /// Who flipped which of them is noted here, whatever [flags] says.
  void set(AppFlags flags) {
    guard.require(Permission.manageFlags);
    final before = state;
    final flipped = [
      for (final flag in Flag.values)
        if (flag.isOn(before) != flag.isOn(flags)) flag,
    ];
    if (flipped.isEmpty) return;
    final flip = (byId: me.id, at: now);
    state = flags.copyWith(flips: {...before.flips, for (final flag in flipped) flag: flip});
    for (final flag in flipped) {
      final name = switch (flag) {
        Flag.booking => 'booking',
        Flag.campfire => 'the campfire',
        Flag.sosDrill => 'SOS drills',
        Flag.newSignups => 'new sign-ups',
      };
      peek(auditProvider.notifier).record('Turned $name ${flag.isOn(flags) ? 'on' : 'off'}');
    }
    if (flipped.contains(Flag.booking)) _tellOrganisers(flags.bookingOpen);
  }

  /// They live off their seats, so they hear at once when none can be sold.
  void _tellOrganisers(bool open) => peek(noticesProvider.notifier).send(
    roles: const {Role.organiser},
    kind: NoticeKind.batch,
    title: open ? 'Booking is open again' : 'Booking is closed for everyone',
    body: open
        ? 'People can take seats on your batches again.'
        : 'Nobody can take a seat until an admin opens it again. Batches with people on them go '
              'ahead unless you call them off.',
    route: Routes.batches,
    isSetback: !open,
  );
}
