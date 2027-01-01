import 'package:material_ui/material_ui.dart';

import '../../core/scenery/scene_spec.dart';
import '../../data/store/posts.dart';
import '../../domain/domain.dart';
import '../../domain/json.dart';

/// Where the picture of a story comes from.
enum Picture { painted, photo, none }

/// Something for the campfire that has not been shared yet. The words and the
/// hour live apart from it, in the field and the sky they are changed with.
@immutable
class Draft {
  const Draft({
    required this.plan,
    this.kind = PostKind.story,
    this.trek,
    this.picture = Picture.painted,
    this.photo,
    this.air = Air.clear,
  });

  final PostKind kind;
  final Trek? trek;
  final Picture picture;

  /// Path of a photo on this phone. Stays when they go back to painting, in
  /// case they change their mind again.
  final String? photo;

  /// The weather in the painted scene.
  final Air air;

  /// Only shared with [PostKind.buddy].
  final BuddyPlan plan;

  bool get hasPhoto => kind == PostKind.story && picture == Picture.photo && photo != null;

  bool get hasScene => kind == PostKind.story && picture == Picture.painted && trek != null;

  Draft copyWith({
    PostKind? kind,
    Trek? trek,
    Picture? picture,
    String? photo,
    Air? air,
    BuddyPlan? plan,
  }) => Draft(
    kind: kind ?? this.kind,
    trek: trek ?? this.trek,
    picture: picture ?? this.picture,
    photo: photo ?? this.photo,
    air: air ?? this.air,
    plan: plan ?? this.plan,
  );

  /// What of it can be written down, to be taken up again after a restart.
  Json toJson() => {
    'kind': kind.name,
    'trekId': trek?.id,
    'picture': picture.name,
    'photo': photo,
    'air': air.name,
    'plan': plan.toJson(),
  };

  static Draft fromJson(Json j, {required Trek? Function(String id) trekOf}) => Draft(
    kind: enumNamed(PostKind.values, j['kind'], PostKind.story),
    trek: switch (j.textOrNull('trekId')) {
      final id? => trekOf(id),
      null => null,
    },
    picture: enumNamed(Picture.values, j['picture'], Picture.painted),
    photo: j.textOrNull('photo'),
    air: enumNamed(Air.values, j['air'], Air.clear),
    plan: BuddyPlan.fromJson(j.object('plan') ?? const {}),
  );

  /// Leaves out whatever belongs to another kind of post.
  Post shareWith(PostsNotifier posts, {required String words, required double hour}) => posts.add(
    kind: kind,
    text: words,
    trekId: trek?.id,
    scene: hasScene ? trek!.scene.copyWith(air: air, hour: hour) : null,
    photo: hasPhoto ? photo : null,
    buddy: kind == PostKind.buddy ? plan : null,
  );
}

extension Changed on BuddyPlan {
  BuddyPlan but({String? fromCity, DateTime? date, int? seats, String? mode}) => BuddyPlan(
    fromCity: fromCity ?? this.fromCity,
    date: date ?? this.date,
    seats: seats ?? this.seats,
    mode: mode ?? this.mode,
  );
}

/// The Saturday after [today], when most people set off.
DateTime nextSaturday(DateTime today) =>
    today.dateOnly.plusDays((DateTime.saturday - today.weekday - 1) % 7 + 1);
