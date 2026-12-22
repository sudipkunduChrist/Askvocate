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

/// Local clock time such as `9:15 PM` (matches the chat bubble timestamps
/// stored by the legacy Android app).
String formatClockTime(DateTime date) {
  final hour12 = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';
  return '$hour12:$minute $period';
}
