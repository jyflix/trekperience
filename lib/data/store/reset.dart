import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../photos.dart';
import 'persisted_notifier.dart';
import 'settings.dart';

/// Puts the demo back to its first launch, as if that were today: everyone is
/// signed out and everything anyone changed is gone, the app's copies of their
/// photos with it. Theme, motion and units
/// stay, because those belong to the person holding the phone.
final demoResetProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    final settings = ref.read(settingsProvider);
    final cleared = ref.read(storeWriterProvider).clear();
    ref.read(storeEpochProvider.notifier).advance();
    ref.read(settingsProvider.notifier).change((_) => settings.copyWith(compareIds: const []));
    await (cleared, PhotoShelf.clearAll()).wait;
  },
);
