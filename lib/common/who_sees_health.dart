import 'package:flutter/foundation.dart';

/// Who reads what somebody says about their health, and whom to call for them.
/// The same sentence wherever it is asked for, and it has to stay true to
/// `canViewRosterProvider`, which decides.
const whoSeesHealth =
    'You see this, and so do the leader and the organiser of a batch you book, and the safety '
    'desk of the app.';

/// Where it is kept. An iPhone puts what an app keeps into its backup, and
/// `shared_preferences` cannot be left out of that. Android is told to leave the
/// app out.
String get whereHealthIsKept => defaultTargetPlatform == TargetPlatform.iOS
    ? 'This demo sends it nowhere. If you back up your iPhone, it is part of the backup.'
    : 'This demo sends it nowhere, and it stays on this phone.';
