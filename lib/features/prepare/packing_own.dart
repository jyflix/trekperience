import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/util/format.dart';
import '../../data/store/prepare.dart';
import 'packing_plan.dart';
import 'tick_mark.dart';

/// A category with how much of it is in the bag. Tapping it folds the category
/// away, or opens it again.
class PackSectionTitle extends StatelessWidget {
  const PackSectionTitle(
    this.title, {
    required this.done,
    required this.of,
    this.folded = false,
    this.onFold,
    super.key,
  });

  final String title;
  final int done, of;
  final bool folded;
  final VoidCallback? onFold;

  @override
  Widget build(BuildContext context) {
    final line = Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: Type.title.ink(context))),
          if (of > 0)
            Text(
              done == of ? 'All in' : '$done of $of',
              style: done == of ? Type.smallStrong.ink(context) : Type.small.soft(context),
            ),
          if (onFold != null) ...[
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: folded ? 0 : .5,
              duration: Motion.reduced(context) ? Duration.zero : Motion.base,
              curve: Motion.ascend,
              child: Icon(Icons.expand_more_rounded, size: 22, color: context.palette.inkSoft),
            ),
          ],
        ],
      ),
    );
    final label = '$title, $done of ${Format.plural(of, 'thing')} packed';
    if (onFold == null) {
      return Semantics(header: true, label: label, excludeSemantics: true, child: line);
    }
    return MergeSemantics(
      child: Semantics(
        header: true,
        expanded: !folded,
        child: Pressable(onTap: onFold, depth: .01, label: label, child: line),
      ),
    );
  }
}

/// Whatever no catalogue knows about, and a line to add more.
class OwnThings extends ConsumerStatefulWidget {
  const OwnThings({
    required this.items,
    required this.row,
    required this.isShown,
    required this.trekId,
    super.key,
  });

  final List<PackItem> items;
  final Widget Function(PackItem item, VoidCallback remove) row;
  final bool Function(PackItem item) isShown;
  final String trekId;

  @override
  ConsumerState<OwnThings> createState() => _OwnThingsState();
}

class _OwnThingsState extends ConsumerState<OwnThings> {
  final _name = TextEditingController();
  final _focus = FocusNode();

  PackingNotifier get _packing => ref.read(packingProvider(widget.trekId).notifier);

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add() {
    if (_name.text.trim().isEmpty) {
      _focus.requestFocus();
      return;
    }
    Haptics.tap();
    _packing.addCustom(_name.text);
    _name.clear();
    // Most people think of a second thing right away.
    _focus.requestFocus();
  }

  void _remove(PackItem item) {
    final wasPacked = ref.read(packingProvider(widget.trekId)).packed.contains(item.id);
    _packing.removeCustom(item.id);
    showToast(
      context,
      '${item.name} is off the list.',
      action: 'Undo',
      onAction: () {
        if (!mounted) return;
        _packing.addCustom(item.name);
        final back = ref.read(packingProvider(widget.trekId)).custom.last;
        if (wasPacked) _packing.toggle(back.id);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final packed = ref.watch(packingProvider(widget.trekId)).packed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PackSectionTitle(
          'Your own things',
          done: widget.items.where((item) => packed.contains(item.id)).length,
          of: widget.items.length,
        ),
        for (final item in widget.items)
          Fold(
            key: ValueKey(item.id),
            open: widget.isShown(item),
            child: widget.row(item, () => _remove(item)),
          ),
        const SizedBox(height: 8),
        Entry(
          label: '',
          controller: _name,
          focusNode: _focus,
          hint: 'Add something of your own',
          maxLength: 60,
          action: TextInputAction.done,
          onSubmitted: (_) => _add(),
          suffix: Padding(
            padding: const EdgeInsets.all(5),
            child: RoundAction(icon: Icons.add_rounded, label: 'Add to the list', onPressed: _add),
          ),
        ),
      ],
    );
  }
}
