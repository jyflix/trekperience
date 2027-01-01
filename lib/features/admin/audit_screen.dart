import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/person.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/search_field.dart';
import '../../core/util/format.dart';
import '../../data/store/audit.dart';
import '../../data/store/clock.dart';
import '../../domain/domain.dart';
import 'marked_text.dart';
import 'mini_stone.dart';
import 'record_filter.dart';
import 'role_words.dart';

/// Who did what, and when. Looking for a word runs a marker over it.
class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({super.key});

  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<AuditScreen> {
  final _text = TextEditingController();
  var _filter = const RecordFilter();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _look(RecordFilter filter) => setState(() => _filter = filter);

  void _everything() {
    _text.clear();
    _look(const RecordFilter());
  }

  Future<void> _pickPerson(List<AuditEntry> record) async {
    final id = await showTrailSheet<String>(
      context,
      title: 'Choose a person',
      builder: (context) => Column(
        children: [
          for (final actor in actorsIn(record))
            TrailRow(
              leading: PersonAvatar(actor.id),
              title: actor.name,
              detail: '${actor.role.label}, ${Format.plural(actor.lines, 'line')}',
              onTap: () => Navigator.pop(context, actor.id),
            ),
        ],
      ),
    );
    if (id != null && mounted) _look(_filter.withActor(id));
  }

  @override
  Widget build(BuildContext context) {
    final record = ref.watch(auditProvider);
    final today = ref.watch(todayProvider);
    final found = _filter.find(record);
    final roles = {for (final entry in record) entry.actorRole};
    final person = record.where((entry) => entry.actorId == _filter.actorId).firstOrNull;
    return TrailPage(
      title: 'Record',
      lede: 'Who changed what, and when. Lines are added here and never edited.',
      children: [
        if (record.isEmpty)
          const EmptyState(
            title: 'Nothing written down yet',
            message:
                'Decisions, role changes, closures and messages are noted here as they happen.',
          )
        else ...[
          SearchField(
            controller: _text,
            hint: 'A name, a trek, a word',
            shortHint: 'Any word',
            onChanged: (text) => _look(_filter.withText(text)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (roles.length > 1)
                for (final role in Role.values)
                  if (roles.contains(role))
                    PickChip(
                      label: role.plural,
                      picked: _filter.role == role,
                      onTap: () => _look(_filter.withRole(_filter.role == role ? null : role)),
                    ),
              PickChip(
                label: person?.actorName ?? 'Anyone',
                icon: person == null ? Icons.person_search_outlined : Icons.close_rounded,
                picked: person != null,
                onTap: () => person == null ? _pickPerson(record) : _look(_filter.withActor(null)),
              ),
            ],
          ),
          if (!_filter.isEmpty && found.isNotEmpty) ...[
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: Text(
                '${Format.count(found.length)} of ${Format.plural(record.length, 'line')}',
                style: Type.smallStrong.soft(context),
              ),
            ),
          ],
        ],
        if (record.isNotEmpty && found.isEmpty)
          EmptyState(
            title: 'No such line',
            message: 'The record keeps the last 500 changes. Try one word, or only a name.',
            action: 'Show everything',
            onAction: _everything,
          ),
        for (final (i, entry) in found.indexed) ...[
          if (i == 0 || !found[i - 1].at.isSameDay(entry.at))
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 22 : 16, bottom: 4),
              child: Semantics(
                header: true,
                child: Text(dayName(entry.at, today), style: Type.heading.ink(context)),
              ),
            ),
          _Line(
            entry,
            key: ValueKey(entry.id),
            find: _filter.text,
            order: i,
            first: i == 0 || !found[i - 1].at.isSameDay(entry.at),
            last: i == found.length - 1 || !found[i + 1].at.isSameDay(entry.at),
          ),
        ],
      ],
    );
  }
}

/// One thing somebody did, with the time in the margin and a stone in their
/// colour on the thread of the day. Opens the person.
class _Line extends StatelessWidget {
  const _Line(
    this.entry, {
    required this.find,
    required this.order,
    required this.first,
    required this.last,
    super.key,
  });

  final AuditEntry entry;
  final String find;
  final int order;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () => context.push(Routes.person(entry.actorId)),
    depth: .012,
    label:
        '${Format.time(entry.at)}, ${entry.text}, by ${entry.actorName}, ${entry.actorRole.label}',
    child: CustomPaint(
      painter: _Thread(
        color: context.palette.line,
        x: _time(context) + 9,
        first: first,
        last: last,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_hasMargin(context))
                SizedBox(
                  width: _time(context),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      Format.time(entry.at),
                      style: Type.figure(14, weight: 520).soft(context),
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: MiniStone(cap: entry.actorRole.cap, size: const Size(17, 22)),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MarkedText(
                      entry.text,
                      find: find,
                      order: order,
                      style: Type.body.copyWith(height: 1.3).ink(context),
                    ),
                    const SizedBox(height: 1),
                    MarkedText(
                      _hasMargin(context)
                          ? entry.actorName
                          : '${entry.actorName}, ${Format.time(entry.at)}',
                      find: find,
                      order: order,
                      style: Type.small.soft(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// Large letters need the width for the words, and the time moves under them.
  static bool _hasMargin(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) < 1.3;

  /// Wide enough for "12:45 pm".
  static double _time(BuildContext context) =>
      _hasMargin(context) ? MediaQuery.textScalerOf(context).scale(56) + 4 : 0;
}

/// The thread the stones of one day hang on.
class _Thread extends CustomPainter {
  const _Thread({required this.color, required this.x, required this.first, required this.last});

  final Color color;
  final double x;
  final bool first;
  final bool last;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawLine(
    Offset(x, first ? 14 : 0),
    Offset(x, last ? 14 : size.height),
    Paint()
      ..strokeWidth = 2
      ..color = color,
  );

  @override
  bool shouldRepaint(_Thread old) =>
      old.color != color || old.x != x || old.first != first || old.last != last;
}
