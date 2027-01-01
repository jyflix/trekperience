import 'package:material_ui/material_ui.dart';

import '../../core/ui/layout.dart';

class LessonScreen extends StatelessWidget {
  const LessonScreen({required this.lessonId, super.key});

  final String lessonId;

  @override
  Widget build(BuildContext context) => const TrailPage(title: 'Lesson', children: []);
}
