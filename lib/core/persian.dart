const _fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

/// Converts any western digits inside [v] to Persian digits.
String fa(Object? v) {
  final s = '$v';
  final b = StringBuffer();
  for (final ch in s.runes) {
    if (ch >= 48 && ch <= 57) {
      b.write(_fa[ch - 48]);
    } else {
      b.writeCharCode(ch);
    }
  }
  return b.toString();
}

/// 12345 -> ۱۲٬۳۴۵
String faNum(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('٬');
    b.write(s[i]);
  }
  return fa('${n < 0 ? '-' : ''}$b');
}

String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// ISO-ish week key (Saturday-based week as used in Iran).
String weekKey(DateTime d) {
  final local = DateTime(d.year, d.month, d.day);
  // Dart: Monday=1 ... Sunday=7, Saturday=6. Days since last Saturday:
  final since = (local.weekday + 1) % 7;
  final start = local.subtract(Duration(days: since));
  return dayKey(start);
}
