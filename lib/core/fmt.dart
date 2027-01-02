import 'package:intl/intl.dart';

const double kUsdRate = 575; // FCFA per USD, demo rate
final _n = NumberFormat.decimalPattern('en_US');
String fmtN(num n) => _n.format(n.round());
String compact(num n) => n >= 1e6
    ? '${(n / 1e6).toStringAsFixed(1).replaceAll('.0', '')}M'
    : n >= 1e4
        ? '${(n / 1e3).round()}K'
        : n >= 1e3
            ? '${(n / 1e3).toStringAsFixed(1).replaceAll('.0', '')}K'
            : '${n.round()}';
String mmss(num sec) {
  final s = sec.floor().clamp(0, 99999);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

String fmtDate(DateTime d) => DateFormat('EEE d MMM').format(d);
String fmtDay(DateTime d) => DateFormat('d MMM yyyy').format(d);
String fmtTime(DateTime d) => DateFormat('HH:mm').format(d);
/// A code in small groups, so it can be read out.
String inGroups(String code) => code.replaceAllMapped(RegExp(code.length == 9 ? '.{3}(?=.)' : '.{4}(?=.)'), (m) => '${m[0]}-');
String many(int n, String one, [String? more]) => '${fmtN(n)} ${n == 1 ? one : more ?? '${one}s'}';
String ago(DateTime t) {
  final m = DateTime.now().difference(t).inMinutes;
  if (m < 1) return 'just now';
  if (m < 60) return '$m min ago';
  if (m < 1440) return '${(m / 60).round()} h ago';
  return '${(m / 1440).round()} d ago';
}

/// Cameroon mobile numbers: 9 digits starting with 6. MTN: 650-654, 67x, 680-683. Orange: 655-659, 69x, 684-689.
bool validPhone(String input, String provider) {
  var d = input.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('237') && d.length == 12) d = d.substring(3);
  if (d.length != 9) return false;
  if (provider.startsWith('Orange')) return RegExp(r'^6(9|5[5-9]|8[4-9])').hasMatch(d);
  return RegExp(r'^6(7|5[0-4]|8[0-3])').hasMatch(d);
}

int hashStr(String s) {
  var h = 2166136261;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  return h;
}
