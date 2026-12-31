import 'package:aghmanager/core/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatDurationShort', () {
    test('formats seconds, minutes, hours and days', () {
      expect(formatDurationShort(const Duration(seconds: 45)), '45s');
      expect(
        formatDurationShort(const Duration(minutes: 2, seconds: 5)),
        '2m 5s',
      );
      expect(
        formatDurationShort(const Duration(hours: 3, minutes: 12)),
        '3h 12m',
      );
      expect(formatDurationShort(const Duration(days: 2, hours: 4)), '2d 4h');
    });

    test('handles zero and negative durations', () {
      expect(formatDurationShort(Duration.zero), '0s');
      expect(formatDurationShort(const Duration(seconds: -5)), '0s');
    });
  });

  test('formatProcessingTime switches between ms and seconds', () {
    expect(formatProcessingTime(0.012), '12 ms');
    expect(formatProcessingTime(1.5), '1.50 s');
  });

  test('formatBytes uses binary units', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(1024), '1.0 KB');
    expect(formatBytes(4194304), '4.0 MB');
  });

  test('displayDomain strips the trailing dot', () {
    expect(displayDomain('example.org.'), 'example.org');
    expect(displayDomain(''), '');
    expect(displayDomain(null), '');
  });

  test('schedule clock helpers round-trip', () {
    expect(dayMillisFromClock(9, 30), 34200000);
    expect(formatClockFromDayMillis(34200000), '09:30');
    expect(formatClockFromDayMillis(86340000), '23:59');
  });

  test('formatRatioPercent guards against division by zero', () {
    expect(formatRatioPercent(5, 0), '0%');
    expect(formatRatioPercent(1, 4), '25.0%');
  });
}
