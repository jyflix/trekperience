import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../core/ui/controls.dart';

/// The way to a number that answers, 112 first, in the same corner of every
/// home: whoever needs it has no time to look for it, and may not know the app.
class HelpButton extends StatelessWidget {
  const HelpButton({super.key});

  @override
  Widget build(BuildContext context) => RoundAction(
    icon: Icons.call_outlined,
    label: 'Helplines',
    onScene: true,
    onPressed: () => context.push(Routes.helplines),
  );
}
