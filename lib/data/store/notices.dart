import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../seed/seeder.dart';
import 'audit.dart';
import 'persisted_notifier.dart';
import 'users.dart';
import 'world.dart';

/// Every notice on this phone, newest first. Screens want [myNoticesProvider].
final noticesProvider = NotifierProvider<NoticesNotifier, List<Notice>>(NoticesNotifier.new);

/// What the signed-in account should see, newest first.
final myNoticesProvider = Provider<List<Notice>>((ref) {
  final me = ref.watch(currentUserProvider);
  if (me == null) return const [];
  return [
    for (final notice in ref.watch(noticesProvider))
      if (notice.isFor(me)) notice,
  ];
});

final unreadCountProvider = Provider<int>((ref) {
  final me = ref.watch(currentUserProvider);
  if (me == null) return 0;
  return ref.watch(myNoticesProvider).where((notice) => !notice.isReadBy(me.id)).length;
});

class NoticesNotifier extends PersistedList<Notice> with SeededState {
  static const _keep = 400;

  @override
  String storeKey() => 'notices';

  @override
  List<Notice> pick(SeedWorld world) => world.notices;

  @override
  Notice readItem(Json json) => Notice.fromJson(json);

  @override
  Json writeItem(Notice item) => item.toJson();

  void markRead(String id) => _read((notice) => notice.id == id);

  void markAllRead() => _read((_) => true);

  /// Open to suspended accounts too: one of these tells them why.
  void _read(bool Function(Notice) matches) {
    final me = this.me;
    bool due(Notice notice) => !notice.isReadBy(me.id) && notice.isFor(me) && matches(notice);
    if (!state.any(due)) return;
    state = [
      for (final notice in state)
        due(notice) ? notice.copyWith(readBy: {...notice.readBy, me.id}) : notice,
    ];
  }

  /// For the store's own use. Goes to one person ([to]) or to everyone who
  /// holds one of [roles]. Those in [readBy] know already. [isSetback] when it
  /// says that something somebody counted on will not happen.
  void send({
    String? to,
    Set<Role>? roles,
    required NoticeKind kind,
    required String title,
    required String body,
    String? route,
    bool isSetback = false,
    Set<String> readBy = const {},
  }) => state = [
    Notice(
      id: ids.next('nt'),
      userId: to,
      roles: roles,
      kind: kind,
      title: title,
      body: body,
      at: now,
      route: route,
      isSetback: isSetback,
      readBy: readBy,
    ),
    ...state.take(_keep - 1),
  ];
}

/// Every banner ever published, newest first.
final announcementsProvider = NotifierProvider<AnnouncementsNotifier, List<Announcement>>(
  AnnouncementsNotifier.new,
);

/// Banners the signed-in role should see now, most serious first.
final activeAnnouncementsProvider = Provider<List<Announcement>>((ref) {
  final role = ref.watch(roleProvider);
  return [
    for (final item in ref.watch(announcementsProvider))
      if (item.isFor(role)) item,
  ]..sort((a, b) => b.level.index.compareTo(a.level.index));
});

class AnnouncementsNotifier extends PersistedList<Announcement> with SeededState {
  @override
  String storeKey() => 'announcements';

  @override
  List<Announcement> pick(SeedWorld world) => world.announcements;

  @override
  Announcement readItem(Json json) => Announcement.fromJson(json);

  @override
  Json writeItem(Announcement item) => item.toJson();

  /// Puts a banner up and a notice in everyone's list. An empty [audience]
  /// means everyone.
  Announcement publish({
    required AdvisoryLevel level,
    required String title,
    required String body,
    Set<Role> audience = const {},
  }) {
    guard.require(Permission.broadcast);
    final item = Announcement(
      id: ids.next('an'),
      level: level,
      title: title.trim(),
      body: body.trim(),
      audience: audience,
      at: now,
      byName: me.name,
    );
    state = [item, ...state];
    peek(noticesProvider.notifier).send(
      roles: audience.isEmpty ? Role.values.toSet() : audience,
      kind: level == AdvisoryLevel.info ? NoticeKind.tip : NoticeKind.safety,
      title: item.title,
      body: item.body,
      route: Routes.home,
    );
    peek(auditProvider.notifier).record('Published “${item.title}”');
    return item;
  }

  void withdraw(String id) {
    guard.require(Permission.broadcast);
    final item = state.where((item) => item.id == id && item.active);
    if (item.isEmpty) return;
    peek(auditProvider.notifier).record('Withdrew “${item.first.title}”');
    state = [for (final item in state) item.id == id ? item.copyWith(active: false) : item];
  }
}
