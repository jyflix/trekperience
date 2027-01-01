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
