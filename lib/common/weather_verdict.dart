import '../data/weather/trek_window.dart';
import '../data/weather/weather.dart';
import '../domain/domain.dart';

/// Whether it will be good up there, in two or three words, and how good the
/// words are.
///
/// On a trail that is shut, or where avalanches are warned of, it speaks of the
/// weather and the month only. "Good to go" next to "closed" would be read by
/// someone in a hurry.
({String words, Verdict verdict}) verdictInWords(
  WeatherReport report,
  Trek trek,
  TrekWindow window, {
  WeatherDay? day,
}) {
  final isShut = trek.access == Access.closed || trek.access == Access.restricted;
  // A month to stay away from still says so, whatever the sky does.
  final isWarned =
      window.verdict != Verdict.avoid && avalancheAlert(trek, (day ?? report.today).date.month);
  final isBlocked = isShut || isWarned;
  if (!report.isLive) {
    return (
      words: switch (window.verdict) {
        Verdict.good => isBlocked ? 'In season' : 'Usually good',
        Verdict.care => 'Not the best month',
        Verdict.avoid => 'Better not',
      },
      verdict: window.verdict,
    );
  }
  if (!isBlocked) return (words: window.verdict.label, verdict: window.verdict);
  return (
    words: switch (window.sky) {
      Verdict.good => 'Fair weather',
      Verdict.care => 'Mixed weather',
      Verdict.avoid => 'Bad weather',
    },
    verdict: window.sky,
  );
}
