/// Decodes the part of a host label after `xn--` (RFC 3492).
///
/// Returns null when [input] is not valid.
String? decodePunycode(String input) {
  final split = input.lastIndexOf('-');
  final output =
      split > 0 ? input.substring(0, split).codeUnits.toList() : <int>[];
  var n = 128, i = 0, bias = 72;
  var pos = split > 0 ? split + 1 : 0;
  while (pos < input.length) {
    final oldI = i;
    var weight = 1;
    for (var k = 36;; k += 36) {
      if (pos >= input.length) return null;
      final digit = _digit(input.codeUnitAt(pos++));
      if (digit < 0) return null;
      i += digit * weight;
      // Far above any real label, and safe in JavaScript numbers.
      if (i > 0x7FFFFFFF) return null;
      final t = (k - bias).clamp(1, 26);
      if (digit < t) break;
      weight *= 36 - t;
    }
    final length = output.length + 1;
    var delta = oldI == 0 ? i ~/ 700 : (i - oldI) ~/ 2;
    delta += delta ~/ length;
    var k = 0;
    while (delta > 455) {
      delta ~/= 35;
      k += 36;
    }
    bias = k + 36 * delta ~/ (delta + 38);
    n += i ~/ length;
    i %= length;
    if (n > 0x10FFFF || (n >= 0xD800 && n <= 0xDFFF)) return null;
    output.insert(i++, n);
  }
  return String.fromCharCodes(output);
}

int _digit(int c) {
  if (c >= 0x30 && c <= 0x39) return c - 0x30 + 26;
  if (c >= 0x41 && c <= 0x5A) return c - 0x41;
  if (c >= 0x61 && c <= 0x7A) return c - 0x61;
  return -1;
}
