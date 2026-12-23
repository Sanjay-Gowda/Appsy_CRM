/// Adds India's country code to 10-digit numbers, including ones starting 91.
String internationalPhone(String input) {
  final d = input.replaceAll(RegExp(r'[^0-9]'), '');
  return d.length == 10 ? '91$d' : d;
}
