import 'package:material_ui/material_ui.dart';

import '../../common/person.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../domain/domain.dart';
import 'notice_sun.dart';

extension NoticeWords on NoticeKind {
  String get plural => switch (this) {
    NoticeKind.booking => 'Trips',
    NoticeKind.batch => 'Batches',
    NoticeKind.safety => 'Safety',
    NoticeKind.community => 'Campfire',
    NoticeKind.role => 'Roles',
    NoticeKind.tip => 'Tips',
  };

  IconData get icon => switch (this) {
    NoticeKind.booking => Icons.confirmation_number_outlined,
    NoticeKind.batch => Icons.groups_outlined,
    NoticeKind.safety => Icons.health_and_safety_outlined,
    NoticeKind.community => Icons.local_fire_department_outlined,
    NoticeKind.role => Icons.assignment_ind_outlined,
    NoticeKind.tip => Icons.lightbulb_outline_rounded,
  };
}

enum NoticeTone {
  plain,

  /// Something somebody counted on will not happen: see [Notice.isSetback].
  setback,

  /// Somebody is in trouble.
  danger,
}

/// What a notice shows before a word of it is read.
@immutable
class NoticeLook {
  const NoticeLook({required this.icon, this.tone = NoticeTone.plain, this.personId});

  /// [incident] and [post] are what [notice] leads to, as far as it does.
  factory NoticeLook.of(Notice notice, {Incident? incident, Post? post}) => NoticeLook(
    icon: incident?.kind == IncidentKind.sos ? Icons.sos_rounded : notice.kind.icon,
    tone: switch (notice.kind) {
      _ when incident != null => incident.isOpen ? NoticeTone.danger : NoticeTone.plain,
      NoticeKind.safety => NoticeTone.setback,
      _ when notice.isSetback ?? _isOff.hasMatch(notice.title) => NoticeTone.setback,
      _ => NoticeTone.plain,
    },
    // The words of a reply are the notice, so they say who wrote it.
    personId: post?.comments.where((reply) => reply.text == notice.body).lastOrNull?.authorId,
  );

  /// For notices saved before they said so themselves: the words the store used
  /// when something did not take place.
  static final _isOff = RegExp('cancelled|called off|closed|not coming|no longer');

  final IconData icon;
  final NoticeTone tone;

  /// Whose face stands in place of the icon.
  final String? personId;
}

/// What a notice is about, as large as a thumb, with a small sun on it for as
/// long as it is new.
class NoticeTile extends StatelessWidget {
  const NoticeTile({required this.look, required this.isNew, required this.wait, super.key});

  final NoticeLook look;
  final bool isNew;

  /// Before the sun starts to set.
  final Duration wait;

  static const double size = 44;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final (wash, ink) = switch (look.tone) {
      NoticeTone.plain => (c.sunken, isNew ? c.ink : c.inkSoft),
      NoticeTone.setback => (c.warnWash, c.warn),
      NoticeTone.danger => (c.dangerWash, c.danger),
    };
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: look.personId == null
                ? DecoratedBox(
                    decoration: ShapeDecoration(
                      color: wash,
                      shape: const StoneBorder(foot: 8, rise: 18),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(look.icon, size: 23, color: ink),
                    ),
                  )
                : PersonAvatar(look.personId!),
          ),
          Positioned(
            top: -3,
            right: -3,
            child: NoticeSun(up: isNew, wait: wait),
          ),
        ],
      ),
    );
  }
}
