/// Formats a clipboard link whose label may come from an external page title.
String markdownLink(String title, String url) {
  final label = title
      .replaceAll(RegExp(r'[\r\n]+'), ' ')
      .replaceAllMapped(
        RegExp(r'[\\\[\]`*_~|$<>&]'),
        (match) => '\\${match[0]}',
      );
  final destination = url
      .replaceAll('&', '&amp;')
      .replaceAll('\\', r'\\')
      .replaceAll('<', '%3C')
      .replaceAll('>', '%3E');
  return '[$label](<$destination>)';
}
