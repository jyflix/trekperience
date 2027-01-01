import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../data/catalog/safety_data.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'paper_parts.dart';
import 'role_words.dart';

/// Somebody asks to lead treks or to list them: who they are, what they hold,
/// what they have done here, and what a yes would open.
class ApplicationPaper extends ConsumerWidget {
  const ApplicationPaper(this.approval, {required this.scroll, super.key});

  final Approval approval;
  final ScrollController scroll;

  Role get _asked => approval.kind == ApprovalKind.leaderRole ? Role.leader : Role.organiser;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userByIdProvider(approval.userId));
    if (user == null) {
      return PaperBody(
        approval: approval,
        scroll: scroll,
        children: [Text('This person is no longer here.', style: Type.title.ink(context))],
      );
    }
    // Once the yes has gone through they already have the role, and the list of
    // what it opens would be empty.
    final before = user.role == _asked ? Role.member : user.role;
    final change = roleChange(before, _asked);
    return PaperBody(
      approval: approval,
      scroll: scroll,
      children: [
        _Applicant(user: user, asked: _asked, company: approval.company),
        if (approval.note.isNotEmpty) ...[const SizedBox(height: 18), PaperNote(approval.note)],
        PaperHeading(_asked == Role.leader ? 'Certificates' : 'Papers'),
        if (approval.documents.isEmpty)
          PaperPoint(
            'None given',
            detail: 'Ask for them before you decide.',
            icon: Icons.error_outline_rounded,
            color: context.palette.warn,
          )
        else ...[
          for (final document in approval.documents)
            PaperPoint(document, detail: _about(document), icon: Icons.description_outlined),
          Text(
            'These are the names they gave. The app holds no copies, so ask to see the papers.',
            style: Type.small.soft(context),
          ),
        ],
        const PaperHeading('In the app so far'),
        PaperHistory(user.id),
        PaperHeading('As ${_asked.withArticle} they could'),
        for (final gain in change.gains)
          PaperPoint(gain, icon: Icons.add_rounded, color: context.palette.good),
        for (final loss in change.losses)
          PaperPoint('$loss: no longer', icon: Icons.remove_rounded, color: context.palette.danger),
      ],
    );
  }

  /// What a course is worth, when the safety lessons know it.
  static String? _about(String document) {
    for (final course in Safety.certifications) {
      if (document.contains('(${course.short})')) return course.about;
    }
    return null;
  }
}

class _Applicant extends StatelessWidget {
  const _Applicant({required this.user, required this.asked, required this.company});

  final AppUser user;
  final Role asked;
  final String? company;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth > MediaQuery.textScalerOf(context).scale(240);
      return Row(
        children: [
          // The cap is repainted the moment the store has given them the role.
          RoadStone(
            cap: user.role.cap,
            width: wide ? 84 : 58,
            child: Text(user.initials, style: Type.figure(30).tint(StonePaint.ink)),
          ),
          SizedBox(width: wide ? 18 : 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: SnugText(
                    user.name,
                    style: Type.title.copyWith(color: context.palette.ink, fontSize: 23),
                    lines: 3,
                  ),
                ),
                const SizedBox(height: 5),
                Text('wants to be ${asked.withArticle}', style: Type.bodyStrong.ink(context)),
                const SizedBox(height: 5),
                Text(
                  [
                    ?company,
                    if (user.city.isNotEmpty) user.city,
                    'here since ${Format.monthShort(user.joined.month)} ${user.joined.year}',
                  ].join(', '),
                  style: Type.small.soft(context),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
