import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../common/open_route.dart';
import '../../common/outside.dart';
import '../../common/units.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/scene_header.dart';
import '../../core/util/format.dart';
import '../../data/store/journal.dart';
import '../../data/store/photo_errand.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'entry_links.dart';
import 'entry_way.dart';
import 'photo_album.dart';
import 'photo_line.dart';
import 'photo_viewer.dart';
import 'ruled_notes.dart';
import 'spotted_chips.dart';
import 'take_out.dart';

/// One trek in the journal: the morning it began, the photos on their line, and
/// whatever there is to remember about it.
class JournalEntryScreen extends ConsumerStatefulWidget {
  const JournalEntryScreen({required this.logId, super.key});

  final String logId;

  @override
  ConsumerState<JournalEntryScreen> createState() => _JournalEntryScreenState();
}

class _JournalEntryScreenState extends ConsumerState<JournalEntryScreen> {
  /// Taken out of the journal a moment ago. The page still shows it while it
  /// closes.
  TrekLog? _gone;

  void _edit(TrekLog Function(TrekLog log) edit) =>
      attemptDo(context, () => ref.read(journalProvider.notifier).update(widget.logId, edit));

  /// The gallery takes its time to open, and opens only once.
  bool _isChoosing = false;

  Future<void> _addPhotos() async {
    if (_isChoosing) return;
    _isChoosing = true;
    final journal = ref.read(journalProvider.notifier), above = aboveThePages(context);
    // The phone may end the app while the gallery is open.
    final errands = ref.read(photoErrandProvider.notifier)..leave(logId: widget.logId);
    final chosen = await ref.read(photoAlbumProvider).choose();
    _isChoosing = false;
    errands.done();
    if (!above.mounted) return;
    if (chosen == null) {
      showToast(
        above,
        'Your photos would not open. Check in the phone’s settings that Trekperience may see them.',
        icon: Icons.photo_library_outlined,
      );
    } else if (chosen.isNotEmpty) {
      // The phone needs a while to hand over ten of them. Whoever has left the
      // page by then has chosen them all the same.
      attemptDo(
        above,
        () => journal.update(
          widget.logId,
          (log) => log.copyWith(photos: {...log.photos, ...chosen}.toList()),
        ),
      );
    }
  }

  Future<void> _openPhoto(TrekLog log, int at, {required bool canWrite}) async {
    final removed = await openPhotos(context, log.photos, at, canRemove: canWrite);
    if (removed == null || !mounted) return;
    final place = log.photos.indexOf(removed);
    _edit(
      (log) => log.copyWith(
        photos: [
          for (final photo in log.photos)
            if (photo != removed) photo,
        ],
      ),
    );
    showToast(
      context,
      'Photo taken off the line.',
      action: 'Undo',
      onAction: undoing(context, (store) {
        store.read(journalProvider.notifier).update(log.id, (log) {
          final photos = [...log.photos];
          photos.insert(place.clamp(0, photos.length), removed);
          return log.copyWith(photos: photos);
        });
      }),
    );
  }

  void _remove(TrekLog log, String name) {
    setState(() => _gone = log);
    if (!takeOut(context, ref, log, name)) {
      setState(() => _gone = null);
      return;
    }
    context.canPop() ? context.pop() : context.go(Routes.you);
  }

  void _share(TrekLog log, String name) {
    final reached = ref.read(heightWordsProvider)(log.maxAltitudeM);
    unawaited(
      Outside.share(
        context,
        [
          // Nobody outside the app can see that it was played on the sofa.
          '$name, ${Format.date(log.startedAt)}${log.simulated ? ', a simulated walk' : ''}.',
          if (log.finished)
            '${Format.km(log.distanceKm)} on foot, up to $reached.'
          else
            'Turned back at $reached, after ${Format.km(log.distanceKm)} on foot.',
        ].join('\n'),
        subject: name,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final log =
        _gone ??
        ref.watch(
          myLogsProvider.select((logs) => logs.where((log) => log.id == widget.logId).firstOrNull),
        );
    if (log == null) return const _NotHere();
    final trek = ref.watch(trekByIdProvider(log.trekId));
    final canWrite = !(ref.watch(currentUserProvider)?.suspended ?? true);
    final name = trek?.name ?? 'A trek that is gone';
    final started = log.startedAt;
    final expedition = ref.watch(passportProvider).expeditionOf(log.id);
    final isPart = expedition != null && !expedition.isDone;
    return TabPage(
      header: SceneHeader(
        scene: trek?.scene ?? EmptyState.quiet,
        title: name,
        kicker: trek == null ? null : Text(trek.devanagari, style: Type.hindi(16)),
        detail: Format.date(started),
        height: 292,
        hour: started.hour + started.minute / 60,
        trekker: log.finished ? 1 : .55,
        actions: [
          if (!log.simulated)
            RoundAction(
              icon: Icons.ios_share_rounded,
              label: 'Share',
              onScene: true,
              onPressed: () => _share(log, name),
            ),
        ],
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.only(top: 10),
          sliver: SliverList.list(
            children: [
              if (!log.finished || log.simulated || isPart) _inset(_HowItEnded(log, trek)),
              _inset(EntryFigures(log: log)),
              _inset(
                SectionTitle(
                  'Photos',
                  action: canWrite && log.photos.isNotEmpty ? 'Add' : null,
                  onAction: _addPhotos,
                ),
              ),
              PhotoLine(
                photos: log.photos,
                onOpen: (at) => _openPhoto(log, at, canWrite: canWrite),
                onAdd: canWrite ? _addPhotos : null,
              ),
              _inset(const SectionTitle('Notes', padding: EdgeInsets.only(top: 18, bottom: 4))),
              _inset(
                RuledNotes(
                  text: log.notes,
                  onChanged: canWrite ? (text) => _edit((log) => log.copyWith(notes: text)) : null,
                ),
              ),
              if (trek != null) _inset(EntryWay(log: log, trek: trek)),
              if (trek != null)
                _inset(
                  SpottedChips(
                    trek: trek,
                    spotted: log.spotted,
                    onToggle: canWrite
                        ? (what) => _edit(
                            (log) => log.copyWith(
                              spotted: log.spotted.contains(what)
                                  ? log.spotted.difference({what})
                                  : {...log.spotted, what},
                            ),
                          )
                        : null,
                  ),
                ),
              _inset(EntryLinks(log: log, trek: trek)),
              if (canWrite)
                Center(
                  child: Padding(
                    padding: Space.pageOf(context).copyWith(top: 26),
                    child: QuietButton(
                      label: 'Take it out of the journal',
                      icon: Icons.delete_outline_rounded,
                      danger: true,
                      onPressed: () => _remove(log, name),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _inset(Widget child) => Padding(padding: Space.pageOf(context), child: child);
}

/// Said without blame: turning back is a decision, and it counts.
class _HowItEnded extends ConsumerWidget {
  const _HowItEnded(this.log, this.trek);

  final TrekLog log;
  final Trek? trek;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          log.simulated
              ? Icons.weekend_outlined
              : log.finished
              ? Icons.hiking_rounded
              : Icons.u_turn_left_rounded,
          color: context.palette.inkSoft,
          size: 24,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            log.simulated
                ? 'Played on the sofa. You can keep it and replay it, but it does not count as '
                      'walked.'
                : log.finished
                ? 'A part of the trek. It counts, and the stamp comes once you have walked to '
                      '${trek?.high.name ?? 'the top'}.'
                : 'You turned back at ${ref.altitude(log.maxAltitudeM)}. What you walked and '
                      'climbed still counts, and the trek will be there next time.',
            style: Type.body.ink(context),
          ),
        ),
      ],
    ),
  );
}

/// An old notice can lead to an entry that was taken out since.
class _NotHere extends StatelessWidget {
  const _NotHere();

  @override
  Widget build(BuildContext context) => TrailPage(
    title: 'Journal',
    children: [
      EmptyState(
        title: 'This one is not here',
        message: 'It was taken out of the journal, or it belongs to another account.',
        action: 'Open the journal',
        onAction: () => context.pushReplacement(Routes.journal),
      ),
    ],
  );
}
