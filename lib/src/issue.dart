/// How much an issue matters.
enum SpoofSeverity {
  /// Has common honest uses. Worth showing, not worth blocking.
  notice,

  /// Rarely honest. Warn the user before they continue.
  warning,
}

/// The kinds of disguise that this package finds.
enum SpoofIssueType {
  /// A control that changes the order in which characters are shown.
  directionControl,

  /// A character that takes up no visible space, or looks like a blank.
  hiddenCharacter,

  /// One word mixes Latin letters with lookalikes from another alphabet.
  mixedAlphabets,

  /// A program or script whose name also carries a document extension.
  disguisedExtension,

  /// A long run of spaces that can push the real extension out of view.
  paddedName,

  /// The link's text names a different site from the one that it opens.
  labelMismatch,

  /// The host is not a trusted host, but looks like one.
  lookalikeHost,

  /// The host is written fully in lookalikes of Latin letters.
  lookalikeAlphabet,

  /// Text before an `@` in the address can pass for the host.
  userInfo,

  /// The host is a bare IP address.
  ipAddressHost,

  /// The link can run code, such as `javascript:`.
  dangerousScheme,

  /// The link could not be understood.
  malformedLink,
}

/// One problem that a check found.
class SpoofIssue {
  /// Creates an issue.
  const SpoofIssue(
    this.type,
    this.severity,
    this.message, {
    this.start,
    this.end,
  });

  /// What was found.
  final SpoofIssueType type;

  /// How much it matters.
  final SpoofSeverity severity;

  /// A plain English description, meant for logs and developers.
  final String message;

  /// Where it starts in the checked string, in UTF-16 units, when known.
  final int? start;

  /// Where it ends (exclusive) in the checked string, when known.
  final int? end;

  @override
  String toString() => '${severity.name} ${type.name}: $message';
}

/// The result of a check.
abstract class SpoofReport {
  /// Creates a report.
  SpoofReport(List<SpoofIssue> issues) : issues = List.unmodifiable(issues);

  /// Everything that was found, in no fixed order of importance.
  final List<SpoofIssue> issues;

  /// Whether at least one issue is a [SpoofSeverity.warning].
  ///
  /// `false` means that this package found nothing. It does not mean safe.
  bool get isSuspicious =>
      issues.any((i) => i.severity == SpoofSeverity.warning);

  /// Whether an issue of this [type] was found.
  bool has(SpoofIssueType type) => issues.any((i) => i.type == type);
}
