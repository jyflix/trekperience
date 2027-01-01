import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class SkyScreen extends StatelessWidget {
  const SkyScreen({this.trekId, super.key});

  /// Whose camp to look up from. Null for the trek they are on or plan next.
  final String? trekId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Night sky', children: []);
}
