import '../json.dart';

/// Who is holding the phone.
class Session {
  const Session({this.userId, this.sawWelcome = false});

  final String? userId;

  /// Whether the welcome story has been watched, so it plays only once.
  final bool sawWelcome;

  bool get isSignedIn => userId != null;

  Json toJson() => {'userId': userId, 'sawWelcome': sawWelcome};

  factory Session.fromJson(Json j) =>
      Session(userId: j.textOrNull('userId'), sawWelcome: j.flag('sawWelcome'));

  @override
  bool operator ==(Object other) =>
      other is Session && other.userId == userId && other.sawWelcome == sawWelcome;

  @override
  int get hashCode => Object.hash(userId, sawWelcome);
}

/// Preferences of this phone. They stay put when someone else signs in.
class AppSettings {
  const AppSettings({
    this.themeMode = 'system',
    this.reduceMotion = false,
    this.haptics = true,
    this.feet = false,
    this.liveWeather = true,
    this.reminders = false,
    this.worksSaturdays = false,
    this.compareIds = const [],
  });

  /// The name of a Flutter `ThemeMode`: system, light or dark.
  final String themeMode;
  final bool reduceMotion;
  final bool haptics;

  /// Show altitudes in feet. Everything is stored in metres.
  final bool feet;

  /// Ask the internet for forecasts. Off means seasonal estimates only.
  final bool liveWeather;

  /// Let the phone say when a trip comes up. Off until someone asks for it,
  /// because the phone wants its permission then.
  final bool reminders;

  /// A six-day week, which makes for fewer long weekends.
  final bool worksSaturdays;

  /// Treks picked for a side-by-side look, two at most.
  final List<String> compareIds;

  AppSettings copyWith({
    String? themeMode,
    bool? reduceMotion,
    bool? haptics,
    bool? feet,
    bool? liveWeather,
    bool? reminders,
    bool? worksSaturdays,
    List<String>? compareIds,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    haptics: haptics ?? this.haptics,
    feet: feet ?? this.feet,
    liveWeather: liveWeather ?? this.liveWeather,
    reminders: reminders ?? this.reminders,
    worksSaturdays: worksSaturdays ?? this.worksSaturdays,
    compareIds: compareIds ?? this.compareIds,
  );

  Json toJson() => {
    'themeMode': themeMode,
    'reduceMotion': reduceMotion,
    'haptics': haptics,
    'feet': feet,
    'liveWeather': liveWeather,
    'reminders': reminders,
    'worksSaturdays': worksSaturdays,
    'compareIds': compareIds,
  };

  factory AppSettings.fromJson(Json j) => AppSettings(
    themeMode: switch (j['themeMode']) {
      final String mode when const {'light', 'dark'}.contains(mode) => mode,
      _ => 'system',
    },
    reduceMotion: j.flag('reduceMotion'),
    haptics: j.flag('haptics', true),
    feet: j.flag('feet'),
    liveWeather: j.flag('liveWeather', true),
    reminders: j.flag('reminders'),
    worksSaturdays: j.flag('worksSaturdays'),
    compareIds: j.texts('compareIds'),
  );
}

/// One of the switches in [AppFlags].
enum Flag {
  booking,
  campfire,
  sosDrill,
  newSignups;

  bool isOn(AppFlags flags) => switch (this) {
    booking => flags.bookingOpen,
    campfire => flags.campfireOpen,
    sosDrill => flags.sosDrill,
    newSignups => flags.newSignups,
  };
}

/// Who last flipped a switch, and when.
typedef Flip = ({String byId, DateTime at});

/// Switches the admin holds for the whole platform.
class AppFlags {
  const AppFlags({
    this.bookingOpen = true,
    this.campfireOpen = true,
    this.sosDrill = false,
    this.newSignups = true,
    this.flips = const {},
  });

  final bool bookingOpen;
  final bool campfireOpen;

  /// Every SOS raised while this is on is marked as a drill.
  final bool sosDrill;
  final bool newSignups;

  /// The last time each switch was flipped. The store keeps this, so it does not
  /// count when two sets of switches are compared.
  final Map<Flag, Flip> flips;

  AppFlags copyWith({
    bool? bookingOpen,
    bool? campfireOpen,
    bool? sosDrill,
    bool? newSignups,
    Map<Flag, Flip>? flips,
  }) => AppFlags(
    bookingOpen: bookingOpen ?? this.bookingOpen,
    campfireOpen: campfireOpen ?? this.campfireOpen,
    sosDrill: sosDrill ?? this.sosDrill,
    newSignups: newSignups ?? this.newSignups,
    flips: flips ?? this.flips,
  );

  Json toJson() => {
    'bookingOpen': bookingOpen,
    'campfireOpen': campfireOpen,
    'sosDrill': sosDrill,
    'newSignups': newSignups,
    'flips': {
      for (final MapEntry(key: flag, value: flip) in flips.entries)
        flag.name: {'byId': flip.byId, 'at': writeInstant(flip.at)},
    },
  };

  factory AppFlags.fromJson(Json j) => AppFlags(
    bookingOpen: j.flag('bookingOpen', true),
    campfireOpen: j.flag('campfireOpen', true),
    sosDrill: j.flag('sosDrill'),
    newSignups: j.flag('newSignups', true),
    flips: {
      for (final flag in Flag.values)
        if (j.object('flips')?.object(flag.name) case final flip?)
          flag: (byId: flip.text('byId'), at: flip.instant('at')),
    },
  );

  @override
  bool operator ==(Object other) =>
      other is AppFlags &&
      other.bookingOpen == bookingOpen &&
      other.campfireOpen == campfireOpen &&
      other.sosDrill == sosDrill &&
      other.newSignups == newSignups;

  @override
  int get hashCode => Object.hash(bookingOpen, campfireOpen, sosDrill, newSignups);
}
