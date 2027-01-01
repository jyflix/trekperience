import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../../domain/domain.dart';
import 'clock.dart';
import 'guard.dart';

/// What every store notifier needs to hand while it changes something.
mixin StoreAccess<T> on Notifier<T> {
  /// Reads another provider from inside a mutation.
  ///
  /// One action often reaches back into state derived from the very notifier
  /// that is acting: giving someone a role asks the guard, which asks the user
  /// list. `ref.read` treats that as a cycle. In `build` it would be one; in a
  /// mutation it is not, so these reads go through the container.
  R peek<R>(ProviderListenable<R> provider) => ref.container.read(provider);

  Guard get guard => peek(guardProvider);

  /// The signed-in account.
  AppUser get me => guard.requireUser();

  DateTime get now => peek(clockProvider)();

  Ids get ids => peek(idsProvider);
}
