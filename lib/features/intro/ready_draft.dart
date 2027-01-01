import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/mobile_entry.dart';
import '../../data/store/session.dart';
import '../../domain/domain.dart';
import 'match_rules.dart';
import 'ready_steps.dart';

/// Which answer a remark belongs to.
enum ReadyField { name, city, phone, contact, relation, contactPhone, declared, note, idProof }

/// Holds on to what is half typed while somebody looks around elsewhere, such as
/// for their mother's number. It is gone when they sign out.
final readyDraftsProvider = Provider<ReadyDrafts>((ref) {
  ref.watch(sessionProvider);
  return ReadyDrafts();
});

class ReadyDrafts {
  ReadyDraft? _draft;

  /// What [me] has typed so far, over what is saved.
  ReadyDraft of(AppUser me) {
    final draft = _draft;
    if (draft == null) return _draft = ReadyDraft(me);
    return identical(draft.me, me) ? draft : _draft = ReadyDraft._carriedOver(draft, me);
  }

  /// Takes over what [me] has just told the quiz, so that nobody is asked the
  /// same twice. What they saved or picked by hand stays as it is.
  void heard(AppUser me, {required Legs legs, required Slept slept}) {
    final draft = of(me);
    if (draft.slept == 0) draft.slept = slept.atLeast;
    if (legs == Legs.trekked && draft.experience == Experience.first) {
      draft.experience = Experience.few;
    }
  }

  void clear() => _draft = null;
}

/// What has been typed and not saved yet. It outlives the sheet it is typed
/// into, so a sheet that is swept away by accident loses nothing.
///
/// Nobody disposes its text: a sheet on its way out may still show it, and once
/// that is gone there is nothing left to let go of.
class ReadyDraft {
  ReadyDraft(this.me)
    : name = TextEditingController(text: me.name),
      city = TextEditingController(text: me.city),
      phone = TextEditingController(text: groupMobile(mobileDigits(me.phone))),
      contact = TextEditingController(text: me.emergency?.name),
      contactPhone = TextEditingController(
        text: groupMobile(mobileDigits(me.emergency?.phone ?? '')),
      ),
      note = TextEditingController(text: me.healthNote),
      experience = me.experience,
      slept = me.fitness.highestSleptM,
      relation = me.emergency?.relation ?? '',
      declares = me.healthDeclared ? me.healthNote.trim().isNotEmpty : null,
      blood = me.bloodGroup,
      idProof = me.idProof;

  /// Starts from how [me] is saved now, with the answers that were changed in
  /// [old]. What was saved elsewhere in the meantime is not undone that way.
  factory ReadyDraft._carriedOver(ReadyDraft old, AppUser me) {
    final was = ReadyDraft(old.me), draft = ReadyDraft(me);
    for (final (typed, before, now) in [
      for (final (i, typed) in old._texts.indexed) (typed, was._texts[i], draft._texts[i]),
    ]) {
      if (typed.text != before.text) now.text = typed.text;
    }
    if (old.experience != was.experience) draft.experience = old.experience;
    if (old.slept != was.slept) draft.slept = old.slept;
    if (old.relation != was.relation) draft.relation = old.relation;
    if (old.declares != was.declares) draft.declares = old.declares;
    if (old.blood != was.blood) draft.blood = old.blood;
    if (old.idProof != was.idProof) draft.idProof = old.idProof;
    return draft;
  }

  /// How they stood when this was started.
  final AppUser me;

  final TextEditingController name, city, phone, contact, contactPhone, note;
  List<TextEditingController> get _texts => [name, city, phone, contact, contactPhone, note];

  Experience experience;
  int slept;
  String relation;

  /// Whether there is something a leader should know. Null until answered.
  bool? declares;
  String? blood;
  String? idProof;

  /// Everything that keeps [step] from being saved, in words to put right
  /// beside the answer. [taken] says whether a number has an account already.
  Map<ReadyField, String> problems(ReadyStep step, {required bool Function(String phone) taken}) {
    bool blank(TextEditingController text) => text.text.trim().isEmpty;
    return switch (step) {
      ReadyStep.about => {
        if (blank(name)) ReadyField.name: 'What should your leader call you?',
        if (me.phone.isEmpty)
          ReadyField.phone:
              ?mobileProblem(mobileDigits(phone.text)) ??
              (taken(phone.text) ? 'That number already has an account on this phone.' : null),
        if (blank(city)) ReadyField.city: 'Which city do you live in?',
      },
      ReadyStep.contact => {
        if (blank(contact)) ReadyField.contact: 'Who should we call?',
        if (relation.trim().isEmpty) ReadyField.relation: 'Say who they are to you.',
        ReadyField.contactPhone: ?_contactNumberProblem(),
      },
      ReadyStep.health => {
        if (declares == null) ReadyField.declared: 'Choose one of the two.',
        if (declares == true && blank(note)) ReadyField.note: 'Write down what it is.',
      },
      ReadyStep.promise => {
        if (idProof == null) ReadyField.idProof: 'Choose the ID you will carry.',
      },
    };
  }

  String? _contactNumberProblem() {
    final digits = mobileDigits(contactPhone.text);
    // What was there before may stay, even a made-up number of a sample person.
    if (digits.isNotEmpty && digits == mobileDigits(me.emergency?.phone ?? '')) return null;
    final own = mobileDigits(phone.text);
    if (digits.isNotEmpty && digits == own) {
      return 'That is your own number. Give the number of someone at home.';
    }
    return mobileProblem(digits);
  }

  /// [user] with the answers of [step], given [today].
  AppUser apply(ReadyStep step, AppUser user, DateTime today) => switch (step) {
    ReadyStep.about => user.copyWith(
      name: name.text.trim(),
      city: city.text.trim(),
      phone: user.phone.isEmpty ? normalisePhone(phone.text) : null,
      experience: experience,
      fitness: user.fitness.copyWith(highestSleptM: slept),
    ),
    ReadyStep.contact => user.copyWith(
      emergency: EmergencyContact(
        name: contact.text.trim(),
        relation: relation.trim(),
        phone: normalisePhone(contactPhone.text) ?? user.emergency?.phone ?? '',
      ),
    ),
    ReadyStep.health => user.copyWith(
      healthDeclared: true,
      healthNote: declares == true ? note.text.trim() : '',
      bloodGroup: () => blood,
    ),
    ReadyStep.promise => user.copyWith(
      idProof: idProof,
      promisedOn: user.hasPromised ? null : today,
    ),
  };
}
