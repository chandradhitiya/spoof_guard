import 'package:spoof_guard/spoof_guard.dart';

void main() {
  // Shows on screen as "invoiceexe.pdf", but it is a program.
  final file = checkFileName('invoice\u202Efdp.exe');
  print(file.isSuspicious); // true
  print(file.displayName); // invoice[U+202E]fdp.exe
  print(file.extension); // exe

  // The first "а" is Cyrillic.
  final link = checkLink(
    'https://p\u0430ypal.com/login',
    label: 'paypal.com',
    trustedHosts: ['paypal.com'],
  );
  link.issues.forEach(print);

  print(checkText('Hello\u200B there').issues);
}
