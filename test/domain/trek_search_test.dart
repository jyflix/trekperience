import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/catalog/treks_data.dart';
import 'package:trekperience/domain/trek_search.dart';

List<String> found(String typed) => [
  for (final trek in catalogTreks)
    if (trekAnswers(trek, typed)) trek.id,
];

void main() {
  test('a name is found however it is spelt', () {
    const spellings = {
      'harischandra': 'harishchandragad',
      'Harish Chandra Gadh': 'harishchandragad',
      'Har Ki Doon': 'har-ki-dun',
      'harkidun': 'har-ki-dun',
      'goecha la': 'goechala',
      'bramhatal': 'brahmatal',
      'kedarkanta': 'kedarkantha',
      'kantha': 'kedarkantha',
      'Dzüko': 'dzukou-valley',
      'sandakfu': 'sandakphu',
      'kudremukha': 'kudremukh',
      'kumar parvat': 'kumara-parvatha',
      'hamta pass': 'hampta-pass',
      'triyund': 'triund',
      'हरिश्चन्द्रगड': 'harishchandragad',
      'केदारकाँठा': 'kedarkantha',
      'कलसूबाई': 'kalsubai',
    };
    spellings.forEach((typed, id) => expect(found(typed), contains(id), reason: typed));
  });

  test('a trek is found by the town people know', () {
    const towns = {
      'manali': ['hampta-pass', 'bhrigu-lake', 'friendship-peak'],
      'treks near Manali': ['hampta-pass', 'bhrigu-lake', 'friendship-peak'],
      'mcleodganj': ['triund'],
      'dharamshala': ['triund'],
      'pahalgam': ['tarsar-marsar'],
      'cherrapunji': ['double-decker-root-bridge'],
      'mt abu': ['guru-shikhar'],
      'joshimath': ['kuari-pass', 'valley-of-flowers'],
      'bombay': ['rajmachi', 'harishchandragad', 'kalsubai', 'harihar-fort'],
      'bangalore': ['kumara-parvatha'],
      'महाराष्ट्र': ['rajmachi', 'harishchandragad', 'kalsubai', 'harihar-fort'],
    };
    towns.forEach((typed, ids) => expect(found(typed), containsAll(ids), reason: typed));
  });

  test('every word has to be found, and not in the middle of another', () {
    expect(found('easy rajasthan'), ['guru-shikhar']);
    expect(found('easy ladakh'), isEmpty);
    expect(found('weekend mumbai'), isNot(contains('kedarkantha')));
    // There is no Aru in Mangaluru, the way to Kudremukh.
    expect(found('aru'), allOf(contains('tarsar-marsar'), isNot(contains('kudremukh'))));
    expect(found('treks'), hasLength(catalogTreks.length));
  });

  test('a month finds what is at its best then', () {
    for (final trek in catalogTreks) {
      expect(trekAnswers(trek, 'january trek'), trek.isInSeason(1), reason: trek.id);
    }
    expect(found('janu'), found('january'));
  });

  test('a slip of the thumb still finds the trek, in an unfinished word too', () {
    const slips = {
      'kedarkhanta': 'kedarkantha',
      'kederkantha': 'kedarkantha',
      'kedrak': 'kedarkantha',
      'goehca': 'goechala',
      'barhma': 'brahmatal',
      'frendship peak': 'friendship-peak',
      'dayra bugyal': 'dayara-bugyal',
    };
    slips.forEach((typed, id) => expect(nearestName(catalogTreks, typed)?.id, id, reason: typed));
  });

  test('what is not here is not made up', () {
    for (final typed in ['annapurna', 'nepal', 'kilimanjaro', 'zzzz', 'roopkund']) {
      expect(found(typed), isEmpty, reason: typed);
      expect(nearestName(catalogTreks, typed), isNull, reason: typed);
    }
    // Seen on the skyline from there.
    expect(found('everest'), ['sandakphu']);
  });

  test('a trek is told from the places around it', () {
    final tarsar = catalogTreks.firstWhere((trek) => trek.id == 'tarsar-marsar');
    expect(trekIsCalled(tarsar, 'tarsar'), isTrue);
    expect(trekIsCalled(tarsar, 'pahalgam'), isFalse);
  });
}
