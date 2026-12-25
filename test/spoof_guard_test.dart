import 'package:spoof_guard/spoof_guard.dart';
import 'package:spoof_guard/src/punycode.dart';
import 'package:test/test.dart';

void main() {
  group('checkFileName', () {
    test('finds a right-to-left override that fakes the extension', () {
      final r = checkFileName('invoice\u202Efdp.exe');
      expect(r.has(SpoofIssueType.directionControl), isTrue);
      expect(r.isSuspicious, isTrue);
      expect(r.extension, 'exe');
      expect(r.displayName, 'invoice[U+202E]fdp.exe');
    });

    for (final name in [
      'invoice.pdf.exe',
      'Invoice.PDF.EXE',
      'invoice.pdf .exe',
      'invoice.pdf.exe. ',
      'photo.jpg.apk',
      'notes.txt.js',
      'invoice.pdf.e\u200Bxe',
    ]) {
      test('finds the program behind "$name"', () {
        final r = checkFileName(name);
        expect(r.has(SpoofIssueType.disguisedExtension), isTrue);
        expect(r.isExecutable, isTrue);
      });
    }

    test('finds padding that pushes the extension out of view', () {
      final r = checkFileName('invoice.pdf${' ' * 60}.exe');
      expect(r.has(SpoofIssueType.paddedName), isTrue);
      expect(r.has(SpoofIssueType.disguisedExtension), isTrue);
    });

    test('says that an honest program is executable, not suspicious', () {
      final r = checkFileName('setup.exe');
      expect(r.isExecutable, isTrue);
      expect(r.isSuspicious, isFalse);
    });

    for (final name in [
      'report.pdf',
      'backup.2026.12.25.tar.gz',
      'v1.2.pdf',
      'README',
      '.gitignore',
      'отчет_final.pdf',
      'الفاتورة.pdf',
      'חשבונית 2026.pdf',
      '請求書.pdf',
      'रिपोर्ट.pdf',
      'café menu.docx',
      'team 👨‍👩‍👧 photo ❤️.jpg',
      '',
    ]) {
      test('accepts "$name"', () {
        expect(checkFileName(name).issues, isEmpty);
      });
    }
  });

  group('checkLink', () {
    void finds(SpoofIssueType type, String url,
        {String? label, List<String> trusted = const [], String? host}) {
      test('finds ${type.name} in $url', () {
        final r = checkLink(url, label: label, trustedHosts: trusted);
        expect(r.has(type), isTrue, reason: '${r.host} ${r.issues}');
        if (host != null) expect(r.host, host);
      });
    }

    finds(SpoofIssueType.mixedAlphabets, 'https://p\u0430ypal.com');
    finds(SpoofIssueType.mixedAlphabets, 'https://xn--pypal-4ve.com',
        host: 'p\u0430ypal.com');
    finds(SpoofIssueType.mixedAlphabets, 'https://p%D0%B0ypal.com');
    finds(SpoofIssueType.lookalikeAlphabet, 'https://xn--80ak6aa92e.com',
        host: 'аррӏе.com');
    finds(SpoofIssueType.lookalikeHost, 'https://rnicrosoft.com',
        trusted: ['microsoft.com']);
    finds(SpoofIssueType.lookalikeHost, 'https://login.paypa1.com',
        trusted: ['paypal.com']);
    finds(SpoofIssueType.lookalikeHost, 'https://paypal.com.example.net',
        trusted: ['paypal.com']);
    finds(SpoofIssueType.userInfo, 'https://google.com@evil.example',
        host: 'evil.example');
    finds(SpoofIssueType.userInfo, 'https://google.com:80@evil.example/x',
        host: 'evil.example');
    finds(SpoofIssueType.labelMismatch, 'https://evil.example',
        label: 'https://mybank.com/login');
    finds(SpoofIssueType.labelMismatch, 'https://evil.example',
        label: 'www.mybank.com');
    finds(SpoofIssueType.labelMismatch, 'https://evil.example',
        label: 'mybank.com');
    finds(SpoofIssueType.ipAddressHost, 'http://192.168.1.10/login');
    finds(SpoofIssueType.ipAddressHost, 'http://2130706433/');
    finds(SpoofIssueType.ipAddressHost, 'http://[::1]:8080/', host: '[::1]');
    finds(SpoofIssueType.dangerousScheme, 'javascript:alert(1)');
    finds(SpoofIssueType.dangerousScheme, ' java\nscript:alert(1)');
    finds(SpoofIssueType.dangerousScheme, 'DATA:text/html,x');
    finds(SpoofIssueType.hiddenCharacter, 'https://exam\u200Bple.com');
    finds(SpoofIssueType.malformedLink, 'https://');
    finds(SpoofIssueType.malformedLink, 'https://a%FFb.com');
    finds(SpoofIssueType.malformedLink, 'https://[::1');

    test('reads a backslash the way browsers do', () {
      expect(checkLink(r'https://good.example\@evil.example').host,
          'good.example');
      expect(checkLink(r'https:\\evil.example\x').host, 'evil.example');
    });

    test('folds full-width characters', () {
      expect(checkLink('https://ｅｘａｍｐｌｅ。com').host, 'example.com');
    });

    for (final (url, label) in [
      ('https://example.com/a?b=c#d', null),
      ('example.com', null),
      ('example.com:8080/x', null),
      ('localhost:3000', null),
      ('http://localhost:3000', null),
      ('mailto:someone@example.com', 'someone@example.com'),
      ('tel:+123456', null),
      ('https://example.com/user@name', null),
      ('https://münchen.de', null),
      ('https://xn--mnchen-3ya.de', 'münchen.de'),
      ('https://россия.рф', null),
      ('https://оса.рф', null),
      ('https://日本語.jp', null),
      ('https://sınır.com', null),
      ('https://www.example.com/page', 'example.com'),
      ('https://docs.example.com', 'example.com'),
      ('https://example.com', 'https://EXAMPLE.com/long/path'),
      ('https://example.com/f', 'report.pdf'),
      ('https://nodejs.org', 'Node.js'),
      ('https://example.com', 'Click here. Thanks'),
    ]) {
      test('accepts $url with label $label', () {
        final r = checkLink(url, label: label, trustedHosts: ['paypal.com']);
        expect(r.issues, isEmpty);
      });
    }

    test('accepts trusted hosts and their subdomains', () {
      for (final h in ['microsoft.com', 'login.microsoft.com']) {
        expect(
            checkLink('https://$h', trustedHosts: ['microsoft.com', 'x.com'])
                .issues,
            isEmpty);
      }
    });
  });

  group('checkText', () {
    test('finds overrides, zero-width characters and hidden tags', () {
      for (final s in [
        'a\u202Eb',
        'pass\u200Bword',
        'a\u200Db',
        'x\u3164',
        'hi\u{E0041}\u{E0042}',
        'a\uFE01\uFE02',
        '\u{1F3F4}${String.fromCharCodes(List.filled(40, 0xE0061))}\u{E007F}',
      ]) {
        expect(checkText(s).isSuspicious, isTrue, reason: revealHidden(s));
      }
    });

    test('finds a word that mixes alphabets, with its place', () {
      final issue = checkText('your p\u0430ssword').issues.single;
      expect(issue.type, SpoofIssueType.mixedAlphabets);
      expect((issue.start, issue.end), (5, 13));
    });

    test('gives offsets in UTF-16 units', () {
      const text = '😀\u200Bx';
      final issue = checkText(text).issues.single;
      expect(text.substring(issue.start!, issue.end!), '\u200B');
    });

    for (final text in [
      'Plain text\nwith lines\tand tabs.',
      'می\u200Cخواهم', // Persian needs the non-joiner.
      'क्\u200Dष', // Hindi can use the joiner.
      'ภาษา\u200Bไทย', // Thai can mark line breaks.
      '👩🏽‍💻 👨‍👩‍👧 🏳️‍🌈 ❤️ 1️⃣',
      '🏴\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F}',
      'Привет, how are you?',
      'Ελλάδα and France',
      '5 µm, 10 kΩ',
      '葛\u{E0100}城市',
    ]) {
      test('accepts "$text"', () => expect(checkText(text).issues, isEmpty));
    }

    test('only notes marks that right-to-left text uses', () {
      final r = checkText('שלום\u200F!');
      expect(r.has(SpoofIssueType.directionControl), isTrue);
      expect(r.isSuspicious, isFalse);
    });

    test('removes and reveals what it reports', () {
      const s = 'a\u202Eb\u{E0041}c';
      expect(removeHidden(s), 'abc');
      expect(revealHidden(s), 'a[U+202E]b[U+E0041]c');
      expect(checkText(removeHidden(s)).issues, isEmpty);
    });

    test('handles broken surrogates', () {
      expect(() => checkText('a\uD800b\uDC00'), returnsNormally);
    });
  });

  test('lookalikeSkeleton makes lookalikes equal', () {
    expect(lookalikeSkeleton('p\u0430ypal'), lookalikeSkeleton('paypal'));
    expect(lookalikeSkeleton('paypal'), isNot(lookalikeSkeleton('paypel')));
  });

  test('decodePunycode handles RFC 3492 samples and bad input', () {
    expect(decodePunycode('mnchen-3ya'), 'münchen');
    expect(decodePunycode('ihqwcrb4cv8a8dqg056pqjye'), '他们为什么不说中文');
    expect(decodePunycode('3B-ww4c5e180e575a65lsy2b'), '3年B組金八先生');
    expect(decodePunycode('99999999999'), isNull);
    expect(decodePunycode('a-!'), isNull);
  });
}
