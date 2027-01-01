import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../data/store/session.dart';
import '../../domain/domain.dart';
import 'booking_draft.dart';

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

/// Asks for one person. [isNew] when they are not on the booking yet.
Future<PersonEdit?> showPersonSheet(
  BuildContext context, {
  Participant? person,
  bool isNew = true,
}) => showTrailSheet<PersonEdit>(
  context,
  title: switch (person) {
    Participant(isSelf: true) => 'About you',
    _ when isNew => 'Who is coming along?',
    _ => person?.name ?? 'Who is coming along?',
  },
  builder: (_) => _PersonForm(person: person, isNew: isNew),
);

class _PersonForm extends ConsumerStatefulWidget {
  const _PersonForm({required this.person, required this.isNew});

  final Participant? person;
  final bool isNew;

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
  late final _phone = TextEditingController(text: _digits(widget.person?.phone ?? ''));
  late String? _blood = widget.person?.bloodGroup;
  final _ageFocus = FocusNode(), _phoneFocus = FocusNode();
  String? _nameError, _ageError, _phoneError;

  static const _bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  bool get _isMe => widget.person?.isSelf ?? false;

  /// The ten digits someone would type, without the country code.
  static String _digits(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return digits.length == 12 && digits.startsWith('91') ? digits.substring(2) : digits;
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _phone.dispose();
    _ageFocus.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final age = int.tryParse(_age.text) ?? 0;
    final typed = _phone.text.trim();
    // A number from the profile or an earlier booking stays as it is.
    final kept = widget.person != null && typed == _digits(widget.person!.phone);
    final phone = typed.isEmpty ? '' : (kept ? widget.person!.phone : normalisePhone(typed));
    setState(() {
      _nameError = !_isMe && name.length < 2 ? 'Write the name as it is on the photo ID.' : null;
      _ageError = age < 1 ? 'Add the age in years.' : null;
      _phoneError = _isMe
          ? null
          : phone == null
          ? 'Enter a 10-digit Indian mobile number.'
          : phone.isEmpty && age >= adultAge
          ? 'The leader rings this number when somebody is missing.'
          : null;
    });
    if (_nameError != null || _ageError != null || _phoneError != null) return;
    final person = widget.person;
    Navigator.of(context).pop(
      PersonSaved(
        Participant(
          id: person?.id ?? '',
          name: _isMe ? person!.name : name,
          age: age,
          phone: _isMe ? person!.phone : phone!,
          bloodGroup: _blood,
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
          help: minor ? 'Under 18, so an adult has to be on the same booking.' : null,
          keyboard: TextInputType.number,
          autofocus: _isMe,
          formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
          action: _isMe ? TextInputAction.done : TextInputAction.next,
          onChanged: (_) => setState(() => _ageError = null),
          onSubmitted: (_) => _isMe ? _save() : _phoneFocus.requestFocus(),
        ),
        if (!_isMe) ...[
          const SizedBox(height: 16),
          Entry(
            label: minor ? 'Phone, if they have one' : 'Phone',
            controller: _phone,
            focusNode: _phoneFocus,
            prefix: '+91',
            hint: '10 digits',
            error: _phoneError,
            keyboard: TextInputType.phone,
            autofill: const [AutofillHints.telephoneNumberNational],
            formatters: [FilteringTextInputFormatter.digitsOnly],
            action: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
        ],
        const SizedBox(height: 16),
        Text('Blood group, if known', style: Type.smallStrong.ink(context)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final group in _bloodGroups)
              PickChip(
                label: group.replaceFirst('-', '−'),
                picked: _blood == group,
                onTap: () => setState(() => _blood = _blood == group ? null : group),
              ),
          ],
        ),
        const SizedBox(height: 22),
        SunButton(label: widget.isNew ? 'Add to the booking' : 'Save', onPressed: _save),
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
