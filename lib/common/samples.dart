import '../core/util/format.dart';

/// "4 sample reviews", "5 reviews, 4 of them samples", "1 review".
///
/// The demo fills the pages of real treks with things nobody wrote. A number
/// that is made of them says so, wherever it stands.
String countWithSamples(int all, int samples, {required String one, required String many}) =>
    switch (samples) {
      0 => Format.plural(all, one, many),
      _ when samples >= all => Format.plural(all, 'sample $one', 'sample $many'),
      1 => '${Format.plural(all, one, many)}, 1 of them a sample',
      _ => '${Format.plural(all, one, many)}, $samples of them samples',
    };

/// Goes at the end of everything that tells people outside the app about a
/// batch. The treks are real, the departures are not, and somebody might plan a
/// journey around one.
const sampleTripNote = 'This is a sample trip from the Trekperience demo, not a real departure.';
