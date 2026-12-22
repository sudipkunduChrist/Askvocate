/// Two-letter avatar initials for a person's display name, skipping titles
/// such as "Adv." — e.g. "Adv. Anjali Sharma" → "AS".
String nameInitials(String name) {
  final cleaned = name
      .replaceFirst(RegExp(r'^(adv\.?|dr\.?)\s+', caseSensitive: false), '')
      .trim();
  final parts = cleaned
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
}
