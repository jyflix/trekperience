import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/common/source_link.dart';
import 'package:trekperience/data/catalog/treks_data.dart';

void main() {
  String? named(String address) => pageName(Uri.parse('https://example.in/$address'));

  test('a page is called what its address says, with names as people write them', () {
    expect(named('triund-trek'), 'Triund trek');
    expect(named('blog/gokarna-beach-trek/'), 'Gokarna beach trek');
    expect(
      named('news/three-bengaluru-tourists-die-in-gokarna-beach-tragedy'),
      'Three Bengaluru tourists die in Gokarna beach tragedy',
    );
    expect(named('markha-valley-from-chilling'), 'Markha Valley from Chilling');
    expect(named('living-root-bridges'), 'Living root bridges');
    expect(named('kashmirs-trekking-ban'), 'Kashmir’s trekking ban');
  });

  test('numbers and single words say nothing', () {
    expect(named('article-10432'), isNull);
    expect(named('triund'), isNull);
    expect(named(''), isNull);
  });

  test('every page the treks came from opens', () {
    for (final trek in catalogTreks) {
      for (final source in trek.sources) {
        final page = sourceLink(source);
        expect(page, isNotNull, reason: '${trek.id}: $source');
        expect(page!.isScheme('https'), isTrue, reason: '${trek.id}: $source');
      }
    }
  });
}
