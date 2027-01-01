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

  test('a trek that begins with a drive knows the town it leaves from', () {
    final towns = {for (final trek in catalogTreks) trek.id: ?trek.driveFrom};
    expect(towns, {
      'kedarkantha': 'Dehradun',
      'har-ki-dun': 'Dehradun',
      'valley-of-flowers': 'Rishikesh',
      'brahmatal': 'Rishikesh',
      'kuari-pass': 'Rishikesh',
      'dayara-bugyal': 'Dehradun',
      'pin-bhaba-pass': 'Shimla',
      'kashmir-great-lakes': 'Srinagar',
      'tarsar-marsar': 'Srinagar',
      'chadar': 'Leh',
      'markha-valley': 'Leh',
      'goechala': 'New Jalpaiguri',
    });
    for (final trek in catalogTreks.where((trek) => trek.itinerary.first.km > 0)) {
      expect(trek.driveFrom, isNull, reason: '${trek.id} is on foot from the first day');
    }
  });

  test('a walk that comes out somewhere else knows where', () {
    final ends = {
      for (final trek in catalogTreks)
        if (trek.wayOut case final end?) trek.id: end.name.split(RegExp(r'\s*[,(]')).first,
    };
    expect(ends.keys, hasLength(8));
    expect(ends['hampta-pass'], 'Chatru');
    expect(ends['rajmachi'], 'Kondivade');
    // Its waypoints stop at the viewpoint, from where people walk back.
    expect(ends.keys, isNot(contains('goechala')));
  });
}
