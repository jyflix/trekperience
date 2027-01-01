import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import 'catalogue_entries.dart';
import 'catalogue_facts.dart';
import 'catalogue_rail.dart';
import 'studio_draft.dart';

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

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(catalogueProvider);
    final draft = ref.watch(studioDraftProvider);
    final draftName = draft.isBlank
        ? null
        : draft.name.trim().isEmpty
        ? 'your draft'
        : draft.name.trim();
    void write() => context.push(Routes.studio);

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
        RoundAction(
          icon: Icons.add_rounded,
          label: draftName == null ? 'List a new trek' : 'Go on with $draftName',
          onPressed: write,
        ),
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
          padding: const EdgeInsets.fromLTRB(Space.gutter, 20, Space.gutter, 0),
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
