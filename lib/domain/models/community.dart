import '../../core/scenery/scene_spec.dart';
import '../json.dart';

enum PostKind {
  story('Story'),
  question('Question'),
  buddy('Buddy');

  const PostKind(this.label);

  final String label;
}

class Comment {
  const Comment({required this.id, required this.authorId, required this.text, required this.at});

  final String id;
  final String authorId;
  final String text;
  final DateTime at;

  Json toJson() => {'id': id, 'authorId': authorId, 'text': text, 'at': writeInstant(at)};

  factory Comment.fromJson(Json j) => Comment(
    id: j.text('id'),
    authorId: j.text('authorId'),
    text: j.text('text'),
    at: j.instant('at'),
  );
}

/// Sharing the road to a trailhead.
class BuddyPlan {
  const BuddyPlan({
    required this.fromCity,
    required this.date,
    required this.seats,
    required this.mode,
    this.joined = const {},
  });

  static const modes = ['Shared cab', 'Train', 'Bus'];

  final String fromCity;
  final DateTime date;

  /// How many people can still come along, not counting the author.
  final int seats;

  /// One of [modes].
  final String mode;

  /// Ids of the people who are in.
  final Set<String> joined;

  int get seatsLeft => seats - joined.length;

  BuddyPlan copyWith({Set<String>? joined}) => BuddyPlan(
    fromCity: fromCity,
    date: date,
    seats: seats,
    mode: mode,
    joined: joined ?? this.joined,
  );

  Json toJson() => {
    'fromCity': fromCity,
    'date': writeDate(date),
    'seats': seats,
    'mode': mode,
    'joined': [...joined],
  };

  factory BuddyPlan.fromJson(Json j) => BuddyPlan(
    fromCity: j.text('fromCity'),
    date: j.date('date'),
    seats: j.whole('seats'),
    mode: j.text('mode', modes.first),
    joined: j.texts('joined').toSet(),
  );
}

/// How a moderator took a post down.
class Takedown {
  const Takedown({this.reason = '', this.byId, this.at});

  /// What the author was told. Empty when no reason was given.
  final String reason;

  /// Null, like [at], for posts that were taken down before this was kept.
  final String? byId;
  final DateTime? at;

  Json toJson() => {'reason': reason, 'byId': byId, 'at': at == null ? null : writeInstant(at!)};

  factory Takedown.fromJson(Json j) =>
      Takedown(reason: j.text('reason'), byId: j.textOrNull('byId'), at: j.instantOrNull('at'));
}

class Post {
  const Post({
    required this.id,
    required this.kind,
    required this.authorId,
    this.trekId,
    required this.text,
    required this.at,
    this.shabash = const {},
    this.baseShabash = 0,
    this.comments = const [],
    this.scene,
    this.photo,
    this.buddy,
    this.reports = const {},
    this.takedown,
  });

  final String id;
  final PostKind kind;
  final String authorId;
  final String? trekId;
  final String text;
  final DateTime at;

  /// Ids of the people who said shabash.
  final Set<String> shabash;

  /// Shabash on seeded posts beyond the few people who exist in the demo.
  final int baseShabash;

  /// Oldest first.
  final List<Comment> comments;
  final SceneSpec? scene;

  /// Path to a picture on this phone.
  final String? photo;
  final BuddyPlan? buddy;

  /// Who reported it, and why.
  final Map<String, String> reports;

  /// Set while a moderator has it taken down.
  final Takedown? takedown;

  bool get hidden => takedown != null;

  int get shabashCount => baseShabash + shabash.length;

  Post copyWith({
    String? text,
    Set<String>? shabash,
    List<Comment>? comments,
    BuddyPlan? buddy,
    Map<String, String>? reports,
    Takedown? Function()? takedown,
  }) => Post(
    id: id,
    kind: kind,
    authorId: authorId,
    trekId: trekId,
    text: text ?? this.text,
    at: at,
    shabash: shabash ?? this.shabash,
    baseShabash: baseShabash,
    comments: comments ?? this.comments,
    scene: scene,
    photo: photo,
    buddy: buddy ?? this.buddy,
    reports: reports ?? this.reports,
    takedown: takedown == null ? this.takedown : takedown(),
  );

  Json toJson() => {
    'id': id,
    'kind': kind.name,
    'authorId': authorId,
    'trekId': trekId,
    'text': text,
    'at': writeInstant(at),
    'shabash': [...shabash],
    'baseShabash': baseShabash,
    'comments': [for (final comment in comments) comment.toJson()],
    'scene': scene?.toJson(),
    'photo': photo,
    'buddy': buddy?.toJson(),
    'reports': reports,
    'takedown': takedown?.toJson(),
  };

  factory Post.fromJson(Json j) => Post(
    id: j.text('id'),
    kind: enumNamed(PostKind.values, j['kind'], PostKind.story),
    authorId: j.text('authorId'),
    trekId: j.textOrNull('trekId'),
    text: j.text('text'),
    at: j.instant('at'),
    shabash: j.texts('shabash').toSet(),
    baseShabash: j.whole('baseShabash'),
    comments: j.objects('comments', Comment.fromJson),
    scene: switch (j.object('scene')) {
      final scene? => SceneSpec.fromJson(scene),
      null => null,
    },
    photo: j.textOrNull('photo'),
    buddy: switch (j.object('buddy')) {
      final plan? => BuddyPlan.fromJson(plan),
      null => null,
    },
    reports: {
      for (final MapEntry(:key, :value) in (j.object('reports') ?? const {}).entries)
        if (value is String) key: value,
    },
    takedown: switch (j.object('takedown')) {
      final takedown? => Takedown.fromJson(takedown),
      // All there used to be was whether it was.
      null => j.flag('hidden') ? const Takedown() : null,
    },
  );
}

enum TrailCondition {
  clear('Clear'),
  snow('Snow'),
  ice('Ice'),
  mud('Mud'),
  landslide('Landslide'),
  highWater('High water'),
  closed('Closed');

  const TrailCondition(this.label);

  final String label;
}

/// What the path is like right now, from someone who is on it.
class TrailReport {
  const TrailReport({
    required this.id,
    required this.trekId,
    required this.authorId,
    required this.condition,
    required this.text,
    required this.at,
    this.confirmedBy = const {},
    this.verified = false,
    this.isSample = false,
  });

  final String id;
  final String trekId;
  final String authorId;
  final TrailCondition condition;
  final String text;
  final DateTime at;

  /// Ids of others who saw the same.
  final Set<String> confirmedBy;

  /// Written or confirmed by a trek leader.
  final bool verified;

  /// Made up for the demo. Nobody was there, so nobody can vouch for it.
  final bool isSample;

  TrailReport copyWith({Set<String>? confirmedBy, bool? verified}) => TrailReport(
    id: id,
    trekId: trekId,
    authorId: authorId,
    condition: condition,
    text: text,
    at: at,
    confirmedBy: confirmedBy ?? this.confirmedBy,
    verified: verified ?? this.verified,
    isSample: isSample,
  );

  Json toJson() => {
    'id': id,
    'trekId': trekId,
    'authorId': authorId,
    'condition': condition.name,
    'text': text,
    'at': writeInstant(at),
    'confirmedBy': [...confirmedBy],
    'verified': verified,
    if (isSample) 'isSample': true,
  };

  factory TrailReport.fromJson(Json j) => TrailReport(
    id: j.text('id'),
    trekId: j.text('trekId'),
    authorId: j.text('authorId'),
    // Never read a hazard we do not recognise as a clear path.
    condition: enumNamed(TrailCondition.values, j['condition'], TrailCondition.closed),
    text: j.text('text'),
    at: j.instant('at'),
    confirmedBy: j.texts('confirmedBy').toSet(),
    verified: j.flag('verified'),
    isSample: j.flag('isSample'),
  );
}

class Review {
  const Review({
    required this.id,
    required this.trekId,
    required this.authorId,
    required this.rating,
    required this.text,
    required this.at,
    this.isSample = false,
  });

  final String id;
  final String trekId;
  final String authorId;

  /// 1 to 5.
  final int rating;
  final String text;
  final DateTime at;

  /// Made up for the demo.
  final bool isSample;

  Json toJson() => {
    'id': id,
    'trekId': trekId,
    'authorId': authorId,
    'rating': rating,
    'text': text,
    'at': writeInstant(at),
    if (isSample) 'isSample': true,
  };

  factory Review.fromJson(Json j) => Review(
    id: j.text('id'),
    trekId: j.text('trekId'),
    authorId: j.text('authorId'),
    rating: j.whole('rating', 3).clamp(1, 5),
    text: j.text('text'),
    at: j.instant('at'),
    isSample: j.flag('isSample'),
  );
}

/// A line in a batch's group chat.
class RoomMessage {
  const RoomMessage({
    required this.id,
    required this.batchId,
    required this.authorId,
    required this.text,
    required this.at,
    this.pinned = false,
    this.briefing,
  });

  final String id;
  final String batchId;
  final String authorId;
  final String text;
  final DateTime at;
  final bool pinned;

  /// The day and the times it was written for, when it is the briefing of a
  /// day. The words are the leader's own and need not say them.
  final Briefing? briefing;

  RoomMessage copyWith({bool? pinned}) => RoomMessage(
    id: id,
    batchId: batchId,
    authorId: authorId,
    text: text,
    at: at,
    pinned: pinned ?? this.pinned,
    briefing: briefing,
  );

  Json toJson() => {
    'id': id,
    'batchId': batchId,
    'authorId': authorId,
    'text': text,
    'at': writeInstant(at),
    'pinned': pinned,
    'briefing': briefing?.toJson(),
  };

  factory RoomMessage.fromJson(Json j) => RoomMessage(
    id: j.text('id'),
    batchId: j.text('batchId'),
    authorId: j.text('authorId'),
    text: j.text('text'),
    at: j.instant('at'),
    pinned: j.flag('pinned'),
    briefing: switch (j.object('briefing')) {
      final told? => Briefing.fromJson(told),
      null => null,
    },
  );
}

/// What a leader has told the group about one day of their trek.
class Briefing {
  const Briefing({required this.day, required this.start, this.turnBy});

  /// Counted from 1.
  final int day;
  final DateTime start;

  /// Turn round by then, short of the day's goal. Null when it has none.
  final DateTime? turnBy;

  Json toJson() => {
    'day': day,
    'start': writeInstant(start),
    if (turnBy case final by?) 'turnBy': writeInstant(by),
  };

  factory Briefing.fromJson(Json j) => Briefing(
    day: j.whole('day'),
    start: j.instant('start'),
    turnBy: j['turnBy'] == null ? null : j.instant('turnBy'),
  );
}
