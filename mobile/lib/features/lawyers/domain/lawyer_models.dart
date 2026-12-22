import 'package:flutter/foundation.dart';

import '../../../core/utils/name_initials.dart';

String _text(Object? value) {
  if (value == null) return '';
  final text = value.toString().trim();
  return text == 'null' || text.toLowerCase() == 'nan' ? '' : text;
}

double _double(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(_text(value)) ?? 0;
}

int _int(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse(_text(value)) ?? 0;
}

int _yearsFromExperienceLevel(String level) {
  final match = RegExp(r'\d+').firstMatch(level);
  return match == null ? 0 : int.tryParse(match.group(0)!) ?? 0;
}

/// One advocate returned by the AI matching service (`POST /recommend`).
@immutable
class RecommendedLawyer {
  const RecommendedLawyer({
    required this.id,
    required this.name,
    required this.city,
    required this.primaryPractice,
    required this.secondaryPractice,
    required this.experienceLevel,
    required this.yearsExperience,
    required this.rating,
    required this.consultationFee,
    required this.matchType,
  });

  final String id;
  final String name;
  final String city;
  final String primaryPractice;
  final String secondaryPractice;
  final String experienceLevel;
  final int yearsExperience;
  final double rating;
  final int consultationFee;
  final String matchType;

  String get displayName => name.isEmpty ? 'Advocate' : name;
  String get initials => nameInitials(displayName);
  String get experienceLabel =>
      experienceLevel.isNotEmpty ? experienceLevel : '$yearsExperience yrs exp';

  /// Snapshot shape stored in search history / saved searches.
  Map<String, dynamic> toHistoryLawyerJson() => {
        'id': id,
        'advocate_name': name,
        'practice_area_primary': primaryPractice,
        'city': city,
        'experience_level': experienceLevel,
        'profile_rating': rating,
        'consultation_fee_inr': consultationFee,
      };

  factory RecommendedLawyer.fromJson(Map<String, dynamic> json) {
    final experienceLevel = _text(json['experience_level']);
    return RecommendedLawyer(
      id: _text(json['id']),
      name: _text(json['advocate_name']).isEmpty
          ? 'Advocate'
          : _text(json['advocate_name']),
      city: _text(json['city']),
      primaryPractice: _text(json['practice_area_primary']).isEmpty
          ? 'Legal practice'
          : _text(json['practice_area_primary']),
      secondaryPractice: _text(json['practice_area_secondary']),
      experienceLevel: experienceLevel,
      yearsExperience: _yearsFromExperienceLevel(experienceLevel),
      rating: _double(json['profile_rating']),
      consultationFee: _int(json['consultation_fee_inr']),
      matchType: _text(json['match_type']),
    );
  }
}

sealed class LawyerMatchResult {
  const LawyerMatchResult({required this.query});

  final String query;
}

class LawyerMatchSuccess extends LawyerMatchResult {
  const LawyerMatchSuccess({
    required super.query,
    required this.detectedDomain,
    required this.classificationReason,
    required this.lawyers,
  });

  final String detectedDomain;
  final String classificationReason;
  final List<RecommendedLawyer> lawyers;
}

class LawyerMatchClarification extends LawyerMatchResult {
  const LawyerMatchClarification({
    required super.query,
    required this.question,
  });

  final String question;
}

/// Full advocate profile returned by `GET /lawyers/{record_id}`.
@immutable
class LawyerProfile {
  const LawyerProfile({
    required this.recordId,
    required this.name,
    required this.gender,
    required this.designation,
    required this.barCouncil,
    required this.enrollmentNumber,
    required this.enrollmentDate,
    required this.advocateStatus,
    required this.yearsExperience,
    required this.state,
    required this.district,
    required this.city,
    required this.pincode,
    required this.primaryCourt,
    required this.otherCourts,
    required this.primaryPracticeArea,
    required this.secondaryPracticeAreas,
    required this.practiceType,
    required this.firm,
    required this.barMembership,
    required this.lawDegree,
    required this.lawSchool,
    required this.languages,
    required this.consultationMode,
    required this.availability,
    required this.email,
    required this.phone,
    required this.officeAddress,
    required this.rating,
    required this.consultationFee,
    required this.casesHandled,
    required this.verificationStatus,
    required this.experienceLevel,
  });

  final String recordId;
  final String name;
  final String gender;
  final String designation;
  final String barCouncil;
  final String enrollmentNumber;
  final String enrollmentDate;
  final String advocateStatus;
  final int yearsExperience;
  final String state;
  final String district;
  final String city;
  final String pincode;
  final String primaryCourt;
  final String otherCourts;
  final String primaryPracticeArea;
  final String secondaryPracticeAreas;
  final String practiceType;
  final String firm;
  final String barMembership;
  final String lawDegree;
  final String lawSchool;
  final String languages;
  final String consultationMode;
  final String availability;
  final String email;
  final String phone;
  final String officeAddress;
  final double rating;
  final int consultationFee;
  final int casesHandled;
  final String verificationStatus;
  final String experienceLevel;

  String get displayName => name.isEmpty ? 'Advocate' : name;
  String get initials => nameInitials(displayName);
  bool get isVerified => verificationStatus.toLowerCase() == 'verified';

  String get location =>
      [city, state].where((part) => part.isNotEmpty).join(', ');

  String get bio {
    final area = primaryPracticeArea.isNotEmpty ? primaryPracticeArea : 'law';
    final experience = yearsExperience > 0
        ? ' with $yearsExperience years of experience'
        : '';
    return '$displayName practices in $area$experience.';
  }

  factory LawyerProfile.fromJson(Map<String, dynamic> json) {
    final experienceLevel = _text(json['experience_level']);
    final years = _int(json['years_of_experience']);
    return LawyerProfile(
      recordId: _text(json['record_id']),
      name: _text(json['advocate_name']).isEmpty
          ? 'Advocate'
          : _text(json['advocate_name']),
      gender: _text(json['gender']),
      designation: _text(json['designation']),
      barCouncil: _text(json['bar_council']),
      enrollmentNumber: _text(json['enrollment_number']),
      enrollmentDate: _text(json['enrollment_date']),
      advocateStatus: _text(json['advocate_status']),
      yearsExperience:
          years > 0 ? years : _yearsFromExperienceLevel(experienceLevel),
      state: _text(json['state']),
      district: _text(json['district']),
      city: _text(json['city']),
      pincode: _text(json['pincode']),
      primaryCourt: _text(json['primary_court']),
      otherCourts: _text(json['other_practice_courts']),
      primaryPracticeArea: _text(json['practice_area_primary']),
      secondaryPracticeAreas: _text(json['practice_area_secondary']),
      practiceType: _text(json['practice_type']),
      firm: _text(json['organisation_or_firm']),
      barMembership: _text(json['bar_membership']),
      lawDegree: _text(json['law_degree']),
      lawSchool: _text(json['law_school']),
      languages: _text(json['languages']),
      consultationMode: _text(json['consultation_mode']),
      availability: _text(json['availability']),
      email: _text(json['email']),
      phone: _text(json['phone']),
      officeAddress: _text(json['office_address']),
      rating: _double(json['profile_rating']),
      consultationFee: _int(json['consultation_fee_inr']),
      casesHandled: _int(json['cases_handled_approx']),
      verificationStatus: _text(json['verification_status']),
      experienceLevel: experienceLevel,
    );
  }
}

/// Advocate snapshot embedded in a search history entry or saved search.
@immutable
class LawyerSnapshot {
  const LawyerSnapshot({
    required this.lawyerId,
    required this.name,
    required this.specialty,
    required this.location,
    required this.rating,
    required this.yearsExperience,
    required this.consultationFee,
  });

  final String lawyerId;
  final String name;
  final String specialty;
  final String location;
  final double rating;
  final int yearsExperience;
  final int consultationFee;

  String get initials => nameInitials(name);

  factory LawyerSnapshot.fromJson(Map<String, dynamic> json) {
    final experience = _text(json['experience_level']);
    final years = _yearsFromExperienceLevel(experience);
    return LawyerSnapshot(
      lawyerId: _text(json['id']),
      name: _text(json['advocate_name']).isEmpty
          ? (_text(json['name']).isEmpty ? 'Advocate' : _text(json['name']))
          : _text(json['advocate_name']),
      specialty: _text(json['practice_area_primary']).isNotEmpty
          ? _text(json['practice_area_primary'])
          : _text(json['specialization']),
      location: _text(json['city']).isNotEmpty
          ? _text(json['city'])
          : _text(json['location']),
      rating: _double(json['profile_rating']) != 0
          ? _double(json['profile_rating'])
          : _double(json['rating']),
      yearsExperience: years,
      consultationFee: _int(json['consultation_fee_inr']),
    );
  }
}

int _timestampMillis(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed.millisecondsSinceEpoch;
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

List<LawyerSnapshot> _parseLawyers(Object? raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((item) => LawyerSnapshot.fromJson(Map<String, dynamic>.from(item)))
      .toList();
}

@immutable
class SearchHistoryEntry {
  const SearchHistoryEntry({
    required this.id,
    required this.query,
    required this.detectedDomain,
    required this.classificationReason,
    required this.needsClarification,
    required this.clarificationQuestion,
    required this.lawyers,
    required this.createdAtMillis,
  });

  final String id;
  final String query;
  final String detectedDomain;
  final String classificationReason;
  final bool needsClarification;
  final String clarificationQuestion;
  final List<LawyerSnapshot> lawyers;
  final int createdAtMillis;

  String get domainLabel =>
      detectedDomain.isEmpty ? 'Legal search' : detectedDomain;

  factory SearchHistoryEntry.fromJson(Map<String, dynamic> json) {
    return SearchHistoryEntry(
      id: _text(json['id']),
      query: _text(json['query']),
      detectedDomain: _text(json['detectedDomain']),
      classificationReason: _text(json['classificationReason']),
      needsClarification: json['needsClarification'] == true,
      clarificationQuestion: _text(json['clarificationQuestion']),
      lawyers: _parseLawyers(json['lawyers']),
      createdAtMillis: _timestampMillis(json['createdAt']),
    );
  }
}

@immutable
class SavedSearch {
  const SavedSearch({
    required this.id,
    required this.historyId,
    required this.name,
    required this.query,
    required this.detectedDomain,
    required this.lawyers,
    required this.createdAtMillis,
  });

  final String id;
  final String historyId;
  final String name;
  final String query;
  final String detectedDomain;
  final List<LawyerSnapshot> lawyers;
  final int createdAtMillis;

  String get domainLabel =>
      detectedDomain.isEmpty ? 'Saved search' : detectedDomain;

  factory SavedSearch.fromJson(Map<String, dynamic> json) {
    final detectedDomain = _text(json['detectedDomain']).isNotEmpty
        ? _text(json['detectedDomain'])
        : _text(json['practiceArea']);
    final query = _text(json['query']);
    final name = _text(json['name']);
    return SavedSearch(
      id: _text(json['id']),
      historyId: _text(json['historyId']),
      name: name.isNotEmpty ? name : query,
      query: query,
      detectedDomain: detectedDomain,
      lawyers: _parseLawyers(json['lawyers']),
      createdAtMillis: _timestampMillis(json['createdAt']),
    );
  }
}
