/// Spots text that is disguised to fool the person reading it.
///
/// * [checkFileName] finds names such as `invoice.pdf.exe`, or names that use
///   hidden direction controls to show a false extension.
/// * [checkLink] finds lookalike domains and labels that name another site.
/// * [checkText] finds hidden characters and mixed-alphabet words.
library;

export 'src/file_name.dart' show FileNameReport, checkFileName;
export 'src/issue.dart';
export 'src/link.dart' show LinkReport, checkLink;
export 'src/lookalike.dart' show lookalikeSkeleton;
export 'src/text.dart' show TextReport, checkText, removeHidden, revealHidden;
