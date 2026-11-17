/// Three-day horizon for dineout table bookings (today + next 2 days).
class DiningDate {
  const DiningDate({
    required this.offset,
    required this.dayLabel,
    required this.dateLabel,
    required this.isoDate,
  });

  /// 0 = today, 1 = tomorrow, 2 = day after tomorrow.
  final int offset;

  /// 'Today' | 'Tomorrow' | weekday name (e.g. 'Wed').
  final String dayLabel;

  /// '17 Nov'.
  final String dateLabel;

  /// ISO 'yyyy-MM-dd'.
  final String isoDate;

  /// 'Today · 17 Nov' for compact chip / summary lines.
  String get chipLabel => '$dayLabel · $dateLabel';
}

const _weekdaysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// The three bookable dates (today, tomorrow, day after tomorrow).
List<DiningDate> threeDays({DateTime? now}) {
  final base = now ?? DateTime.now();
  return [
    for (var i = 0; i < 3; i++)
      DiningDate(
        offset: i,
        dayLabel: i == 0
            ? 'Today'
            : (i == 1
                  ? 'Tomorrow'
                  : _weekdaysShort[base.add(Duration(days: i)).weekday - 1]),
        dateLabel: _format(base.add(Duration(days: i))),
        isoDate: _iso(base.add(Duration(days: i))),
      ),
  ];
}

String _format(DateTime d) => '${d.day} ${_months[d.month - 1]}';

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
