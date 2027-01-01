import 'package:material_ui/material_ui.dart';

import '../domain/domain.dart';

/// The four things a leader needs to know before walking with someone. They can
/// be done in any order.
enum ReadyStep {
  about(
    'About you',
    'You',
    'Tell us about you',
    'Your name, city and highest night.',
    Icons.person_outline_rounded,
  ),
  contact(
    'Someone to call',
    'Contact',
    'Add someone to call',
    'Who to reach if something goes wrong.',
    Icons.call_outlined,
  ),
  health(
    'Your health',
    'Health',
    'Answer about your health',
    'Anything to know, and your blood group.',
    Icons.favorite_border_rounded,
  ),
  promise(
    'ID and a promise',
    'Promise',
    'Make the trail promise',
    'Which ID you carry, and two promises.',
    Icons.handshake_outlined,
  );

  const ReadyStep(this.title, this.short, this.action, this.what, this.icon);

  final String title;

  /// Under a stone on the road.
  final String short;

  /// On the button that opens it.
  final String action;

  /// What it asks for, while it is still open.
  final String what;
  final IconData icon;

  bool doneBy(AppUser me) {
    final ready = TrailReady.of(me);
    return switch (this) {
      about => ready.profile,
      contact => ready.emergency,
      health => ready.health,
      promise => ready.id,
    };
  }

  static Set<ReadyStep> allDoneBy(AppUser me) => {
    for (final step in values)
      if (step.doneBy(me)) step,
  };

  /// The first one still open, null when there is none.
  static ReadyStep? nextFor(AppUser me) => values.where((step) => !step.doneBy(me)).firstOrNull;
}
