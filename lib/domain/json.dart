/// Reading saved JSON without trusting it.
///
/// A phone keeps what an older build wrote, so every model reads itself back
/// through these: a missing key, a wrong type or an enum name that no longer
/// exists becomes a sensible default instead of a crash.
library;

typedef Json = Map<String, Object?>;

T enumNamed<T extends Enum>(List<T> values, Object? name, T fallback) =>
    enumOrNull(values, name) ?? fallback;

T? enumOrNull<T extends Enum>(List<T> values, Object? name) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}

extension JsonRead on Json {
  String text(String key, [String fallback = '']) => textOrNull(key) ?? fallback;

  String? textOrNull(String key) {
    final value = this[key];
    return value is String ? value : null;
  }

  int whole(String key, [int fallback = 0]) => wholeOrNull(key) ?? fallback;

  int? wholeOrNull(String key) {
    final value = this[key];
    return value is num && value.isFinite ? value.round() : null;
  }

  double real(String key, [double fallback = 0]) => realOrNull(key) ?? fallback;

  double? realOrNull(String key) {
    final value = this[key];
    return value is num ? value.toDouble() : null;
  }

  bool flag(String key, [bool fallback = false]) {
    final value = this[key];
    return value is bool ? value : fallback;
  }

  /// Instants are saved in UTC and read back in local time.
  DateTime instant(String key) => instantOrNull(key) ?? DateTime.fromMillisecondsSinceEpoch(0);

  DateTime? instantOrNull(String key) => DateTime.tryParse(text(key))?.toLocal();

  /// Calendar dates carry no time zone: the 14th is the 14th everywhere.
  DateTime date(String key) => DateTime.tryParse(text(key)) ?? DateTime(1970);

  List<String> texts(String key) => [
    for (final item in _list(key))
      if (item is String) item,
  ];

  List<int> wholes(String key) => [
    for (final item in _list(key))
      if (item is num) item.round(),
  ];

  Json? object(String key) {
    final value = this[key];
    return value is Json ? value : null;
  }

  /// Reads a list of objects, skipping anything that is not one.
  List<T> objects<T>(String key, T Function(Json) read) => readObjects(_list(key), read);

  List<Object?> _list(String key) {
    final value = this[key];
    return value is List ? value : const [];
  }
}

List<T> readObjects<T>(Object? list, T Function(Json) read) => [
  if (list is List)
    for (final item in list)
      if (item is Json) read(item),
];

String writeInstant(DateTime time) => time.toUtc().toIso8601String();

String writeDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
