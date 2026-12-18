/// Shortens [text] to [maxChars] characters and marks it as shortened.
///
/// Returns [text] unchanged when [maxChars] is null or the text is short
/// enough. Does not cut in the middle of a surrogate pair (emoji and the like).
String capExportText(String text, int? maxChars) {
  if (maxChars == null || text.length <= maxChars) return text;
  var end = maxChars;
  if (end > 0 && _isHighSurrogate(text.codeUnitAt(end - 1))) end--;
  return '${text.substring(0, end)}…[truncated by net_inspector]';
}

bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;
