import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/mobile_entry.dart';
import '../../data/store/session.dart' show normalisePhone;
import '../../domain/domain.dart';

/// Which answer a remark belongs to.
enum ProfileField { name, city, contact, relation, contactPhone }

/// What has been changed about a profile and not saved yet.
class ProfileDraft {
  ProfileDraft(this.me)
    : name = TextEditingController(text: me.name),
      city = TextEditingController(text: me.city),
      bio = TextEditingController(text: me.bio),
      contact = TextEditingController(text: me.emergency?.name),
      contactPhone = TextEditingController(
        text: groupMobile(mobileDigits(me.emergency?.phone ?? '')),
      ),
      health = TextEditingController(text: me.healthNote),
      relation = me.emergency?.relation ?? '',
      blood = me.bloodGroup,
      experience = me.experience,
      fitness = me.fitness,
      languages = [...me.languages];

  /// How they stood when this was started.
  final AppUser me;
  final TextEditingController name, city, bio, contact, contactPhone, health;
  String relation;
  String? blood;
  Experience experience;
  Fitness fitness;
  List<String> languages;

  /// Explorers give their contact and health while they get trail-ready, and
  /// whoever runs treks from a desk is not asked at all.
  bool get asksForCare => me.role == Role.member || me.role == Role.leader;

  /// Whether fitness figures have a use: only people who walk get a readiness.
  bool get asksForFitness => asksForCare || me.role == Role.explorer;

  List<TextEditingController> get texts => [name, city, bio, contact, contactPhone, health];

  /// [user] as it would be saved now.
  AppUser applyTo(AppUser user) => user.copyWith(
    name: name.text.trim(),
    city: city.text.trim(),
    bio: bio.text.trim(),
    languages: languages,
    experience: experience,
    fitness: fitness,
    bloodGroup: () => blood,
    healthNote: health.text.trim(),
    emergency: contact.text.trim().isEmpty && contactPhone.text.trim().isEmpty
        ? null
        : EmergencyContact(
            name: contact.text.trim(),
            relation: relation,
            phone: _isOldNumber
                ? me.emergency!.phone
                : normalisePhone(contactPhone.text) ?? contactPhone.text,
          ),
  );

  bool get isChanged =>
      jsonEncode(applyTo(me).toJson()) != jsonEncode(me.toJson()) ||
      // Emptied on purpose, which cannot be saved and must not be lost quietly.
      (me.emergency != null && contact.text.trim().isEmpty && contactPhone.text.trim().isEmpty);

  /// What was there may stay, even the made-up number of a sample person.
  bool get _isOldNumber =>
      me.emergency != null && mobileDigits(contactPhone.text) == mobileDigits(me.emergency!.phone);

  /// Everything that keeps this from being saved, in words that say what to do.
  Map<ProfileField, String> get problems => {
    if (name.text.trim().isEmpty) ProfileField.name: 'What should your leader call you?',
    if (me.city.isNotEmpty && city.text.trim().isEmpty)
      ProfileField.city: 'Which city do you live in?',
    if (asksForCare) ...{
      if (contact.text.trim().isEmpty)
        ProfileField.contact: 'Nobody goes up without someone to call at home.',
      if (relation.isEmpty) ProfileField.relation: 'Say who they are to you.',
      ProfileField.contactPhone: ?_numberProblem,
    },
  };

  String? get _numberProblem {
    if (_isOldNumber) return null;
    final digits = mobileDigits(contactPhone.text);
    if (digits.isNotEmpty && digits == mobileDigits(me.phone)) {
      return 'That is your own number. Give the number of someone at home.';
    }
    return mobileProblem(digits);
  }

  void dispose() {
    for (final text in texts) {
      text.dispose();
    }
  }
}
