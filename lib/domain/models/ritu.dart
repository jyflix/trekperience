/// The six seasons of the Indian year, two months each.
///
/// The app plans by these rather than by four European seasons, because the
/// monsoon decides where in India you can walk.
enum Ritu {
  vasant('वसंत', 'Spring', [3, 4]),
  grishma('ग्रीष्म', 'Summer', [5, 6]),
  varsha('वर्षा', 'Monsoon', [7, 8]),
  sharad('शरद', 'Autumn', [9, 10]),
  hemant('हेमंत', 'Early winter', [11, 12]),
  shishir('शिशिर', 'Winter', [1, 2]);

  const Ritu(this.devanagari, this.english, this.months);

  final String devanagari;
  final String english;
  final List<int> months;

  /// "Vasant", the name in Latin letters.
  String get label => '${name[0].toUpperCase()}${name.substring(1)}';

  static Ritu of(int month) => values.firstWhere((ritu) => ritu.months.contains(month));
}
