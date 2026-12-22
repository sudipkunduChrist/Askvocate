import 'package:flutter/foundation.dart';

import '../../../core/utils/name_initials.dart';

/// Everything the Home screen renders in one snapshot.
///
/// Backed by [SampleHomeRepository] until the backend exposes home-feed
/// endpoints; the shape is API-ready so swapping the data source leaves the UI
/// untouched.
@immutable
class HomeFeed {
  const HomeFeed({
    required this.categories,
    required this.topLawyers,
    required this.upcomingAppointments,
    required this.insights,
  });

  final List<LegalCategory> categories;
  final List<FeaturedLawyer> topLawyers;
  final List<HomeAppointment> upcomingAppointments;
  final List<LegalInsight> insights;
}

@immutable
class LegalCategory {
  const LegalCategory({required this.id, required this.name});

  final String id;
  final String name;
}

@immutable
class FeaturedLawyer {
  const FeaturedLawyer({
    required this.id,
    required this.name,
    required this.specialty,
    required this.rating,
    required this.reviewCount,
    required this.location,
    required this.bio,
    required this.yearsExperience,
    required this.isVerified,
    required this.consultationFee,
  });

  final String id;
  final String name;
  final String specialty;
  final double rating;
  final int reviewCount;
  final String location;
  final String bio;
  final int yearsExperience;
  final bool isVerified;
  final int consultationFee;

  String get initials => nameInitials(name);
}

@immutable
class HomeAppointment {
  const HomeAppointment({
    required this.id,
    required this.lawyerName,
    required this.date,
    required this.time,
    required this.type,
    required this.status,
  });

  final String id;
  final String lawyerName;
  final String date;
  final String time;

  /// `'Online'` or `'In-person'`.
  final String type;

  /// `'Confirmed'`, `'Pending'`, etc.
  final String status;

  String get initials => nameInitials(lawyerName);
}

@immutable
class LegalInsight {
  const LegalInsight({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
  });

  final String id;
  final String title;
  final String description;
  final String category;
}
