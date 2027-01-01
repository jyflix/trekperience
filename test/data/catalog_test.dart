import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/gear_data.dart';
import 'package:trekperience/data/catalog/lessons_data.dart';
import 'package:trekperience/data/catalog/training_data.dart';
import 'package:trekperience/data/catalog/treks_data.dart';

void main() {
  /// Ticks, scores and links are kept by these, so a shared one ties two
  /// things together that have nothing to do with each other.
  final ids = {
    'treks': [for (final trek in catalogTreks) trek.id],
    'things to pack': [for (final item in gearCatalog) item.id],
    'lessons': [for (final lesson in lessons) lesson.id],
    'training sessions': [
      for (final week in trainingPlan)
        for (final session in week.sessions) session.id,
    ],
    'training weeks': [for (final week in trainingPlan) '${week.week}'],
  };
  for (final MapEntry(key: what, value: list) in ids.entries) {
    test('every one of the $what has an id of its own', () {
      expect(list, isNotEmpty);
      expect({
        for (final id in list)
          if (list.where((other) => other == id).length > 1) id,
      }, isEmpty);
      expect(list, everyElement(isNotEmpty));
    });
  }
}
