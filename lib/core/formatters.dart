import 'package:intl/intl.dart';

final NumberFormat _compact = NumberFormat.compact();
final NumberFormat _integer = NumberFormat.decimalPattern();
final DateFormat _dateTime = DateFormat('yyyy-MM-dd HH:mm:ss');
final DateFormat _dateTimeShort = DateFormat('MMM d, HH:mm');
final DateFormat _clock = DateFormat('HH:mm');

String formatCompactCount(num? value) {
  if (value == null) return '0';
  if (value.abs() < 1000) return value.round().toString();
  return _compact.format(value);
}

String formatInt(num? value) {
  if (value == null) return '0';
  return _integer.format(value.round());
}

String formatPercent(num? value, {int digits = 1}) {
  if (value == null) return '0%';
  return '${(value * 100).toStringAsFixed(digits)}%';
}

String formatRatioPercent(num? part, num? total, {int digits = 1}) {
  if (part == null || total == null || total <= 0) return '0%';
  return formatPercent(part / total, digits: digits);
}

String formatDurationShort(Duration? duration) {
  if (duration == null || duration <= Duration.zero) return '0s';
  final days = duration.inDays;
  final hours = duration.inHours % 24;
  final minutes = duration.inMinutes % 60;
  final seconds = duration.inSeconds % 60;
  if (days > 0) return '${days}d ${hours}h';
  if (hours > 0) return '${hours}h ${minutes}m';
  if (minutes > 0) return '${minutes}m ${seconds}s';
  return '${seconds}s';
}

String formatDurationMillis(num? milliseconds) {
  if (milliseconds == null || milliseconds <= 0) return '0s';
  return formatDurationShort(Duration(milliseconds: milliseconds.round()));
}

String formatProcessingTime(num? seconds) {
  if (seconds == null || seconds <= 0) return '0 ms';
  final milliseconds = seconds * 1000;
  if (milliseconds < 1000) return '${milliseconds.toStringAsFixed(0)} ms';
  return '${seconds.toStringAsFixed(2)} s';
}

String formatBytes(num? bytes) {
  if (bytes == null || bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(value >= 100 || unit == 0 ? 0 : 1)} ${units[unit]}';
}

DateTime? tryParseDate(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  final text = value.toString().trim();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text)?.toLocal();
}

String formatDateTime(DateTime? value, {bool short = false}) {
  if (value == null) return 'unknown';
  return short ? _dateTimeShort.format(value) : _dateTime.format(value);
}

String formatClock(DateTime? value) {
  if (value == null) return '--:--';
  return _clock.format(value);
}

String formatRelative(DateTime? value) {
  if (value == null) return 'never';
  final now = DateTime.now();
  final difference = now.difference(value);
  if (difference.isNegative) return 'just now';
  if (difference.inSeconds < 60) return 'just now';
  if (difference.inMinutes < 60) return '${difference.inMinutes} min ago';
  if (difference.inHours < 24) return '${difference.inHours} h ago';
  if (difference.inDays < 7) return '${difference.inDays} d ago';
  return formatDateTime(value, short: true);
}

String formatClockFromDayMillis(num? millis) {
  final value = (millis ?? 0).round();
  final minutes = value ~/ 60000;
  final hour = (minutes ~/ 60) % 24;
  final minute = minutes % 60;
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

int dayMillisFromClock(int hour, int minute) => (hour * 60 + minute) * 60000;

String displayDomain(String? name) {
  if (name == null) return '';
  final trimmed = name.trim();
  if (trimmed.endsWith('.')) {
    return trimmed.substring(0, trimmed.length - 1);
  }
  return trimmed;
}
