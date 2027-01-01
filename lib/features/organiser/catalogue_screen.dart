import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/choice_sheet.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/studio_draft.dart';
import '../../data/store/treks.dart';
import '../../domain/domain.dart';
import 'catalogue_entries.dart';
import 'catalogue_facts.dart';
import 'catalogue_rail.dart';

/// The organiser's own treks: those they listed and those they run.
class CatalogueScreen extends ConsumerStatefulWidget {
  const CatalogueScreen({super.key});

  @override
  ConsumerState<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends ConsumerState<CatalogueScreen> {
  final _pages = PageController(viewportFraction: CatalogueRail.fraction);

  /// The trek in the middle. Null stands for the stone at the end.
  String? _trekId;
  bool _touched = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// A trek that is paused or sent back moves along the rail. Whoever was
  /// looking at it goes with it.
  void _follow(List<CatalogueEntry> entries, int at) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pages.hasClients || !_pages.position.haveDimensions) return;
      if (_pages.position.isScrollingNotifier.value || (_pages.page ?? 0).round() == at) return;
      _pages.jumpToPage(at);
    });
  }

  /// There is room for one draft, and nobody loses a page of work to a plus.
  void _askForNew(String draftName) => showChoices(
    context,
    title: 'Start another trek?',
    choices: [
      SheetChoice(
        icon: Icons.edit_outlined,
        title: 'Go on with $draftName',
        detail: 'It has not been sent yet.',
        then: () => context.push(Routes.studio),
      ),
      SheetChoice(
        icon: Icons.delete_outline_rounded,
        title: 'Start a new one',
        detail: 'It takes the place of $draftName, which is then gone.',
        danger: true,
        then: () {
          ref.read(studioDraftProvider.notifier).clear();
          context.push(Routes.studio);
        },
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(catalogueProvider);
    final draft = ref.watch(waitingDraftProvider);
    final draftName = draft?.calledSoFar;
    void write() {
      ref.read(studioDraftProvider.notifier).makeRoom();
      context.push(Routes.studio);
    }

    void writeNew() => draftName == null ? write() : _askForNew(draftName);

    if (entries.isEmpty) return _Empty(draftName: draftName, onWrite: write);

    var at = _trekId == null && _touched
        ? entries.length
        : entries.indexWhere((entry) => entry.trek.id == _trekId);
    if (at < 0) at = 0;
    ref.listen(catalogueProvider, (_, next) {
      final to = next.indexWhere((entry) => entry.trek.id == _trekId);
      if (to >= 0) _follow(next, to);
    });
    final entry = at < entries.length ? entries[at] : null;

    return TabPage(
      title: 'Your treks',
      lede: '${Format.plural(entries.length, 'trek', 'treks')}, as members see them.',
      actions: [
        RoundAction(icon: Icons.add_rounded, label: 'List a new trek', onPressed: writeNew),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: Ascend(
            child: CatalogueRail(
              entries: entries,
              pages: _pages,
              at: at,
              draftName: draftName,
              onNew: write,
              onPage: (page) => setState(() {
                _touched = true;
                _trekId = page < entries.length ? entries[page].trek.id : null;
              }),
            ),
          ),
        ),
        SliverPadding(
          padding: Space.pageOf(context).copyWith(top: 20),
          sliver: SliverToBoxAdapter(
            child: Ascend(
              order: 1,
              child: entry == null
                  ? _NewTrek(draftName: draftName, onWrite: write)
                  : CatalogueFacts(entry),
            ),
          ),
        ),
      ],
      children: [if (draft != null) _Waiting(draft, onTap: write)],
    );
  }
}

/// What was left halfway, so that nobody has to remember it.
class _Waiting extends ConsumerWidget {
  const _Waiting(this.draft, {required this.onTap});

  final StudioDraft draft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = draft.calledSoFar;
    final listing = draft.trekId == null ? null : ref.watch(trekByIdProvider(draft.trekId!));
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: RowGroup(
        children: [
          TrailRow(
            icon: Icons.edit_note_rounded,
            title: '${name[0].toUpperCase()}${name.substring(1)}',
            detail: switch (listing?.status) {
              null => 'Not sent yet. Go on',
              TrekStatus.inReview || TrekStatus.rejected => 'Your changes are not sent yet. Go on',
              // An admin said yes while it was being changed.
              TrekStatus.live || TrekStatus.paused =>
                'It was listed in the meantime, so these changes cannot be sent any more',
            },
            onTap: onTap,
          ),
        ],
      ),
    );
  }
}

/// Under the stone that has not been cut yet.
class _NewTrek extends StatelessWidget {
  const _NewTrek({required this.draftName, required this.onWrite});

  final String? draftName;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Know a walk that is not in the app? Tell us where it is, how high it goes and when to '
        'go. Its world builds itself as you write, and an admin reads it before anyone can book.',
        style: Type.body.soft(context),
      ),
      const SizedBox(height: 18),
      SunButton(
        label: draftName == null ? 'Write it' : 'Go on with $draftName',
        icon: Icons.edit_outlined,
        onPressed: onWrite,
      ),
    ],
  );
}

/// For a company that has done nothing here yet.
class _Empty extends StatelessWidget {
  const _Empty({required this.draftName, required this.onWrite});

  final String? draftName;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) => TabPage(
    title: 'Your treks',
    children: [
      EmptyState(
        title: 'No trek of yours yet',
        message:
            'Open a date on one that is already in the app, or write one that is not. Both end '
            'up here.',
        action: 'Open a batch',
        onAction: () => context.push(Routes.newBatch),
      ),
      QuietButton(
        label: draftName == null ? 'List a new trek' : 'Go on with $draftName',
        icon: Icons.edit_outlined,
        expand: true,
        onPressed: onWrite,
      ),
    ],
  );
}
