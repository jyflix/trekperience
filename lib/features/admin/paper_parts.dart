import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/snug_text.dart';
import '../../core/util/format.dart';
import '../../domain/domain.dart';
import 'person_record.dart';

/// The running order of a paper: what it is and since when on the first line,
/// then whatever it has to say. It scrolls by itself, so that the pile stays
/// where it is.
class PaperBody extends StatelessWidget {
  const PaperBody({
    required this.approval,
    required this.scroll,
    required this.children,
    super.key,
  });

  final Approval approval;
  final ScrollController scroll;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    controller: scroll,
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        runSpacing: 2,
        children: [
          Text(approval.kind.label, style: Type.smallStrong.ink(context)),
          Text('Sent ${Format.day(approval.submittedAt)}', style: Type.small.soft(context)),
        ],
      ),
      const SizedBox(height: 14),
      ...children,
    ],
  );
}

/// A heading inside a paper, over a ruled line as on a printed form.
class PaperHeading extends StatelessWidget {
  const PaperHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(text, style: Type.smallStrong.ink(context))),
        const SizedBox(height: 7),
        Container(height: 1.2, color: context.palette.line),
      ],
    ),
  );
}

/// One point of a list on a paper.
class PaperPoint extends StatelessWidget {
  const PaperPoint(this.text, {this.detail, required this.icon, this.color, super.key});

  final String text;
  final String? detail;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 11),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 19, color: color ?? context.palette.inkSoft),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SnugText(
                text,
                lines: null,
                style: Type.body.copyWith(color: context.palette.ink, height: 1.3),
              ),
              if (detail case final detail?) ...[
                const SizedBox(height: 2),
                Text(detail, style: Type.small.soft(context)),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// What somebody wrote, in their own words.
class PaperNote extends StatelessWidget {
  const PaperNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text('“$text”', style: Type.body.copyWith(color: context.palette.ink, height: 1.45));
}

/// What the person behind a paper has done so far, and the way to all of it.
class PaperHistory extends ConsumerWidget {
  const PaperHistory(this.userId, {super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(personRecordProvider(userId));
    final figures = [
      (record.walked.length, record.walked.length == 1 ? 'trek walked' : 'treks walked'),
      if (record.led.isNotEmpty)
        (record.led.length, record.led.length == 1 ? 'batch led' : 'batches led'),
      (record.posts, record.posts == 1 ? 'post' : 'posts'),
      (record.incidents, record.incidents == 1 ? 'incident' : 'incidents'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 28,
          runSpacing: 14,
          children: [
            for (final (count, label) in figures) Figure(value: '$count', label: label, size: 26),
          ],
        ),
        if (record.takenDown > 0) ...[
          const SizedBox(height: 10),
          PaperPoint(
            '${Format.plural(record.takenDown, 'post')} taken down',
            icon: Icons.visibility_off_outlined,
            color: context.palette.warn,
          ),
        ],
        const SizedBox(height: 4),
        TrailRow(
          title: 'Open their page',
          icon: Icons.person_outline_rounded,
          onTap: () => context.push(Routes.person(userId)),
        ),
      ],
    );
  }
}
