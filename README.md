# spoof_guard

Spot disguised file names, lookalike domains, misleading links and hidden
Unicode characters before a user taps on them.

For Dart and Flutter apps that show text from other people: chat, mail,
comments, file sharing. Pure Dart, no dependencies, and nothing leaves the
device.

| What arrives | What the user sees | What it is |
| --- | --- | --- |
| `invoice[U+202E]fdp.exe` | `invoiceexe.pdf` | a program |
| `invoice.pdf.exe` | `invoice.pdf`, if extensions are hidden | a program |
| `https://xn--pypal-4ve.com` | `pаypal.com` with a Cyrillic `а` | another site |
| `[mybank.com](https://evil.example)` | `mybank.com` | another site |
| `https://google.com@evil.example` | `google.com…` | `evil.example` |

## Use

```dart
import 'package:spoof_guard/spoof_guard.dart';

// Files
final file = checkFileName(attachment.name);
if (file.isSuspicious) warn(file.displayName); // Hidden characters made visible.
if (file.isExecutable) askBeforeOpening();

// Links
final link = checkLink(
  href,
  label: visibleText,
  trustedHosts: ['mybank.com'], // Finds lookalikes of these.
);
if (link.isSuspicious) confirm('This opens ${link.host}');

// Messages
final text = checkText(message);
final shown = text.isSuspicious ? revealHidden(message) : message;
```

Each report has a list of `issues`. An issue has a `type`, a `severity`
(`warning` or `notice`), a message for developers, and its place in the string
when that is known. Use `type` to write your own messages for users.

`isSuspicious` is true when there is at least one `warning`.

## What is left alone

Names and messages in other languages are normal, so these are not reported:

- Text in Arabic, Hebrew, Cyrillic, Greek, Chinese and other scripts
- Joiners that Persian, Hindi and emoji need, and line-break hints in Thai
- Real internationalized domains such as `münchen.de` and `россия.рф`

## Limits

- **No finding does not mean safe.** There is no list of bad sites, no network
  lookup and no file scan. Only names and addresses are checked, so a harmful
  file with an honest name passes.
- `lookalikeHost` works only for the domains in `trustedHosts`.
- Lookalikes are limited to characters that resemble ASCII. Accented letters,
  such as `é` for `e`, and typing slips, such as `gogle.com`, are not found.
- There is no public suffix list. A label of `a.github.io` that opens
  `github.io` counts as the same site.
- Some honest text is reported. `IFNα` mixes Latin and Greek in one word, and
  the label `ASP.NET` reads as a domain.
- `checkFileName` does not remove path parts such as `../`. Do that before you
  save a file.

## Data

Lookalikes come from Unicode's `confusables.txt`, version 18.0.0. See
`LICENSE-UNICODE`. To update them, see `tool/generate_confusables.dart`.

## License

MIT, with Unicode data under the Unicode License v3.
