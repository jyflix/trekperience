import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/person_questions.dart';
import '../../common/who_sees_health.dart';
import '../../core/motion/grow.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/mobile_entry.dart';
import '../../data/store/session.dart';
import '../../domain/domain.dart';

/// What came out of the sheet: a person, or the wish to take them off.
sealed class PersonEdit {
  const PersonEdit();
}

class PersonSaved extends PersonEdit {
  const PersonSaved(this.person);

  final Participant person;
}

class PersonRemoved extends PersonEdit {
  const PersonRemoved();
}

/// Asks for one person. [isNew] when they are not on the booking yet, and
/// [save] for a button that says more than that they are added.
Future<PersonEdit?> showPersonSheet(
  BuildContext context, {
  Participant? person,
  bool isNew = true,
  String? title,
  String? save,
}) => showTrailSheet<PersonEdit>(
  context,
  title: switch (person) {
    _ when title != null => title,
    Participant(isSelf: true) => 'About you',
    _ when isNew => 'Who is coming along?',
    _ => person?.name ?? 'Who is coming along?',
  },
  builder: (_) => _PersonForm(person: person, isNew: isNew, save: save),
);

class _PersonForm extends ConsumerStatefulWidget {
  const _PersonForm({required this.person, required this.isNew, this.save});

  final Participant? person;
  final bool isNew;
  final String? save;

  @override
  ConsumerState<_PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends ConsumerState<_PersonForm> {
  late final _name = TextEditingController(text: widget.person?.name ?? '');
  late final _age = TextEditingController(
    text: switch (widget.person?.age) {
      final age? when age > 0 => '$age',
      _ => '',
    },
  );
  late final _phone = TextEditingController(
    text: groupMobile(mobileDigits(widget.person?.phone ?? '')),
  );
  late String? _blood = widget.person?.bloodGroup;
  late final _health = TextEditingController(text: widget.person?.healthNote ?? '');
  late final _caller = TextEditingController(text: widget.person?.emergency?.name ?? '');
  late final _callerPhone = TextEditingController(
    text: groupMobile(mobileDigits(widget.person?.emergency?.phone ?? '')),
  );

  /// Health and whom to call are theirs to leave out, so they wait folded.
  late bool _more = _health.text.isNotEmpty || _caller.text.isNotEmpty;
  final _ageFocus = FocusNode(), _phoneFocus = FocusNode();
  String? _nameError, _ageError, _phoneError, _callerError, _callerPhoneError;

  bool get _isMe => widget.person?.isSelf ?? false;

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _phone.dispose();
    _health.dispose();
    _caller.dispose();
    _callerPhone.dispose();
    _ageFocus.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final age = int.tryParse(_age.text) ?? 0;
    final typed = mobileDigits(_phone.text);
    // A number from the profile or an earlier booking stays as it is.
    final kept = widget.person != null && typed == mobileDigits(widget.person!.phone);
    final phone = typed.isEmpty ? '' : (kept ? widget.person!.phone : normalisePhone(typed));
    final caller = _caller.text.trim(), callerTyped = mobileDigits(_callerPhone.text);
    final was = widget.person?.emergency?.phone ?? '';
    final callerPhone = callerTyped.isEmpty
        ? ''
        : callerTyped == mobileDigits(was)
        ? was
        : normalisePhone(callerTyped);
    setState(() {
      _callerError = caller.isEmpty && callerTyped.isNotEmpty ? 'Whose number is it?' : null;
      _callerPhoneError = callerPhone == null
          ? mobileProblem(callerTyped)
          : caller.isNotEmpty && callerPhone.isEmpty
          ? 'Add their number too.'
          : null;
      _nameError = !_isMe && name.length < 2 ? 'Write the name as it is on the photo ID.' : null;
      _ageError = age < 1 ? 'Add the age in years.' : null;
      _phoneError = _isMe
          ? null
          : phone == null
          ? mobileProblem(typed)
          : phone.isEmpty && age >= adultAge
          ? 'The leader rings this number when somebody is missing.'
          : null;
    });
    final errors = [_nameError, _ageError, _phoneError, _callerError, _callerPhoneError];
    if (errors.nonNulls.isNotEmpty) return;
    final person = widget.person;
    Navigator.of(context).pop(
      PersonSaved(
        Participant(
          id: person?.id ?? '',
          name: _isMe ? person!.name : name,
          age: age,
          phone: _isMe ? person!.phone : phone!,
          bloodGroup: _blood,
          healthNote: _isMe ? '' : _health.text.trim(),
          emergency: _isMe || caller.isEmpty
              ? null
              : EmergencyContact(name: caller, phone: callerPhone!),
          isSelf: _isMe,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final minor = switch (int.tryParse(_age.text)) {
      final age? => age > 0 && age < adultAge,
      _ => false,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isMe)
          _MyName(widget.person!)
        else
          Entry(
            label: 'Full name',
            hint: 'As on the photo ID',
            controller: _name,
            error: _nameError,
            keyboard: TextInputType.name,
            autofill: const [AutofillHints.name],
            action: TextInputAction.next,
            autofocus: widget.isNew && widget.person == null,
            onSubmitted: (_) => _ageFocus.requestFocus(),
          ),
        const SizedBox(height: 16),
        Entry(
          label: 'Age',
          controller: _age,
          focusNode: _ageFocus,
          error: _ageError,
          // No trek in the catalogue names a lowest age, and that is no yes.
          help: minor
              ? 'Under 18, so an adult has to be on the same booking. No lowest age is written '
                    'down for this trek, so ask the organiser first.'
              : null,
          keyboard: TextInputType.number,
          autofocus: _isMe,
          formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
          action: _isMe ? TextInputAction.done : TextInputAction.next,
          onChanged: (_) => setState(() => _ageError = null),
          onSubmitted: (_) => _isMe ? _save() : _phoneFocus.requestFocus(),
        ),
        if (!_isMe) ...[
          const SizedBox(height: 16),
          MobileEntry(
            label: minor ? 'Phone, if they have one' : 'Phone',
            controller: _phone,
            focusNode: _phoneFocus,
            error: _phoneError,
            onSubmitted: (_) => _save(),
          ),
        ],
        const SizedBox(height: 16),
        BloodGroupPicks(picked: _blood, onPick: (group) => setState(() => _blood = group)),
        if (!_isMe) ...[const SizedBox(height: 16), _forTheLeader()],
        const SizedBox(height: 22),
        SunButton(
          label: widget.save ?? (widget.isNew ? 'Add to the booking' : 'Save'),
          onPressed: _save,
        ),
        if (!widget.isNew) ...[
          const SizedBox(height: 10),
          QuietButton(
            label: _isMe ? 'I am not coming' : 'Take off the booking',
            danger: true,
            expand: true,
            onPressed: () => Navigator.of(context).pop(const PersonRemoved()),
          ),
        ],
      ],
    );
  }

  /// What the person who books has in their own profile, for somebody who has
  /// none. Without it the leader only knows a name.
  Widget _forTheLeader() => Grow(
    child: _more
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Entry(
                label: 'Health',
                hint: 'Asthma, an allergy, medicines',
                help: whoSeesHealth,
                controller: _health,
                lines: 2,
                formatters: [LengthLimitingTextInputFormatter(300)],
              ),
              const SizedBox(height: 16),
              Entry(
                label: 'Whom to call',
                help: 'Left empty, the leader has the contact you gave for yourself.',
                controller: _caller,
                error: _callerError,
                keyboard: TextInputType.name,
                action: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              MobileEntry(
                label: 'Their number',
                controller: _callerPhone,
                error: _callerPhoneError,
                onSubmitted: (_) => _save(),
              ),
            ],
          )
        : Align(
            alignment: Alignment.centerLeft,
            child: QuietButton(
              label: 'Add health, or whom to call',
              icon: Icons.add_rounded,
              onPressed: () => setState(() => _more = true),
            ),
          ),
  );
}

/// Name and number come from the profile, so that they are right everywhere.
class _MyName extends StatelessWidget {
  const _MyName(this.me);

  final Participant me;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(me.name, style: Type.heading.ink(context)),
            Text(me.phone, style: Type.small.soft(context)),
          ],
        ),
      ),
      QuietButton(
        label: 'Change',
        onPressed: () {
          Navigator.of(context).pop();
          context.push(Routes.editProfile);
        },
      ),
    ],
  );
}
