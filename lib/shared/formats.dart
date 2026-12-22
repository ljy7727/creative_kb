import 'package:intl/intl.dart';

/// 列表里的时间：今天显示时刻，昨天写「昨天」，今年省略年份。
String friendlyTime(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final clock = DateFormat('HH:mm').format(time);
  final days = DateTime(
    current.year,
    current.month,
    current.day,
  ).difference(DateTime(time.year, time.month, time.day)).inHours;
  // 用小时四舍五入成天，避开夏令时切换日的 23/25 小时。
  return switch ((days / 24).round()) {
    0 => '今天 $clock',
    1 => '昨天 $clock',
    _ when time.year == current.year => DateFormat('M月d日 HH:mm').format(time),
    _ => DateFormat('yyyy年M月d日').format(time),
  };
}

/// 完整时间，用于详情页。
String fullTime(DateTime time) => DateFormat('yyyy-MM-dd HH:mm').format(time);

/// 没有标题时用正文首个非空行代替。
String firstLine(String text, {required String fallback, int max = 24}) {
  for (final raw in text.split('\n')) {
    final line = raw.replaceFirst(RegExp(r'^[#>\-*\s]+'), '').trim();
    if (line.isEmpty) continue;
    final runes = line.runes;
    return runes.length > max
        ? '${String.fromCharCodes(runes.take(max))}…'
        : line;
  }
  return fallback;
}

/// 大数字按中文习惯显示：12345 → 1.2万。
String compactNumber(num value) {
  String trim(double number) {
    final text = number.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  if (value.abs() >= 1e8) return '${trim(value / 1e8)}亿';
  if (value.abs() >= 1e4) return '${trim(value / 1e4)}万';
  return NumberFormat.decimalPattern().format(value);
}
