import 'issue.dart';
import 'lookalike.dart';

/// The result of [checkText].
class TextReport extends SpoofReport {
  /// Creates a report.
  TextReport(super.issues);
}

/// Finds hidden characters, direction tricks and mixed-alphabet words.
///
/// Joiners inside emoji and inside scripts that need them, such as Persian and
/// Hindi, are not reported.
TextReport checkText(String text) => TextReport([
      for (final h in findHidden(text)) h.toIssue(),
      ...findMixedWords(text),
    ]);

/// Replaces each hidden character with a visible tag such as `[U+202E]`.
///
/// Use it to show a suspicious name or message as it really is.
String revealHidden(String text) => _replaceHidden(text,
    (h) => '[U+${h.rune.toRadixString(16).toUpperCase().padLeft(4, '0')}]');

/// Removes each hidden character that [checkText] would report.
String removeHidden(String text) => _replaceHidden(text, (_) => '');

String _replaceHidden(String text, String Function(HiddenCharacter) replace) {
  final out = StringBuffer();
  var last = 0;
  for (final h in findHidden(text)) {
    out
      ..write(text.substring(last, h.start))
      ..write(replace(h));
    last = h.end;
  }
  out.write(text.substring(last));
  return out.toString();
}

/// A hidden character and its place in the text.
class HiddenCharacter {
  /// Creates a hidden character.
  HiddenCharacter(this.rune, this.start, this.type, this.severity);

  /// The code point.
  final int rune;

  /// The UTF-16 offset.
  final int start;

  /// Either a direction control or a hidden character.
  final SpoofIssueType type;

  /// How much it matters in running text.
  final SpoofSeverity severity;

  /// The end offset (exclusive).
  int get end => start + (rune > 0xFFFF ? 2 : 1);

  /// Converts to an issue, optionally with another [severity].
  SpoofIssue toIssue([SpoofSeverity? severity]) => SpoofIssue(
        type,
        severity ?? this.severity,
        '${type == SpoofIssueType.directionControl ? 'Direction control' : 'Hidden character'}'
        ' U+${rune.toRadixString(16).toUpperCase().padLeft(4, '0')}'
        ' at offset $start',
        start: start,
        end: end,
      );
}

final _pictograph = RegExp(r'\p{Extended_Pictographic}', unicode: true);
final _emojiBase = RegExp(r'\p{Emoji}', unicode: true);
final _han = RegExp(r'\p{Script=Han}', unicode: true);
final _letterOrMark = RegExp(r'[\p{L}\p{M}]', unicode: true);
final _joinerFreeScript = RegExp(
  r'[\p{Script=Latin}\p{Script=Cyrillic}\p{Script=Greek}]',
  unicode: true,
);
final _spacelessScript = RegExp(
  r'[\p{Script=Thai}\p{Script=Lao}\p{Script=Khmer}\p{Script=Myanmar}]',
  unicode: true,
);
final _printableAscii = RegExp(r'^[\x20-\x7E\t\r\n]*$');

/// Finds the hidden characters that have no honest reason to be where they are.
List<HiddenCharacter> findHidden(String text) {
  if (_printableAscii.hasMatch(text)) return const [];
  final runes = text.runes.toList();
  final found = <HiddenCharacter>[];
  var offset = 0;
  // Index just past an emoji tag sequence, such as the flag of Scotland.
  var tagsEnd = 0;

  bool at(int i, RegExp pattern) =>
      i >= 0 &&
      i < runes.length &&
      pattern.hasMatch(String.fromCharCode(runes[i]));

  for (var i = 0; i < runes.length; i++) {
    final r = runes[i];
    SpoofIssueType? type;
    var severity = SpoofSeverity.warning;

    if (r == 0x1F3F4) tagsEnd = _tagSequenceEnd(runes, i + 1);

    if (r == 0x202D || r == 0x202E) {
      type = SpoofIssueType.directionControl;
    } else if (_isDirectionControl(r)) {
      type = SpoofIssueType.directionControl;
      severity = SpoofSeverity.notice;
    } else if (r == 0x200C || r == 0x200D) {
      final inScript =
          at(i - 1, _letterOrMark) && !at(i - 1, _joinerFreeScript);
      final inEmoji = r == 0x200D &&
          at(i + 1, _pictograph) &&
          i > 0 &&
          (at(i - 1, _pictograph) ||
              runes[i - 1] == 0xFE0F ||
              (runes[i - 1] >= 0x1F3FB && runes[i - 1] <= 0x1F3FF));
      if (!inScript && !inEmoji) type = SpoofIssueType.hiddenCharacter;
    } else if (r == 0x200B) {
      if (!at(i - 1, _spacelessScript) && !at(i + 1, _spacelessScript)) {
        type = SpoofIssueType.hiddenCharacter;
      }
    } else if (_isVariationSelector(r)) {
      final ok = (r == 0xFE0E || r == 0xFE0F) ? at(i - 1, _emojiBase) : false;
      if (!ok && !at(i - 1, _han)) type = SpoofIssueType.hiddenCharacter;
    } else if (r == 0xAD) {
      type = SpoofIssueType.hiddenCharacter;
      severity = SpoofSeverity.notice;
    } else if (_isInvisible(r) && i >= tagsEnd) {
      type = SpoofIssueType.hiddenCharacter;
    }

    if (type != null) found.add(HiddenCharacter(r, offset, type, severity));
    offset += r > 0xFFFF ? 2 : 1;
  }
  return found;
}

/// The end of a complete tag sequence that starts at [i], or 0.
int _tagSequenceEnd(List<int> runes, int i) {
  final start = i;
  while (i < runes.length && runes[i] >= 0xE0020 && runes[i] <= 0xE007E) {
    i++;
  }
  final length = i - start;
  // Region flags use 3 to 6 tags. Longer runs can carry hidden text.
  final complete = i < runes.length && runes[i] == 0xE007F;
  return complete && length >= 3 && length <= 6 ? i + 1 : 0;
}

bool _isDirectionControl(int r) =>
    (r >= 0x202A && r <= 0x202E) ||
    (r >= 0x2066 && r <= 0x2069) ||
    _isDirectionMark(r);

bool _isDirectionMark(int r) => r == 0x200E || r == 0x200F || r == 0x061C;

/// Whether [r] only hints at direction, which is normal in right-to-left text.
bool isDirectionMark(int r) => _isDirectionMark(r);

bool _isVariationSelector(int r) =>
    (r >= 0xFE00 && r <= 0xFE0F) || (r >= 0xE0100 && r <= 0xE01EF);

bool _isInvisible(int r) =>
    (r < 0x20 && r != 0x09 && r != 0x0A && r != 0x0D) ||
    (r >= 0x7F && r <= 0x9F) ||
    r == 0x034F ||
    r == 0x115F ||
    r == 0x1160 ||
    r == 0x180E ||
    (r >= 0x2060 && r <= 0x2065) ||
    (r >= 0x206A && r <= 0x206F) ||
    r == 0x2028 ||
    r == 0x2029 ||
    r == 0x2800 ||
    r == 0x3164 ||
    r == 0xFEFF ||
    r == 0xFFA0 ||
    (r >= 0xE0000 && r <= 0xE007F);

final _word = RegExp(r'[\p{L}\p{M}\p{N}]+', unicode: true);

/// Finds words that mix Latin letters with lookalikes.
Iterable<SpoofIssue> findMixedWords(String text) sync* {
  for (final m in _word.allMatches(text)) {
    if (mixesAlphabets(m[0]!)) {
      yield SpoofIssue(
        SpoofIssueType.mixedAlphabets,
        SpoofSeverity.warning,
        'One word mixes Latin letters with lookalikes, at offset ${m.start}',
        start: m.start,
        end: m.end,
      );
    }
  }
}
