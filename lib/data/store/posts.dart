import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routes.dart';
import '../../core/scenery/scene_spec.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';
import '../../domain/wording.dart';
import '../seed/seeder.dart';
import 'audit.dart';
import 'guard.dart';
import 'notices.dart';
import 'persisted_notifier.dart';
import 'settings.dart';
import 'users.dart';
import 'world.dart';

/// Every post, newest first, hidden ones included. Screens want
/// [feedProvider].
final postsProvider = NotifierProvider<PostsNotifier, List<Post>>(PostsNotifier.new);

/// What the campfire shows, newest first.
final feedProvider = Provider<List<Post>>(
  (ref) => [
    for (final post in ref.watch(postsProvider))
      if (!post.hidden) post,
  ],
);

/// Once a post is taken down only its author and the moderators can still open
/// it; for everyone else this is null.
final postByIdProvider = Provider.family<Post?, String>((ref, id) {
  final guard = ref.watch(guardProvider);
  for (final post in ref.watch(postsProvider)) {
    if (post.id != id) continue;
    final seesHidden = guard.can(Permission.moderate) || guard.user?.id == post.authorId;
    return post.hidden && !seesHidden ? null : post;
  }
  return null;
});

/// Waiting for a moderator, most reported first.
final reportedPostsProvider = Provider<List<Post>>(
  (ref) => [
    for (final post in ref.watch(postsProvider))
      if (post.reports.isNotEmpty && !post.hidden) post,
  ]..sort((a, b) => b.reports.length.compareTo(a.reports.length)),
);

/// Taken down by a moderator, newest first.
final hiddenPostsProvider = Provider<List<Post>>(
  (ref) => [
    for (final post in ref.watch(postsProvider))
      if (post.hidden) post,
  ],
);

class PostsNotifier extends PersistedList<Post> with SeededState {
  @override
  String storeKey() => 'posts';

  @override
  List<Post> pick(SeedWorld world) => world.posts;

  @override
  Post readItem(Json json) => Post.fromJson(json);

  @override
  Json writeItem(Post item) => item.toJson();

  /// Shares something at the campfire. A [PostKind.buddy] post needs a [buddy]
  /// plan, and only that kind has one.
  Post add({
    PostKind kind = PostKind.story,
    required String text,
    String? trekId,
    SceneSpec? scene,
    String? photo,
    BuddyPlan? buddy,
  }) {
    final me = _mayWrite();
    if (text.trim().isEmpty) {
      throw const StoreRefusal(Refusal.invalid, 'Write something first.');
    }
    if ((kind == PostKind.buddy) != (buddy != null)) {
      throw const StoreRefusal(
        Refusal.invalid,
        'Say where you are leaving from, when, and how many can join.',
      );
    }
    if (buddy != null &&
        (buddy.seats < 1 || buddy.fromCity.trim().isEmpty || now.daysUntil(buddy.date) < 0)) {
      throw const StoreRefusal(
        Refusal.invalid,
        'A buddy plan needs a city, a date still to come and a free seat.',
      );
    }
    final post = Post(
      id: ids.next('po'),
      kind: kind,
      authorId: me.id,
      trekId: trekId,
      text: text.trim(),
      at: now,
      scene: scene,
      photo: photo,
      buddy: buddy,
    );
    state = [post, ...state];
    peek(usersProvider.notifier).award(me.id, Xp.post);
    return post;
  }

  /// Takes your own post back, with the XP it earned.
  void remove(String id) {
    final me = guard.requireActive();
    final post = _find(id);
    if (post.authorId != me.id) {
      throw const StoreRefusal(Refusal.notYours, 'You can only delete your own posts.');
    }
    state = [
      for (final other in state)
        if (other.id != id) other,
    ];
    peek(usersProvider.notifier).award(me.id, -Xp.post);
  }

  /// Says shabash, or takes it back. Explorers may too: it is the first thing
  /// most people do here.
  void toggleShabash(String id) {
    final me = guard.requireActive();
    final post = _find(id);
    _put(
      post.copyWith(
        shabash: post.shabash.contains(me.id)
            ? post.shabash.difference({me.id})
            : {...post.shabash, me.id},
      ),
    );
  }

  Comment comment(String id, String text) {
    final me = _mayWrite();
    final post = _find(id);
    if (text.trim().isEmpty) {
      throw const StoreRefusal(Refusal.invalid, 'Write something first.');
    }
    final comment = Comment(id: ids.next('co'), authorId: me.id, text: text.trim(), at: now);
    _put(post.copyWith(comments: [...post.comments, comment]));
    _tellAuthor(post, '${me.firstName} replied to you', comment.text);
    return comment;
  }

  /// Flags a post for the moderators. A second report from the same person
  /// replaces their reason.
  void report(String id, String reason) {
    final me = guard.requireActive();
    final post = _find(id);
    if (post.authorId == me.id) {
      throw const StoreRefusal(
        Refusal.invalid,
        'This is your own post. You can delete it instead.',
      );
    }
    _put(
      post.copyWith(
        reports: {
          ...post.reports,
          me.id: reason.trim().isEmpty ? 'No reason given' : reason.trim(),
        },
      ),
    );
    if (post.reports.isNotEmpty) return;
    peek(noticesProvider.notifier).send(
      roles: const {Role.admin},
      kind: NoticeKind.community,
      title: 'A post was reported',
      body: reason.trim().isEmpty ? 'No reason given.' : reason.trim(),
      route: Routes.moderation,
    );
  }

  /// Takes a post down. Its author hears why.
  void hide(String id, [String reason = '']) {
    guard.require(Permission.moderate);
    final post = _find(id);
    if (post.hidden) return;
    final why = reason.trim();
    _put(
      post.copyWith(
        takedown: () => Takedown(reason: why, byId: me.id, at: now),
      ),
    );
    _tellAuthor(
      post,
      'Your post was taken down',
      why.isEmpty ? 'It did not fit the campfire rules.' : why,
    );
    _audit('Took down', post, why);
  }

  /// Puts a post back, or keeps one that was only reported. Either way the
  /// reports have been dealt with, so they are cleared.
  void restore(String id) {
    guard.require(Permission.moderate);
    final post = _find(id);
    _put(post.copyWith(takedown: () => null, reports: const {}));
    if (post.hidden) {
      _tellAuthor(post, 'Your post is back', 'Sorry for the trouble.');
    }
    _audit(post.hidden ? 'Restored' : 'Kept', post);
  }

  /// Takes one of the free seats in someone's buddy plan.
  void joinBuddy(String id) {
    final me = _mayWrite();
    final post = _find(id);
    final plan = _plan(post);
    if (plan.joined.contains(me.id)) return;
    if (post.authorId == me.id) {
      throw const StoreRefusal(Refusal.invalid, 'This is your own plan. You are already going.');
    }
    if (now.daysUntil(plan.date) < 0) {
      throw const StoreRefusal(Refusal.tooLate, 'They have already left.');
    }
    if (plan.seatsLeft < 1) {
      throw const StoreRefusal(Refusal.soldOut, 'All the seats are taken.');
    }
    _put(post.copyWith(buddy: plan.copyWith(joined: {...plan.joined, me.id})));
    _tellAuthor(
      post,
      '${me.firstName} is coming with you',
      'From ${plan.fromCity} on ${shortDate(plan.date)}. '
          '${counted(plan.seatsLeft - 1, 'seat')} left.',
    );
  }

  void leaveBuddy(String id) {
    final me = guard.requireActive();
    final post = _find(id);
    final plan = _plan(post);
    if (!plan.joined.contains(me.id)) return;
    _put(post.copyWith(buddy: plan.copyWith(joined: plan.joined.difference({me.id}))));
    _tellAuthor(
      post,
      '${me.firstName} cannot make it',
      'A seat from ${plan.fromCity} on ${shortDate(plan.date)} is free again.',
    );
  }

  // Small jobs

  AppUser _mayWrite() {
    guard.require(Permission.postStories);
    if (!peek(flagsProvider).campfireOpen) {
      throw const StoreRefusal(
        Refusal.switchedOff,
        'The campfire is closed for now. Please come back later.',
      );
    }
    return me;
  }

  Post _find(String id) =>
      peek(postByIdProvider(id)) ??
      (throw const StoreRefusal(Refusal.notFound, 'That post is gone.'));

  BuddyPlan _plan(Post post) =>
      post.buddy ??
      (throw const StoreRefusal(Refusal.invalid, 'There is nothing to join on this post.'));

  void _put(Post post) => state = [for (final other in state) other.id == post.id ? post : other];

  void _tellAuthor(Post post, String title, String body) {
    if (post.authorId == me.id) return;
    peek(noticesProvider.notifier).send(
      to: post.authorId,
      kind: NoticeKind.community,
      title: title,
      body: body,
      route: Routes.post(post.id),
    );
  }

  void _audit(String what, Post post, [String why = '']) {
    final author = peek(userByIdProvider(post.authorId))?.name ?? 'someone';
    peek(auditProvider.notifier).record('$what a post by $author${why.isEmpty ? '' : ': $why'}');
  }
}
