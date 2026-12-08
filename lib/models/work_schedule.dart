/// Business time is evaluated in Sri Lanka time, independently of device zone.
class WorkSchedule {
  static const offset = Duration(hours: 5, minutes: 30);
  static DateTime local(DateTime instant) => instant.toUtc().add(offset);
  static DateTime date(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day);

  static List<(int, int)> windows(DateTime day) => switch (day.weekday) {
    DateTime.sunday => const [],
    DateTime.saturday => const [(8 * 60, 10 * 60), (10 * 60 + 15, 13 * 60)],
    _ => const [
      (8 * 60, 10 * 60),
      (10 * 60 + 15, 12 * 60 + 30),
      (13 * 60 + 5, 15 * 60),
      (15 * 60 + 10, 17 * 60),
    ],
  };

  static Duration capacity(DateTime day) => Duration(
    minutes: windows(day)
        .fold(0, (total, window) => total + window.$2 - window.$1),
  );

  static DateTime addWorkingDays(DateTime day, int days) {
    var result = date(day);
    while (days > 0) {
      result = result.add(const Duration(days: 1));
      if (windows(result).isNotEmpty) days--;
    }
    return result;
  }

  static DateTime atMinute(DateTime day, int minute) =>
      date(day).add(Duration(minutes: minute)).subtract(offset);

  static bool canSetDeadlineOn(DateTime day, DateTime now) {
    final hours = windows(day);
    return hours.isNotEmpty && atMinute(day, hours.last.$2).isAfter(now);
  }

  static List<int> deadlineMinutes(DateTime day, DateTime now) {
    final hours = windows(day);
    if (hours.isEmpty) return [];
    return [
      for (final (start, end) in hours)
        for (var minute = start; minute < end; minute++)
          if (atMinute(day, minute).isAfter(now)) minute,
      if (atMinute(day, hours.last.$2).isAfter(now)) hours.last.$2,
    ];
  }

  static bool isValidDeadline(DateTime deadline, DateTime now) {
    if (!deadline.isAfter(now)) return false;
    final wall = local(deadline);
    final hours = windows(wall);
    final minute = wall.hour * 60 + wall.minute;
    return hours.any((window) => minute >= window.$1 && minute < window.$2) ||
        (hours.isNotEmpty &&
            deadline.isAtSameMomentAs(atMinute(wall, hours.last.$2)));
  }

  static DateTime officeClose(DateTime day) {
    var workDay = date(day);
    var hours = windows(workDay);
    while (hours.isEmpty) {
      workDay = workDay.add(const Duration(days: 1));
      hours = windows(workDay);
    }
    return atMinute(workDay, hours.last.$2);
  }

  static bool isWorking(DateTime instant) {
    final wall = local(instant);
    final minute = wall.hour * 60 + wall.minute;
    return windows(wall)
        .any((window) => minute >= window.$1 && minute < window.$2);
  }

  static Duration between(DateTime start, DateTime end, {DateTime? day}) {
    if (!end.isAfter(start)) return Duration.zero;
    final startUtc = start.toUtc();
    final endUtc = end.toUtc();
    var current = day == null ? date(local(startUtc)) : date(day);
    final last = day == null ? date(local(endUtc)) : current;
    var result = Duration.zero;
    while (!current.isAfter(last)) {
      for (final (from, until) in windows(current)) {
        final windowStart = current
            .add(Duration(minutes: from))
            .subtract(offset);
        final windowEnd = current
            .add(Duration(minutes: until))
            .subtract(offset);
        final lower = startUtc.isAfter(windowStart) ? startUtc : windowStart;
        final upper = endUtc.isBefore(windowEnd) ? endUtc : windowEnd;
        if (upper.isAfter(lower)) result += upper.difference(lower);
      }
      current = current.add(const Duration(days: 1));
    }
    return result;
  }

  static String format(Duration duration) {
    final minutes = duration.inMinutes;
    if (minutes < 60) return '${minutes}m';
    final rest = minutes % 60;
    return '${minutes ~/ 60}h${rest == 0 ? '' : ' ${rest}m'}';
  }
}
