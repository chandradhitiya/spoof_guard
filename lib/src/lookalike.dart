import 'confusables.g.dart';

/// Reduces [text] to a form in which lookalikes are equal.
///
/// Two strings that look alike have the same skeleton, so `paypal` written
/// with a Cyrillic `а` matches the real one, and `rnicrosoft` matches
/// `microsoft`. The result is only for comparing: never show it.
///
/// This is a subset of the skeleton in Unicode Technical Standard 39. It
/// covers characters that look like ASCII, and it does not normalize accents.
String lookalikeSkeleton(String text) {
  final out = StringBuffer();
  for (final rune in text.runes) {
    out.write(confusables[rune] ?? String.fromCharCode(rune));
  }
  return out.toString();
}

/// Whether [label] is another alphabet written to pass for ASCII.
///
/// Latin letters such as the Turkish `ı` do not count, or honest names would.
bool isAllLookalikes(String label) {
  var sawForeign = false;
  for (final rune in label.runes) {
    if (rune < 0x80) continue;
    if (!confusables.containsKey(rune) ||
        !_lookalikeScripts.hasMatch(String.fromCharCode(rune))) {
      return false;
    }
    sawForeign = true;
  }
  return sawForeign;
}

final _latin = RegExp(r'\p{Script=Latin}', unicode: true);
final _lookalikeScripts = RegExp(
  r'[\p{Script=Cyrillic}\p{Script=Greek}\p{Script=Armenian}'
  r'\p{Script=Cherokee}\p{Script=Coptic}\p{Script=Lisu}]',
  unicode: true,
);
final _asciiOnly = RegExp(r'^[\x00-\x7F]*$');

/// Whether [word] mixes Latin letters with lookalikes from another alphabet.
bool mixesAlphabets(String word) {
  if (_asciiOnly.hasMatch(word) || !_latin.hasMatch(word)) return false;
  return word.runes.any((r) =>
      confusables.containsKey(r) &&
      _lookalikeScripts.hasMatch(String.fromCharCode(r)));
}
