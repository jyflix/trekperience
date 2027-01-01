import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/attempt.dart';
import '../../common/person_questions.dart';
import '../../core/motion/confirm.dart';
import '../../core/motion/grow.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/mobile_entry.dart';
import '../../core/ui/picks.dart';
import '../../core/util/format.dart';
import '../../data/store/clock.dart';
import '../../data/store/session.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'height_slept.dart';
import 'quiz_controls.dart';
import 'ready_draft.dart';
import 'ready_steps.dart';

/// Opens the questions of one [step]. True once the answers are saved.
Future<bool> askReadyStep(BuildContext context, ReadyStep step, ReadyDraft draft) async =>
    await showTrailSheet<bool>(
      context,
      title: step.title,
      builder: (_) => _Questions(step: step, draft: draft),
    ) ??
    false;

class _Questions extends ConsumerStatefulWidget {
  const _Questions({required this.step, required this.draft});

  final ReadyStep step;
  final ReadyDraft draft;

  @override
  ConsumerState<_Questions> createState() => _QuestionsState();
}

class _QuestionsState extends ConsumerState<_Questions> {
  Map<ReadyField, String> _wrong = const {};
  String? _refusal;
  final _places = {for (final field in ReadyField.values) field: GlobalKey()};

  ReadyDraft get _draft => widget.draft;

  bool _save() {
    final wrong = _draft.problems(widget.step, taken: _taken);
    final today = ref.read(clockProvider)().dateOnly;
    final refusal = wrong.isNotEmpty
        ? null
        : refusalOf(
            () => ref
                .read(usersProvider.notifier)
                .updateMe((me) => _draft.apply(widget.step, me, today)),
          );
    if (wrong.isEmpty && refusal == null) return true;
    Haptics.strike();
    setState(() {
      _wrong = wrong;
      _refusal = refusal;
    });
    if (wrong.isNotEmpty) _show(wrong.keys.first);
    return false;
  }

  bool _taken(String phone) {
    final number = normalisePhone(phone);
    return ref
        .read(usersProvider)
        .any((user) => user.id != _draft.me.id && normalisePhone(user.phone) == number);
  }

  /// Brings the first answer that needs another look into view.
  void _show(ReadyField field) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final place = _places[field]!.currentContext;
    if (place == null) return;
    Scrollable.ensureVisible(
      place,
      duration: Motion.reduced(context) ? Duration.zero : Motion.base,
      curve: Motion.ascend,
      alignment: .1,
    );
  });

  void _saveAndClose() {
    if (!_save()) return;
    Haptics.tap();
    Navigator.of(context).pop(true);
  }

  Future<bool> _promise() async {
    if (!_save()) return false;
    // Long enough to read "Promised" before the sheet goes.
    Future.delayed(Motion.settle + Motion.base, () {
      if (mounted) Navigator.of(context).pop(true);
    });
    return true;
  }

  /// Takes a remark away as soon as the answer changes.
  void _change(ReadyField? field, [VoidCallback? set]) => setState(() {
    set?.call();
    if (_wrong.containsKey(field)) _wrong = {..._wrong}..remove(field);
  });

  @override
  Widget build(BuildContext context) {
    final promising = widget.step == ReadyStep.promise && !_draft.me.hasPromised;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...switch (widget.step) {
          ReadyStep.about => _about(),
          ReadyStep.contact => _contact(),
          ReadyStep.health => _health(),
          ReadyStep.promise => _promises(),
        },
        if (_refusal case final refusal?) ...[
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Text(refusal, style: Type.small.copyWith(color: context.palette.danger)),
          ),
        ],
        const SizedBox(height: 26),
        if (promising)
          SlideToConfirm(
            label: 'Slide to promise',
            doneLabel: 'Promised',
            enabled: _draft.idProof != null,
            onConfirmed: _promise,
          )
        else
          SunButton(label: 'Save', onPressed: _saveAndClose),
      ],
    );
  }

  Widget _entry(
    ReadyField field,
    String label,
    TextEditingController text, {
    String? help,
    String? hint,
    int lines = 1,
    Iterable<String>? autofill,
  }) => KeyedSubtree(
    key: _places[field],
    child: Entry(
      label: label,
      controller: text,
      help: help,
      hint: hint,
      lines: lines,
      autofill: autofill,
      action: lines > 1 ? TextInputAction.newline : TextInputAction.next,
      error: _wrong[field],
      onChanged: (_) => _change(field),
    ),
  );

  Widget _mobile(
    ReadyField field,
    String label,
    TextEditingController text, {
    bool isMine = false,
  }) => KeyedSubtree(
    key: _places[field],
    child: MobileEntry(
      label: label,
      controller: text,
      isMine: isMine,
      error: _wrong[field],
      onChanged: (_) => _change(field),
    ),
  );

  List<Widget> _about() => [
    _entry(
      ReadyField.name,
      'Name',
      _draft.name,
      help: 'As it stands on your ID.',
      autofill: const [AutofillHints.name],
    ),
    const SizedBox(height: 18),
    if (_draft.me.phone.isEmpty) ...[
      _mobile(ReadyField.phone, 'Mobile number', _draft.phone, isMine: true),
      const SizedBox(height: 18),
    ],
    _entry(ReadyField.city, 'City', _draft.city, autofill: const [AutofillHints.addressCity]),
    const SizedBox(height: 22),
    Picks(
      label: 'How much have you trekked?',
      options: {for (final much in Experience.values) much: much.label},
      isPicked: (much) => much == _draft.experience,
      onPick: (much) => _change(null, () => _draft.experience = much),
    ),
    const SizedBox(height: 22),
    HeightSlept(
      metres: _draft.slept,
      onChanged: (metres) => _change(null, () => _draft.slept = metres),
    ),
  ];

  List<Widget> _contact() {
    return [
      Text(
        'Someone who is not on the trek with you. Ask them first, so that they know.',
        style: Type.body.soft(context),
      ),
      const SizedBox(height: 18),
      _entry(ReadyField.contact, 'Their name', _draft.contact),
      const SizedBox(height: 22),
      KeyedSubtree(
        key: _places[ReadyField.relation],
        child: RelationPicks(
          picked: _draft.relation,
          error: _wrong[ReadyField.relation],
          onPick: (one) => _change(ReadyField.relation, () => _draft.relation = one),
        ),
      ),
      const SizedBox(height: 22),
      _mobile(ReadyField.contactPhone, 'Their mobile number', _draft.contactPhone),
    ];
  }

  List<Widget> _health() => [
    Text(
      'You see this, and so does the leader of a batch you book.',
      style: Type.body.soft(context),
    ),
    const SizedBox(height: 18),
    KeyedSubtree(
      key: _places[ReadyField.declared],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          QuizOption(
            label: 'Nothing to declare',
            picked: _draft.declares == false,
            onTap: () => _change(ReadyField.declared, () => _draft.declares = false),
          ),
          const SizedBox(height: 9),
          QuizOption(
            label: 'Something my leader should know',
            picked: _draft.declares == true,
            onTap: () => _change(ReadyField.declared, () => _draft.declares = true),
          ),
          if (_wrong[ReadyField.declared] case final wrong?) _Remark(wrong),
        ],
      ),
    ),
    Grow(
      duration: Motion.settle,
      child: _draft.declares != true
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 18),
              child: _entry(
                ReadyField.note,
                'What is it?',
                _draft.note,
                hint: 'A condition, an allergy, medicine you take',
                lines: 2,
              ),
            ),
    ),
    const SizedBox(height: 22),
    BloodGroupPicks(
      picked: _draft.blood,
      onPick: (group) => _change(null, () => _draft.blood = group),
    ),
  ];

  List<Widget> _promises() {
    const usual = ['Aadhaar', 'Passport', 'Voter ID', 'Driving licence'];
    final kind = _draft.idProof;
    return [
      KeyedSubtree(
        key: _places[ReadyField.idProof],
        child: Picks(
          label: 'Which photo ID will you carry?',
          options: {
            if (kind != null && !usual.contains(kind)) kind: kind,
            for (final one in usual) one: one,
          },
          isPicked: (one) => one == kind,
          error: _wrong[ReadyField.idProof],
          onPick: (one) => _change(ReadyField.idProof, () => _draft.idProof = one),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        'Only the kind. We never ask for its number, and none is stored.',
        style: Type.small.soft(context),
      ),
      const SizedBox(height: 28),
      Text(switch (_draft.me) {
        AppUser(hasPromised: false) => 'The trail promise',
        AppUser(:final promisedOn?) => 'What you promised on ${Format.date(promisedOn)}',
        _ => 'What you promised',
      }, style: Type.smallStrong.ink(context)),
      const SizedBox(height: 8),
      const TrailPromise(),
    ];
  }
}

/// The promise itself, set as large as it is meant.
class TrailPromise extends StatelessWidget {
  const TrailPromise({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, line) in trailPromise.indexed)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
          child: Text(line, style: Type.title.copyWith(fontSize: 23, color: context.palette.ink)),
        ),
    ],
  );
}

/// What is wrong with the answer above it.
class _Remark extends StatelessWidget {
  const _Remark(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Semantics(
      liveRegion: true,
      child: Text(text, style: Type.small.copyWith(color: context.palette.danger)),
    ),
  );
}
