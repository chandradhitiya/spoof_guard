import 'file_name.dart';
import 'issue.dart';
import 'lookalike.dart';
import 'punycode.dart';
import 'text.dart';

/// The result of [checkLink].
class LinkReport extends SpoofReport {
  /// Creates a report.
  LinkReport(super.issues, {required this.host});

  /// The host that the link opens, in lower case with punycode decoded.
  ///
  /// Empty when the link has none. It can still hold lookalikes, so show it
  /// next to the warning rather than as proof that the link is fine.
  final String host;
}

const _dangerousSchemes = {'javascript', 'vbscript', 'data', 'file', 'blob'};

/// Checks a link before it is opened.
///
/// Pass the [label] that the user sees when it can differ from the address,
/// as in Markdown or HTML messages.
///
/// Pass the domains that your users know, such as their bank or your own
/// sign-in page, in [trustedHosts]. Hosts that look like one of them but are
/// not that domain or its subdomain are reported.
LinkReport checkLink(
  String url, {
  String? label,
  Iterable<String> trustedHosts = const [],
}) {
  final issues = <SpoofIssue>[
    for (final h in findHidden(url)) h.toIssue(SpoofSeverity.warning),
  ];
  void add(SpoofIssueType type, String message,
          [SpoofSeverity severity = SpoofSeverity.warning]) =>
      issues.add(SpoofIssue(type, severity, message));

  final link = _parse(url);
  if (link == null) {
    add(SpoofIssueType.malformedLink, 'The link could not be parsed');
    return LinkReport(issues, host: '');
  }
  if (_dangerousSchemes.contains(link.scheme)) {
    add(SpoofIssueType.dangerousScheme,
        '${link.scheme}: can run code or open local data');
    return LinkReport(issues, host: '');
  }

  final host = link.host;
  if (host.isEmpty) return LinkReport(issues, host: '');

  if (link.hasUserInfo) {
    add(SpoofIssueType.userInfo,
        'Text before "@" is not the host. The link opens $host');
  }
  if (_isIpAddress(host)) {
    add(SpoofIssueType.ipAddressHost, 'The host is a bare IP address',
        SpoofSeverity.notice);
  }

  final labels = host.split('.');
  if (labels.any(mixesAlphabets)) {
    add(SpoofIssueType.mixedAlphabets,
        'The host mixes Latin letters with lookalikes');
  }
  // A Cyrillic name under a Cyrillic ending such as .рф is normal.
  final asciiEnding = labels.last.runes.every((r) => r < 0x80);
  if (asciiEnding &&
      labels.any((l) => isAllLookalikes(l) && !mixesAlphabets(l))) {
    add(SpoofIssueType.lookalikeAlphabet,
        'The host is written in lookalikes of Latin letters');
  }

  final trusted = trustedHosts.map(_normalizeHost).toList();
  if (!trusted.any((t) => _isWithin(host, t))) {
    final skeleton = lookalikeSkeleton(host);
    for (final t in trusted) {
      final look = lookalikeSkeleton(t);
      // Also catches "bank.com.example.net", where the real name comes first.
      if (_isWithin(skeleton, look) || '.$skeleton'.contains('.$look.')) {
        add(SpoofIssueType.lookalikeHost, '$host looks like $t but is not');
        break;
      }
    }
  }

  if (label != null) {
    final shown = _hostInLabel(label);
    if (shown != null && !_isWithin(host, shown) && !_isWithin(shown, host)) {
      add(SpoofIssueType.labelMismatch,
          'The text says $shown but the link opens $host');
    }
    for (final h in findHidden(label)) {
      issues.add(SpoofIssue(
          h.type, h.severity, 'In the label: ${h.toIssue().message}'));
    }
  }
  return LinkReport(issues, host: host);
}

class _Link {
  _Link(this.scheme, this.host, this.hasUserInfo);
  final String scheme;
  final String host;
  final bool hasUserInfo;
}

final _schemePattern = RegExp(r'^([a-zA-Z][a-zA-Z0-9+.-]*):');
final _hostPort = RegExp(r'^[^/?#\\@]+\.[^/?#\\@]+:\d+(?:[/?#\\]|$)');
final _webSchemes = {'http', 'https', 'ftp', 'ws', 'wss'};

/// Splits a link the way browsers do, which `Uri.parse` does not: browsers
/// drop tabs and line breaks, and read `\` as `/` in web addresses.
_Link? _parse(String url) {
  var rest = removeHidden(url).trim().replaceAll(RegExp(r'[\t\r\n]'), '');
  var scheme = 'https';
  final match = _schemePattern.firstMatch(rest);
  if (match != null && !_hostPort.hasMatch(rest)) {
    scheme = match[1]!.toLowerCase();
    rest = rest.substring(match.end);
  }
  if (_webSchemes.contains(scheme)) {
    rest = rest.replaceFirst(RegExp(r'^[/\\]*'), '');
  } else if (rest.startsWith('//')) {
    rest = rest.substring(2);
  } else {
    return _Link(scheme, '', false); // mailto:, tel: and similar.
  }

  final stop = rest.indexOf(
      _webSchemes.contains(scheme) ? RegExp(r'[/\\?#]') : RegExp(r'[/?#]'));
  var authority = stop < 0 ? rest : rest.substring(0, stop);
  final atSign = authority.lastIndexOf('@');
  if (atSign >= 0) authority = authority.substring(atSign + 1);
  final host = authority.startsWith('[')
      ? authority.substring(0, authority.indexOf(']') + 1)
      : authority.replaceFirst(RegExp(r':\d*$'), '');
  final String decoded;
  try {
    // Decode only the escapes: decodeComponent rejects raw non-ASCII text.
    decoded = host.replaceAllMapped(
      RegExp(r'(?:%[0-9a-fA-F]{2})+'),
      (m) => Uri.decodeComponent(m[0]!),
    );
  } on FormatException {
    return null; // Escapes that are not valid UTF-8.
  }
  final normalized = _normalizeHost(decoded);
  if (normalized.isEmpty || RegExp(r'[\s/\\?#@<>%]').hasMatch(normalized)) {
    return null;
  }
  return _Link(scheme, normalized, atSign >= 0);
}

String _normalizeHost(String host) {
  // Browsers fold full-width letters and dots to plain ones.
  final folded = String.fromCharCodes(host.trim().runes.map((r) {
    if (r == 0x3002 || r == 0xFF61) return 0x2E;
    return r >= 0xFF01 && r <= 0xFF5E ? r - 0xFEE0 : r;
  }));
  return folded
      .toLowerCase()
      .replaceFirst(RegExp(r'\.$'), '')
      .split('.')
      .map(
          (l) => l.startsWith('xn--') ? decodePunycode(l.substring(4)) ?? l : l)
      .join('.');
}

/// Whether [host] is [domain] or one of its subdomains.
bool _isWithin(String host, String domain) =>
    host == domain || host.endsWith('.$domain');

// Browsers also accept forms such as 2130706433 and 0x7f.1.
final _ipAddress =
    RegExp(r'^(?:\[.*\]|(?:0x[0-9a-f]*|\d+)(?:\.(?:0x[0-9a-f]*|\d+)){0,3})$');
bool _isIpAddress(String host) => _ipAddress.hasMatch(host);

final _domainLike = RegExp(
  r'^(https?://|www\.)?((?:[\p{L}\p{M}\p{N}_-]+\.)+[\p{L}][\p{L}\p{N}-]+)(?::\d+)?([/?#]\S*)?$',
  unicode: true,
  caseSensitive: false,
);

/// The host that a label claims to be, or null when it is ordinary text.
String? _hostInLabel(String label) {
  final match = _domainLike.firstMatch(removeHidden(label).trim());
  if (match == null) return null;
  final host = _normalizeHost(match[2]!).replaceFirst(RegExp(r'^www\.'), '');
  final bare = match[1] == null && match[3] == null;
  // "report.pdf" and "Node.js" are names, not sites. ".com" and ".app" are
  // file extensions too, but nearly always mean a site in a label.
  final ending = host.split('.').last;
  if (bare && isKnownExtension(ending) && ending != 'com' && ending != 'app') {
    return null;
  }
  return host;
}
