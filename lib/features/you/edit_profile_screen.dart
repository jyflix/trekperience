import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/attempt.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/bookings.dart';
import '../../data/store/treks.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'fitness_lines.dart';
import 'mobile_entry.dart';
import 'my_stone.dart';
import 'picks.dart';
import 'profile_draft.dart';

/// Changes what the milestone says and what a leader has to know. The stone on
/// top is repainted while they type, and the readiness while they slide.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  ProfileDraft? _draft;
  final _places = {for (final field in ProfileField.values) field: GlobalKey()};
  Map<ProfileField, String> _wrong = const {};
  bool _isLeaving = false;

  @override
  void initState() {
    super.initState();
    final me = ref.read(currentUserProvider);
    if (me != null) _draft = ProfileDraft(me);
  }

  @override
  void dispose() {
    _draft?.dispose();
    super.dispose();
  }

  void _change([ProfileField? field, VoidCallback? change]) => setState(() {
    change?.call();
    // What they are putting right is no longer wrong until they save again.
    if (_wrong.containsKey(field)) _wrong = {..._wrong}..remove(field);
  });

  bool _save() {
    final draft = _draft!;
    final wrong = draft.problems;
    if (wrong.isNotEmpty) {
      setState(() => _wrong = wrong);
      WidgetsBinding.instance.addPostFrameCallback((_) => _showFirstWrong());
      return false;
    }
    if (!attemptDo(context, () => ref.read(usersProvider.notifier).updateMe(draft.applyTo))) {
      return false;
    }
    Haptics.land();
    showToast(context, 'Saved.', icon: Icons.check_rounded);
    _leave();
    return true;
  }

  void _showFirstWrong() {
    final first = ProfileField.values.where(_wrong.containsKey).firstOrNull;
    final place = _places[first]?.currentContext;
    if (place == null || !mounted) return;
    Scrollable.ensureVisible(
      place,
      alignment: .2,
      duration: Motion.reduced(context) ? Duration.zero : Motion.settle,
      curve: Motion.cross,
    );
  }

  void _leave() {
    setState(() => _isLeaving = true);
    // The page lets go once it has been built with nothing left to lose.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.canPop() ? context.pop() : context.go(Routes.you);
    });
  }

  Future<void> _ask() async {
    final keeps = await showTrailSheet<bool>(
      context,
      title: 'Save what you changed?',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SunButton(label: 'Save', onPressed: () => Navigator.pop(context, true)),
          const SizedBox(height: 10),
          QuietButton(
            label: 'Leave without saving',
            expand: true,
            onPressed: () => Navigator.pop(context, false),
          ),
        ],
      ),
    );
    if (!mounted || keeps == null) return;
    keeps ? _save() : _leave();
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    if (draft == null) return const TrailPage(title: 'Edit profile', children: []);
    if (draft.me.suspended) {
      return TrailPage(
        title: 'Edit profile',
        children: [
          EmptyState(
            title: 'Your account is paused',
            message: 'You can read everything, but nothing here can be changed until it is back.',
            action: 'Back to your page',
            onAction: () => context.go(Routes.you),
          ),
        ],
      );
    }
    final isChanged = !_isLeaving && draft.isChanged;
    final preview = draft.applyTo(draft.me);
    return PopScope(
      canPop: !isChanged,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _ask();
      },
      child: TrailPage(
        title: 'Edit profile',
        bottom: SunButton(label: 'Save', onPressed: isChanged ? _save : null),
        children: [
          // One piece, so that a mistake far down the page can be scrolled to.
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MyStone(name: preview.name, city: preview.city, role: preview.role),
              const SizedBox(height: 26),
              ..._about(draft),
              if (draft.asksForFitness) ..._fitness(draft, preview),
              if (draft.asksForCare) ..._care(draft),
              if (draft.me.role == Role.explorer) const _CareComesLater(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _at(ProfileField field, Widget child) => KeyedSubtree(key: _places[field], child: child);

  List<Widget> _about(ProfileDraft draft) {
    const spoken = [
      'Hindi', 'English', 'Marathi', 'Bengali', 'Tamil', 'Telugu', 'Kannada', 'Malayalam', //
      'Gujarati', 'Punjabi', 'Urdu', 'Odia', 'Assamese', 'Nepali', 'Garhwali', 'Kumaoni',
      'Pahari', 'Kashmiri', 'Ladakhi', 'Khasi', 'Mizo',
    ];
    return [
      _at(
        ProfileField.name,
        Entry(
          label: 'Name',
          help: 'As it stands on your ID.',
          controller: draft.name,
          error: _wrong[ProfileField.name],
          onChanged: (_) => _change(ProfileField.name),
          action: TextInputAction.next,
          autofill: const [AutofillHints.name],
        ),
      ),
      const SizedBox(height: 18),
      _at(
        ProfileField.city,
        Entry(
          label: 'City',
          controller: draft.city,
          error: _wrong[ProfileField.city],
          onChanged: (_) => _change(ProfileField.city),
          action: TextInputAction.next,
          autofill: const [AutofillHints.addressCity],
        ),
      ),
      const SizedBox(height: 18),
      Entry(
        label: 'A line about you',
        hint: 'Slow uphill, last to bed',
        controller: draft.bio,
        lines: 2,
        onChanged: (_) => _change(),
      ),
      const SizedBox(height: 22),
      _Languages(
        known: {...draft.me.languages, ...spoken}.toList(),
        picked: draft.languages,
        onPick: (language) => _change(null, () {
          draft.languages = draft.languages.contains(language)
              ? [
                  for (final one in draft.languages)
                    if (one != language) one,
                ]
              : [...draft.languages, language];
        }),
      ),
    ];
  }

  List<Widget> _fitness(ProfileDraft draft, AppUser preview) {
    final trek =
        ref.watch(nextTripProvider)?.trek ??
        ref
            .watch(savedTreksProvider)
            .map((id) => ref.watch(trekByIdProvider(id)))
            .nonNulls
            .firstOrNull;
    return [
      const SectionTitle('On foot', padding: EdgeInsets.only(top: 38, bottom: 14)),
      if (trek != null)
        ReadyFor(trek: trek, user: preview)
      else
        Text(
          'Every trek shows how ready you are for it. It is worked out from these.',
          style: Type.body.soft(context),
        ),
      const SizedBox(height: 24),
      Picks(
        label: 'How much have you trekked?',
        options: {for (final much in Experience.values) much: much.label},
        isPicked: (much) => much == draft.experience,
        onPick: (much) => _change(null, () => draft.experience = much),
      ),
      const SizedBox(height: 24),
      FitnessLines(
        fitness: draft.fitness,
        onChanged: (fitness) => _change(null, () => draft.fitness = fitness),
      ),
    ];
  }

  List<Widget> _care(ProfileDraft draft) {
    const usual = ['Mother', 'Father', 'Partner', 'Sister', 'Brother', 'Friend'];
    final was = draft.me.emergency?.relation ?? '';
    return [
      const SectionTitle('If something happens', padding: EdgeInsets.only(top: 38, bottom: 8)),
      Text('The leader of a batch you book sees this.', style: Type.body.soft(context)),
      const SizedBox(height: 18),
      _at(
        ProfileField.contact,
        Entry(
          label: 'Who should we call?',
          controller: draft.contact,
          error: _wrong[ProfileField.contact],
          onChanged: (_) => _change(ProfileField.contact),
        ),
      ),
      const SizedBox(height: 18),
      _at(
        ProfileField.contactPhone,
        MobileEntry(
          label: 'Their mobile number',
          controller: draft.contactPhone,
          error: _wrong[ProfileField.contactPhone],
          onChanged: (_) => _change(ProfileField.contactPhone),
        ),
      ),
      const SizedBox(height: 20),
      _at(
        ProfileField.relation,
        Picks(
          label: 'Who are they to you?',
          options: {
            for (final one in {if (was.isNotEmpty) was, ...usual}) one: one,
          },
          isPicked: (one) => one == draft.relation,
          error: _wrong[ProfileField.relation],
          onPick: (one) => _change(ProfileField.relation, () => draft.relation = one),
        ),
      ),
      const SizedBox(height: 26),
      Entry(
        label: 'What should your leader know about your health?',
        hint: 'A condition, an allergy, medicine you take',
        help: 'Leave it empty if there is nothing.',
        controller: draft.health,
        lines: 2,
        onChanged: (_) => _change(),
      ),
      const SizedBox(height: 22),
      Picks(
        label: 'Blood group',
        options: {
          for (final group in const ['O+', 'A+', 'B+', 'AB+', 'O-', 'A-', 'B-', 'AB-'])
            group: group.replaceFirst('-', '−'),
        },
        isPicked: (group) => group == draft.blood,
        onPick: (group) => _change(null, () => draft.blood = group),
      ),
    ];
  }
}

/// The usual ones first, the rest when asked for.
class _Languages extends StatefulWidget {
  const _Languages({required this.known, required this.picked, required this.onPick});

  final List<String> known, picked;
  final ValueChanged<String> onPick;

  @override
  State<_Languages> createState() => _LanguagesState();
}

class _LanguagesState extends State<_Languages> {
  bool _showsAll = false;

  @override
  Widget build(BuildContext context) => Picks(
    label: 'Languages you speak',
    options: {
      for (final (i, language) in widget.known.indexed)
        if (_showsAll || i < 7 || widget.picked.contains(language)) language: language,
    },
    isPicked: widget.picked.contains,
    onPick: widget.onPick,
    more: _showsAll ? null : () => setState(() => _showsAll = true),
  );
}

/// An explorer answers these on the way to trail-ready, where it says why.
class _CareComesLater extends StatelessWidget {
  const _CareComesLater();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 30),
    child: RowGroup(
      children: [
        TrailRow(
          icon: Icons.emergency_outlined,
          title: 'Emergency contact and health',
          detail: 'Part of getting trail-ready',
          onTap: () => context.push(Routes.trailReady),
        ),
      ],
    ),
  );
}
