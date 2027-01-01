import '../data/catalog/treks_data.dart';

/// The page a source points to, or null when it is a person or a day in plain
/// words. The treks that ship with the app name pages; an organiser may also
/// write "Walked it on 3 October" or "The range office in Sankri".
Uri? sourceLink(String source) {
  final typed = source.trim();
  if (typed.contains(RegExp(r'\s')) || !typed.contains('.')) return null;
  final uri = Uri.tryParse(typed.startsWith(RegExp('https?://')) ? typed : 'https://$typed');
  return uri != null && uri.host.contains('.') ? uri : null;
}

/// "forests.gov.in" for a page, everything else as it was written.
String sourceName(String source) => switch (sourceLink(source)) {
  final page? => inLines(page.host.replaceFirst(RegExp(r'^www\.'), '')),
  null => source,
};

/// [text] in which an address that is too long for its line goes on in the next
/// one after a dot.
String inLines(String text) => text.replaceAll(RegExp(r'(?<=[a-z])\.(?=[a-z])'), '.\u200b');

/// "Triund trek", from an address that ends in `/triund-trek`. Null when it has
/// numbers in it: those are the site's own, and mean nothing to a reader.
String? pageName(Uri page) {
  final address = page.pathSegments.where((part) => part.contains('-')).lastOrNull;
  if (address == null || address.contains(RegExp('[0-9._%]'))) return null;
  // Some sites write a hard hyphen, which the letters of the app do not have.
  final words = [
    for (final word in address.split(RegExp('[-\u2010\u2011]')))
      if (word.isNotEmpty) _names[word] ?? word,
  ].join(' ');
  return words.isEmpty ? null : '${words[0].toUpperCase()}${words.substring(1)}';
}

/// What has a capital letter, although addresses are written without any.
final _names = {
  for (final trek in catalogTreks)
    for (final text in [trek.name, trek.state, trek.district])
      for (final word in RegExp(r'\b[A-Z][a-z]{2,}').allMatches(text))
        if (!const {'Bridge', 'Coastal', 'Root', 'Trek'}.contains(word[0]))
          word[0]!.toLowerCase(): word[0]!,
  for (final name in const [
    'Abu',
    'Baseer',
    'Bengaluru',
    'Bhavli',
    'Bhopal',
    'Brighu',
    'Chilling',
    'Choudhary',
    'Diglipur',
    'Goecha',
    'Gulaba',
    'India',
    'Kukke',
    'La',
    'Lohajung',
    'Munnar',
    'Pachnai',
    'Punjab',
    'Shesha',
    'Subramanya',
    'Zanskar',
  ])
    name.toLowerCase(): name,
  'bhabha': 'Bhabha',
  'dzkou': 'Dzkou',
  'gta': 'GTA',
  'haq': 'Haq',
  'kashmirs': 'Kashmir’s',
  'lonavalarajmachi': 'Lonavala to Rajmachi',
  'mount': 'Mount',
  'spitis': 'Spiti’s',
  'ul': 'Ul',
};
