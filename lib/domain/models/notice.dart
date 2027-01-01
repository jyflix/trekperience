import '../json.dart';
import '../role.dart';
import 'app_user.dart';

enum NoticeKind { booking, batch, safety, community, role, tip }

/// A line in someone's notification list.
class Notice {
  const Notice({
    required this.id,
    this.userId,
    this.roles,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    this.route,
    this.isSetback,
    this.readBy = const {},
  });

  final String id;

  /// The one person it is for. When null it goes to everyone in [roles].
  final String? userId;
  final Set<Role>? roles;
  final NoticeKind kind;
  final String title;
  final String body;
  final DateTime at;

  /// Where tapping it leads, one of `Routes`.
  final String? route;

  /// Whether it says that something will not happen: a cancellation, a closure.
  /// Null in what was saved before this was kept.
  final bool? isSetback;

  /// Shared notices are read by each person separately.
  final Set<String> readBy;

  bool isFor(AppUser user) => userId == null
      ? (roles?.contains(user.role) ?? false) && !at.isBefore(user.joined)
      : userId == user.id;

  bool isReadBy(String userId) => readBy.contains(userId);

  Notice copyWith({Set<String>? readBy}) => Notice(
    id: id,
    userId: userId,
    roles: roles,
    kind: kind,
    title: title,
    body: body,
    at: at,
    route: route,
    isSetback: isSetback,
    readBy: readBy ?? this.readBy,
  );

  Json toJson() => {
    'id': id,
    'userId': userId,
    'roles': _writeRoles(roles),
    'kind': kind.name,
    'title': title,
    'body': body,
    'at': writeInstant(at),
    'route': route,
    'isSetback': isSetback,
    'readBy': [...readBy],
  };

  factory Notice.fromJson(Json j) => Notice(
    id: j.text('id'),
    userId: j.textOrNull('userId'),
    roles: j['roles'] == null ? null : _readRoles(j),
    kind: enumNamed(NoticeKind.values, j['kind'], NoticeKind.tip),
    title: j.text('title'),
    body: j.text('body'),
    at: j.instant('at'),
    route: j.textOrNull('route'),
    isSetback: switch (j['isSetback']) {
      final bool known => known,
      _ => null,
    },
    readBy: j.texts('readBy').toSet(),
  );
}

enum AdvisoryLevel {
  info('Info'),
  advisory('Advisory'),
  alert('Alert');

  const AdvisoryLevel(this.label);

  final String label;
}

/// A banner the admin puts at the top of everyone's home.
class Announcement {
  const Announcement({
    required this.id,
    required this.level,
    required this.title,
    required this.body,
    this.audience = const {},
    required this.at,
    required this.byName,
    this.active = true,
    this.isSample = false,
  });

  final String id;
  final AdvisoryLevel level;
  final String title;
  final String body;

  /// Who sees it. Empty means everyone.
  final Set<Role> audience;
  final DateTime at;
  final String byName;
  final bool active;

  /// Made up for the demo, and not by anybody who knows today's weather.
  final bool isSample;

  bool isFor(Role role) => active && (audience.isEmpty || audience.contains(role));

  Announcement copyWith({bool? active}) => Announcement(
    id: id,
    level: level,
    title: title,
    body: body,
    audience: audience,
    at: at,
    byName: byName,
    active: active ?? this.active,
    isSample: isSample,
  );

  Json toJson() => {
    'id': id,
    'level': level.name,
    'title': title,
    'body': body,
    'roles': _writeRoles(audience),
    'at': writeInstant(at),
    'byName': byName,
    'active': active,
    if (isSample) 'isSample': true,
  };

  factory Announcement.fromJson(Json j) => Announcement(
    id: j.text('id'),
    level: enumNamed(AdvisoryLevel.values, j['level'], AdvisoryLevel.info),
    title: j.text('title'),
    body: j.text('body'),
    audience: _readRoles(j),
    at: j.instant('at'),
    byName: j.text('byName'),
    active: j.flag('active'),
    isSample: j.flag('isSample'),
  );
}

/// Who did what. Written by the store, never edited.
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.at,
    required this.actorId,
    required this.actorName,
    required this.actorRole,
    required this.text,
  });

  final String id;
  final DateTime at;
  final String actorId;
  final String actorName;

  /// The role they held then, which may not be the one they hold now.
  final Role actorRole;
  final String text;

  Json toJson() => {
    'id': id,
    'at': writeInstant(at),
    'actorId': actorId,
    'actorName': actorName,
    'actorRole': actorRole.name,
    'text': text,
  };

  factory AuditEntry.fromJson(Json j) => AuditEntry(
    id: j.text('id'),
    at: j.instant('at'),
    actorId: j.text('actorId'),
    actorName: j.text('actorName'),
    actorRole: enumNamed(Role.values, j['actorRole'], Role.explorer),
    text: j.text('text'),
  );
}

List<String>? _writeRoles(Set<Role>? roles) =>
    roles == null ? null : [for (final role in roles) role.name];

Set<Role> _readRoles(Json j) => {
  for (final name in j.texts('roles')) ?enumOrNull(Role.values, name),
};
