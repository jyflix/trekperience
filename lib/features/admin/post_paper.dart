import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/person.dart';
import '../../core/motion/pressable.dart';
import '../../core/scenery/diorama.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';

/// A campfire post as its readers see it, for somebody who has to judge it.
/// Opens the whole conversation.
class PostPaper extends ConsumerWidget {
  const PostPaper(this.post, {super.key});

  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.palette;
    final author = ref.watch(userByIdProvider(post.authorId));
    final trek = post.trekId == null ? null : ref.watch(trekByIdProvider(post.trekId!));
    return Pressable(
      onTap: () => context.push(Routes.post(post.id)),
      depth: .012,
      focusRadius: Corners.cardAll,
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.surface, borderRadius: Corners.cardAll),
        child: ClipRRect(
          borderRadius: Corners.cardAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (post.scene case final scene?)
                AspectRatio(aspectRatio: 1.8, child: Diorama(scene: scene, alive: false))
              else if (post.photo case final path?)
                AspectRatio(aspectRatio: 1.8, child: _Photo(path)),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        PersonAvatar(post.authorId, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                author?.name ?? 'Someone who has left',
                                style: Type.bodyStrong.copyWith(color: c.ink, height: 1.2),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  post.kind.label,
                                  ?trek?.name,
                                  Format.ago(post.at, ref.watch(clockProvider)()),
                                ].join(', '),
                                style: Type.small.soft(context),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                    Text(
                      post.text,
                      style: post.kind == PostKind.question
                          ? Type.title.copyWith(height: 1.25).ink(context)
                          : Type.body.copyWith(fontSize: 17).ink(context),
                    ),
                    if (post.buddy case final plan?) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${plan.mode} from ${plan.fromCity} on ${Format.day(plan.date)}, '
                        '${Format.plural(plan.seatsLeft, 'seat')} left',
                        style: Type.smallStrong.ink(context),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      '${Format.count(post.shabashCount)} shabash, '
                      '${Format.plural(post.comments.length, 'comment')}',
                      style: Type.small.soft(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A picture on this phone, which somebody may have deleted since.
class _Photo extends StatelessWidget {
  const _Photo(this.path);

  final String path;

  @override
  Widget build(BuildContext context) => Image(
    image: ResizeImage(
      // A browser hands out addresses instead of files.
      kIsWeb ? NetworkImage(path) : FileImage(File(path)) as ImageProvider,
      width: 1200,
      policy: ResizeImagePolicy.fit,
    ),
    fit: BoxFit.cover,
    semanticLabel: 'Photo',
    errorBuilder: (context, _, _) => ColoredBox(
      color: context.palette.sunken,
      child: Center(
        child: Text('This photo is no longer on the phone.', style: Type.small.soft(context)),
      ),
    ),
  );
}
