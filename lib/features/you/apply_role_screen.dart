import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/approvals.dart';
import '../../data/store/guard.dart';
import '../../domain/domain.dart';
import 'my_stone.dart';
import 'paper_checks.dart';
import 'request_road.dart';
import 'role_offer.dart';

/// Asks to lead treks or to run them. Their own milestone wears the colour
/// they are thinking about, and afterwards the page follows the application.
class ApplyRoleScreen extends ConsumerStatefulWidget {
  const ApplyRoleScreen({super.key});

  @override
  ConsumerState<ApplyRoleScreen> createState() => _ApplyRoleScreenState();
}

class _ApplyRoleScreenState extends ConsumerState<ApplyRoleScreen> {
  final _scroll = ScrollController();
  final _company = TextEditingController();
  final _note = TextEditingController();
  final _companyPlace = GlobalKey();
  final _held = <Role, Set<String>>{Role.leader: {}, Role.organiser: {}};
  Role _role = Role.leader;
  bool _isWriting = false, _isJustSent = false;
  String? _companyFault;

  @override
  void dispose() {
    _scroll.dispose();
    _company.dispose();
    _note.dispose();
    super.dispose();
  }

  void _write({Approval? again, Role? role}) {
    setState(() {
      _isWriting = true;
      _isJustSent = false;
      if (role != null) _role = role;
      if (again != null) {
        _role = askedRole(again);
        _company.text = again.company ?? '';
        _note.text = again.note;
        _held[_role] = {...again.documents};
      }
    });
    _toTop();
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _send(Role role) {
    if (role == Role.organiser && _company.text.trim().isEmpty) {
      setState(() => _companyFault = 'Trekkers need a name to look for.');
      final place = _companyPlace.currentContext;
      if (place == null) return;
      Scrollable.ensureVisible(
        place,
        alignment: .2,
        duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
        curve: Motion.cross,
      );
      return;
    }
    final sent = attempt(
      context,
      () => ref
          .read(approvalsProvider.notifier)
          .applyForRole(
            role: role,
            note: _note.text,
            documents: [
              for (final paper in papersFor(role))
                if (_held[role]!.contains(paper.name)) paper.name,
            ],
            company: role == Role.organiser ? _company.text : null,
          ),
    );
    if (sent == null) return;
    FocusScope.of(context).unfocus();
    Haptics.land();
    setState(() {
      _isWriting = false;
      _isJustSent = true;
    });
    _toTop();
  }

  @override
  Widget build(BuildContext context) {
    final guard = ref.watch(guardProvider);
    final latest = ref
        .watch(myApprovalsProvider)
        .where((request) => request.kind != ApprovalKind.trekListing)
        .firstOrNull;
    final me = guard.user;
    final hasNews =
        latest != null && (latest.decision != Decision.approved || askedRole(latest) == me?.role);
    if (hasNews && !_isWriting) return _status(latest, guard);
    if (me == null || !guard.can(Permission.applyForRole)) return _NotForYou(me: me);
    return _form(me);
  }

  Widget _status(Approval request, Guard guard) {
    final role = askedRole(request);
    final mayApply = guard.can(Permission.applyForRole);
    return TrailPage(
      title: 'Your application',
      controller: _scroll,
      bottom: switch (request.decision) {
        Decision.pending => null,
        Decision.approved => SunButton(
          label: role == Role.leader ? 'Open your roster' : 'Open your batches',
          onPressed: () => context.go(role == Role.leader ? Routes.roster : Routes.batches),
        ),
        Decision.rejected =>
          mayApply
              ? SunButton(
                  label: 'Apply again',
                  onPressed: () => _write(again: request),
                )
              : null,
      },
      children: [
        RequestRoad(key: ValueKey(request.id), request: request, isJustSent: _isJustSent),
        if (request.decision == Decision.approved && role == Role.leader && mayApply)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: TrailRow(
              icon: Icons.storefront_outlined,
              title: 'Become an organiser',
              detail: 'Run treks under your own name',
              onTap: () => _write(role: Role.organiser),
            ),
          ),
      ],
    );
  }

  Widget _form(AppUser me) {
    // A leader has only one step left to take.
    final role = me.role == Role.leader ? Role.organiser : _role;
    final isLeader = role == Role.leader;
    return TrailPage(
      title: me.role == Role.leader ? 'Become an organiser' : 'Lead or organise',
      controller: _scroll,
      bottom: SunButton(label: 'Send application', onPressed: () => _send(role)),
      children: [
        // Or a screen reader gets every line of the form in one breath.
        Semantics(
          container: true,
          explicitChildNodes: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MyStone(name: me.name, city: me.city, role: role, width: 150),
              const SizedBox(height: 24),
              if (me.role != Role.leader) ...[
                Segments<Role>(
                  options: {
                    for (final option in const [Role.leader, Role.organiser]) option: option.label,
                  },
                  value: role,
                  onChanged: (role) => setState(() => _role = role),
                ),
                const SizedBox(height: 18),
              ],
              Text(
                isLeader
                    ? 'You walk at the front of a batch and bring everyone back down.'
                    : 'You run treks: the dates, the price, the leaders and the bookings.',
                style: Type.body.ink(context),
              ),
              const SectionTitle('What changes'),
              RoleOffer(from: me.role, to: role),
              if (!isLeader) ...[
                const SectionTitle('Your company'),
                Entry(
                  key: _companyPlace,
                  label: 'The name you trade under',
                  controller: _company,
                  error: _companyFault,
                  onChanged: (_) {
                    if (_companyFault != null) setState(() => _companyFault = null);
                  },
                ),
              ],
              SectionTitle(isLeader ? 'Certificates you hold' : 'Papers you hold'),
              PaperChecks(
                papers: papersFor(role),
                held: _held[role]!,
                onToggle: (paper) => setState(
                  () => _held[role]!.contains(paper)
                      ? _held[role]!.remove(paper)
                      : _held[role]!.add(paper),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Only the names are sent. This demo uploads nothing, so keep the papers at hand.',
                style: Type.small.soft(context),
              ),
              const SizedBox(height: 26),
              Entry(
                label: 'A note for whoever decides',
                hint: isLeader
                    ? 'Where you have led, and how large the groups were'
                    : 'Where you run treks, and since when',
                controller: _note,
                lines: 4,
                maxLength: 600,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Organisers and admins have nothing to apply for, and a paused account
/// cannot.
class _NotForYou extends StatelessWidget {
  const _NotForYou({required this.me});

  final AppUser? me;

  @override
  Widget build(BuildContext context) => TrailPage(
    title: 'Lead or organise',
    children: [
      EmptyState(
        title: me?.suspended ?? false ? 'Your account is paused' : 'Nothing to apply for',
        message: me?.suspended ?? false
            ? 'You can apply once it is back.'
            : 'This is for members and leaders. With this account you already run things here.',
        action: 'Back to your page',
        onAction: () => context.go(Routes.you),
      ),
    ],
  );
}
