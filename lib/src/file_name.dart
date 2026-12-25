import 'issue.dart';
import 'text.dart';

/// The result of [checkFileName].
class FileNameReport extends SpoofReport {
  /// Creates a report.
  FileNameReport(super.issues,
      {required this.extension,
      required this.displayName,
      required this.isExecutable});

  /// The real extension in lower case without the dot, or an empty string.
  ///
  /// This is what the system acts on, whatever the name looks like on screen.
  final String extension;

  /// The name with its hidden characters made visible. Show this one.
  final String displayName;

  /// Whether the real extension is a known program, script or installer.
  ///
  /// An honest `setup.exe` is executable but not suspicious.
  final bool isExecutable;
}

const _executable = {
  'apk', 'app', 'appimage', 'appx', 'bat', 'cmd', 'com', 'command', 'cpl', //
  'deb', 'dll', 'dmg', 'exe', 'gadget', 'hta', 'ipa', 'iso', 'jar', 'js',
  'jse', 'lnk', 'mjs', 'msc', 'msi', 'msix', 'msp', 'pif', 'pkg', 'ps1',
  'psm1', 'py', 'reg', 'rpm', 'scf', 'scr', 'sh', 'url', 'vb', 'vbe', 'vbs',
  'wsf', 'wsh', 'xll',
};

const _document = {
  'avi', 'bmp', 'csv', 'doc', 'docm', 'docx', 'gif', 'heic', 'htm', 'html', //
  'jpeg', 'jpg', 'm4a', 'mkv', 'mov', 'mp3', 'mp4', 'odp', 'ods', 'odt',
  'pdf', 'png', 'ppt', 'pptx', 'rtf', 'svg', 'tif', 'tiff', 'txt', 'wav',
  'webm', 'webp', 'xls', 'xlsm', 'xlsx', 'xml',
};

/// Whether [extension] is one that this package knows, without the dot.
bool isKnownExtension(String extension) =>
    _executable.contains(extension) || _document.contains(extension);

final _trailing = RegExp(r'[.\s]+$');
final _padding = RegExp(r'\s{5,}');

/// Checks a file name (not a path) for tricks that hide what the file is.
FileNameReport checkFileName(String name) {
  final hidden = findHidden(name);
  final issues = <SpoofIssue>[
    for (final h in hidden)
      // Unlike a message, a file name has no use for layout controls.
      h.toIssue(isDirectionMark(h.rune)
          ? SpoofSeverity.notice
          : SpoofSeverity.warning),
    ...findMixedWords(name),
  ];

  // Windows drops trailing dots and spaces, so "a.exe. " still runs.
  final plain = removeHidden(name).replaceFirst(_trailing, '');
  final parts = plain.split('.').map((p) => p.trim().toLowerCase()).toList();
  final extension = parts.length > 1 ? parts.last : '';
  final isExecutable = _executable.contains(extension);

  if (isExecutable &&
      parts.length > 2 &&
      _document.contains(parts[parts.length - 2])) {
    issues.add(SpoofIssue(
      SpoofIssueType.disguisedExtension,
      SpoofSeverity.warning,
      'Looks like .${parts[parts.length - 2]} but is .$extension',
    ));
  }

  final padding = _padding.firstMatch(name);
  if (padding != null) {
    issues.add(SpoofIssue(
      SpoofIssueType.paddedName,
      SpoofSeverity.warning,
      'A long run of spaces can hide the end of the name',
      start: padding.start,
      end: padding.end,
    ));
  }

  return FileNameReport(
    issues,
    extension: extension,
    displayName: revealHidden(name),
    isExecutable: isExecutable,
  );
}
