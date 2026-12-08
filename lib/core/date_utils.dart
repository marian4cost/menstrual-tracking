/// Calendar arithmetic deliberately avoids 24-hour durations across DST changes.
DateTime civilDate(DateTime value) =>
    DateTime(value.year, value.month, value.day);

DateTime addCivilDays(DateTime value, int days) => DateTime(
  value.year,
  value.month,
  value.day + days,
  value.hour,
  value.minute,
  value.second,
  value.millisecond,
  value.microsecond,
);

int civilDaysBetween(DateTime start, DateTime end) => DateTime.utc(
  end.year,
  end.month,
  end.day,
).difference(DateTime.utc(start.year, start.month, start.day)).inDays;

bool sameCivilDay(DateTime a, DateTime b) => civilDaysBetween(a, b) == 0;
