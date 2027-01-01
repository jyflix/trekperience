import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class PersonScreen extends StatelessWidget {
  const PersonScreen({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Person', children: []);
}
