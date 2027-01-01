import 'package:material_ui/material_ui.dart';

import '../../core/motion/confirm.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/pressable.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/space.dart';
import '../../core/theme/type.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/milestone.dart';
import '../../core/ui/snug_text.dart';
import '../../domain/domain.dart';
import 'role_words.dart';

/// Lets an admin choose another cap for [user] and says what it would change.
/// Returns the role once they have slid to confirm, or null.
///
/// [concerns] are the loose ends this particular change would leave.
Future<Role?> pickRole(
  BuildContext context, {
  required AppUser user,
  required List<String> Function(Role to) concerns,
}) => showTrailSheet<Role>(
  context,
  title: 'A new role for ${user.firstName}',
  builder: (_) => _RoleForm(user: user, concerns: concerns),
);

class _RoleForm extends StatefulWidget {
  const _RoleForm({required this.user, required this.concerns});

  final AppUser user;
  final List<String> Function(Role to) concerns;

  @override
  State<_RoleForm> createState() => _RoleFormState();
}

class _RoleFormState extends State<_RoleForm> {
  late Role _to = widget.user.role;

  @override
  Widget build(BuildContext context) {
    final from = widget.user.role;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final role in Role.values)
                Expanded(
                  child: _Cap(
                    role: role,
                    picked: role == _to,
                    now: role == from,
                    onTap: () => setState(() => _to = role),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AnimatedSize(
          duration: Motion.reduced(context) ? Duration.zero : Motion.base,
          curve: Motion.ascend,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: Motion.base,
            layoutBuilder: (now, before) => Stack(
              alignment: Alignment.topLeft,
              children: [
                for (final old in before) Positioned.fill(child: old),
                ?now,
              ],
            ),
            child: _to == from
                ? Text(
                    'Pick a cap to see what it would change.',
                    key: const ValueKey('same'),
                    style: Type.body.soft(context),
                  )
                : _Change(
                    key: ValueKey(_to),
                    user: widget.user,
                    to: _to,
                    concerns: widget.concerns(_to),
                  ),
          ),
        ),
        const SizedBox(height: 22),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: SlideToConfirm(
            label: 'Slide to change role',
            enabled: _to != from,
            onConfirmed: () async {
              Navigator.pop(context, _to);
              return true;
            },
          ),
        ),
      ],
    );
  }
}

class _Cap extends StatelessWidget {
  const _Cap({required this.role, required this.picked, required this.now, required this.onTap});

  final Role role;
  final bool picked;
  final bool now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    selected: picked,
    depth: .07,
    focusRadius: Corners.controlAll,
    label: '${role.label}${now ? ', their role now' : ''}',
    child: Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
      child: Column(
        children: [
          AnimatedSlide(
            offset: Offset(0, picked ? -.09 : 0),
            duration: Motion.reduced(context) ? Duration.zero : Motion.base,
            curve: Motion.ascend,
            child: RoadStone(
              cap: role.cap,
              width: 46,
              planted: false,
              seed: role.index + 2,
              onCap: picked ? Icon(Icons.check_rounded, size: 40, color: role.onCap) : null,
            ),
          ),
          const SizedBox(height: 8),
          SnugText(
            role == Role.leader ? 'Leader' : role.label,
            style: picked
                ? Type.caption.vary(weight: 700).ink(context)
                : Type.caption.soft(context),
            align: TextAlign.center,
          ),
          if (now) ...[
            const SizedBox(height: 3),
            Text('Now', style: Type.caption.copyWith(color: context.palette.sunInk)),
          ],
        ],
      ),
    ),
  );
}

/// What the new role opens, what it takes away, and what it leaves undone.
class _Change extends StatelessWidget {
  const _Change({required this.user, required this.to, required this.concerns, super.key});

  final AppUser user;
  final Role to;
  final List<String> concerns;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final change = roleChange(user.role, to);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final concern in concerns)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Line(concern, icon: Icons.warning_amber_rounded, color: c.warn, strong: true),
          ),
        if (change.gains.isNotEmpty) ...[
          _Head('As ${to.withArticle} they can'),
          for (final gain in change.gains) _Line(gain, icon: Icons.add_rounded, color: c.good),
        ],
        if (change.losses.isNotEmpty) ...[
          const _Head('And no longer'),
          for (final loss in change.losses)
            _Line(loss, icon: Icons.remove_rounded, color: c.danger),
        ],
      ],
    );
  }
}

class _Head extends StatelessWidget {
  const _Head(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 6),
    child: Text(text, style: Type.heading.ink(context)),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.text, {required this.icon, required this.color, this.strong = false});

  final String text;
  final IconData icon;
  final Color color;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(text, style: (strong ? Type.smallStrong : Type.small).ink(context)),
          ),
        ),
      ],
    ),
  );
}
