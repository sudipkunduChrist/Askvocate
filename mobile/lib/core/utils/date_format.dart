/// Short human-readable date such as `21 Dec 2026` for epoch milliseconds.
/// Returns an empty string for missing timestamps.
String formatShortDate(int millisecondsSinceEpoch) {
  if (millisecondsSinceEpoch <= 0) return '';
  final date = DateTime.fromMillisecondsSinceEpoch(millisecondsSinceEpoch);
  const months = [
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
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
