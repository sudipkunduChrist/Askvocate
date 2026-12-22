import 'package:askvocate/core/utils/name_initials.dart';
import 'package:askvocate/features/home/data/home_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SampleHomeRepository', () {
    test('returns the legacy sample home feed', () async {
      final feed = await const SampleHomeRepository().fetchFeed();

      expect(feed.categories.map((c) => c.name), [
        'All',
        'Business',
        'Criminal',
        'Family',
        'Property',
        'Corporate',
      ]);
      expect(feed.topLawyers, hasLength(5));
      expect(feed.topLawyers.first.name, 'Adv. Anjali Sharma');
      expect(feed.topLawyers.first.specialty, 'Corporate Law');
      expect(feed.upcomingAppointments, hasLength(2));
      expect(feed.upcomingAppointments.first.status, 'Confirmed');
      expect(feed.insights.map((i) => i.title), [
        'Know Your Rights',
        'Legal Process Guide',
        'Cyber Crime Laws',
      ]);
    });

    test('every category filters to at least one sample lawyer', () {
      final lawyers = sampleHomeFeed.topLawyers;
      for (final category in sampleHomeFeed.categories) {
        if (category.name == 'All') continue;
        final matches = lawyers.where(
          (l) => l.specialty.toLowerCase().contains(category.name.toLowerCase()),
        );
        expect(matches, isNotEmpty, reason: 'category ${category.name}');
      }
    });
  });

  group('nameInitials', () {
    test('skips advocate titles and takes two initials', () {
      expect(nameInitials('Adv. Anjali Sharma'), 'AS');
      expect(nameInitials('Adv. Vikram Malhotra'), 'VM');
      expect(nameInitials('Dr. Meera Nair'), 'MN');
    });

    test('handles single names and blanks', () {
      expect(nameInitials('Asha'), 'A');
      expect(nameInitials('   '), '?');
    });
  });
}
