import 'dart:convert';
import 'dart:typed_data';

import 'package:askvocate/core/network/api_client.dart';
import 'package:askvocate/core/network/api_exception.dart';
import 'package:askvocate/core/network/token_store.dart';
import 'package:askvocate/features/lawyers/data/lawyer_discovery_repository.dart';
import 'package:askvocate/features/lawyers/data/search_collections_repository.dart';
import 'package:askvocate/features/lawyers/domain/lawyer_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.onFetch);

  final ResponseBody Function(RequestOptions options) onFetch;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, [int status = 200]) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

Map<String, dynamic> _bodyOf(RequestOptions options) {
  final data = options.data;
  if (data is Map) return Map<String, dynamic>.from(data);
  if (data is String) return jsonDecode(data) as Map<String, dynamic>;
  return <String, dynamic>{};
}

class _Harness {
  _Harness({
    required ResponseBody Function(RequestOptions) onBackend,
    required ResponseBody Function(RequestOptions) onAi,
  })  : backend = _FakeAdapter(onBackend),
        ai = _FakeAdapter(onAi) {
    final backendDio = Dio(BaseOptions(baseUrl: 'http://backend.test'))
      ..httpClientAdapter = backend;
    final aiDio = Dio(BaseOptions(baseUrl: 'http://ai.test'))
      ..httpClientAdapter = ai;
    api = ApiClient(
      tokenStore: InMemoryTokenStore('token'),
      backendDio: backendDio,
      aiDio: aiDio,
    );
  }

  final _FakeAdapter backend;
  final _FakeAdapter ai;
  late final ApiClient api;
}

Map<String, dynamic> _recommendation({
  bool needsClarification = false,
  String? clarificationQuestion,
  List<Map<String, dynamic>> lawyers = const [],
  String domain = 'Property & Land',
}) =>
    {
      'query': 'landlord deposit',
      'detected_domain': needsClarification ? 'Needs clarification' : domain,
      'classification_reason': 'Matched to property practice.',
      'needs_clarification': needsClarification,
      'clarification_question': clarificationQuestion ?? '',
      'recommended_lawyers': lawyers,
    };

final _recommendedLawyerJson = {
  'id': 'ADV-000001',
  'advocate_name': 'Adv. Nidhi Bose',
  'city': 'Raipur',
  'practice_area_primary': 'Property Law',
  'practice_area_secondary': 'Contract Law; Public Interest Litigation',
  'experience_level': '18 years',
  'profile_rating': 4.4,
  'consultation_fee_inr': 5000,
  'match_type': 'primary',
  'score': 1.5,
};

void main() {
  group('LawyerDiscoveryRepository.match', () {
    test('parses recommendations and records backend search history',
        () async {
      final harness = _Harness(
        onBackend: (_) => _json({'id': 'h1'}),
        onAi: (_) => _json(_recommendation(lawyers: [_recommendedLawyerJson])),
      );
      final repository = LawyerDiscoveryRepositoryImpl(api: harness.api);

      final result = await repository.match('My landlord won\'t return deposit');

      expect(result, isA<LawyerMatchSuccess>());
      final success = result as LawyerMatchSuccess;
      expect(success.detectedDomain, 'Property & Land');
      expect(success.lawyers, hasLength(1));
      final lawyer = success.lawyers.first;
      expect(lawyer.id, 'ADV-000001');
      expect(lawyer.name, 'Adv. Nidhi Bose');
      expect(lawyer.city, 'Raipur');
      expect(lawyer.primaryPractice, 'Property Law');
      expect(lawyer.experienceLevel, '18 years');
      expect(lawyer.yearsExperience, 18);
      expect(lawyer.rating, 4.4);
      expect(lawyer.consultationFee, 5000);
      expect(lawyer.initials, 'NB');

      // AI request contract.
      expect(harness.ai.requests.single.path, '/recommend');
      expect(_bodyOf(harness.ai.requests.single)['top_k'], 10);

      // History sync contract.
      final backendRequest = harness.backend.requests.single;
      expect(backendRequest.path, '/api/search-history');
      expect(backendRequest.method, 'POST');
      final body = _bodyOf(backendRequest);
      expect(body['query'], 'My landlord won\'t return deposit');
      expect(body['detectedDomain'], 'Property & Land');
      expect(body['needsClarification'], false);
      expect(
        body['clientEntryId'],
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-'
            r'[0-9a-f]{12}$',
          ),
        ),
      );
      expect(body['clientCreatedAt'], isA<int>());
      expect(
        body['clientCreatedAt'] as int,
        closeTo(DateTime.now().millisecondsSinceEpoch, 60000),
      );
      final lawyers = body['lawyers'] as List;
      expect(lawyers.single['advocate_name'], 'Adv. Nidhi Bose');
      expect(lawyers.single['profile_rating'], 4.4);
    });

    test('returns clarification question when the service needs context',
        () async {
      final harness = _Harness(
        onBackend: (_) => _json({'id': 'h1'}),
        onAi: (_) => _json(
          _recommendation(
            needsClarification: true,
            clarificationQuestion: 'Is this a traffic or criminal challan?',
          ),
        ),
      );
      final repository = LawyerDiscoveryRepositoryImpl(api: harness.api);

      final result = await repository.match('I got a challan, what do I do');

      expect(result, isA<LawyerMatchClarification>());
      expect(
        (result as LawyerMatchClarification).question,
        'Is this a traffic or criminal challan?',
      );
      final body = _bodyOf(harness.backend.requests.single);
      expect(body['needsClarification'], true);
      expect(
        body['clarificationQuestion'],
        'Is this a traffic or criminal challan?',
      );
    });

    test('history sync failures do not break a successful match', () async {
      final harness = _Harness(
        onBackend: (_) => _json({'error': 'server down'}, 500),
        onAi: (_) => _json(_recommendation(lawyers: [_recommendedLawyerJson])),
      );
      final repository = LawyerDiscoveryRepositoryImpl(api: harness.api);

      final result = await repository.match('landlord deposit dispute');
      expect(result, isA<LawyerMatchSuccess>());
    });

    test('maps AI service errors to friendly ApiException', () async {
      final harness = _Harness(
        onBackend: (_) => _json({}),
        onAi: (_) => _json({'detail': 'Advocate not found'}, 404),
      );
      final repository = LawyerDiscoveryRepositoryImpl(api: harness.api);

      expect(
        () => repository.match('landlord deposit dispute'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', 'Advocate not found')
              .having((e) => e.type, 'type', ApiErrorType.notFound),
        ),
      );
    });
  });

  group('LawyerDiscoveryRepository.fetchProfile', () {
    test('parses the dataset profile columns', () async {
      final harness = _Harness(
        onBackend: (_) => _json({}),
        onAi: (_) => _json({
          'record_id': 'ADV-000001',
          'advocate_name': 'Adv. Nidhi Bose',
          'gender': 'Female',
          'designation': 'Advocate / Senior Practitioner',
          'bar_council': 'Bar Council of Chhattisgarh',
          'enrollment_number': 'CG/30659/2006',
          'enrollment_date': '20-08-2006',
          'advocate_status': 'Practising',
          'years_of_experience': 18,
          'state': 'Chhattisgarh',
          'city': 'Raipur',
          'pincode': '728104',
          'primary_court': 'Chhattisgarh High Court',
          'other_practice_courts': 'District Court, Raipur',
          'practice_area_primary': 'Property Law',
          'practice_area_secondary': 'Contract Law; Public Interest Litigation',
          'practice_type': 'Chambers',
          'organisation_or_firm': 'Talwar Thakore & Associates',
          'bar_membership': 'State Bar Council Member',
          'law_degree': 'B.A. LL.B. (Hons.)',
          'law_school': 'University of Madras',
          'languages': 'English, Gujarati',
          'consultation_mode': 'Online',
          'availability': 'Not accepting new matters',
          'email': 'nidhi.bose@example.com',
          'phone': '-9639333495',
          'office_address': '775, Commercial Complex, Raipur',
          'profile_rating': 4.4,
          'consultation_fee_inr': 5000,
          'cases_handled_approx': 2301,
          'verification_status': 'Verified',
          'experience_level': '18 years',
        }),
      );
      final repository = LawyerDiscoveryRepositoryImpl(api: harness.api);

      final profile = await repository.fetchProfile('ADV-000001');

      expect(harness.ai.requests.single.path, '/lawyers/ADV-000001');
      expect(harness.ai.requests.single.method, 'GET');
      expect(profile.recordId, 'ADV-000001');
      expect(profile.displayName, 'Adv. Nidhi Bose');
      expect(profile.initials, 'NB');
      expect(profile.city, 'Raipur');
      expect(profile.location, 'Raipur, Chhattisgarh');
      expect(profile.yearsExperience, 18);
      expect(profile.rating, 4.4);
      expect(profile.consultationFee, 5000);
      expect(profile.casesHandled, 2301);
      expect(profile.isVerified, isTrue);
      expect(
        profile.bio,
        'Adv. Nidhi Bose practices in Property Law with 18 years of '
        'experience.',
      );
    });
  });

  group('SearchCollectionsRepository', () {
    test('lists and parses search history entries', () async {
      final harness = _Harness(
        onBackend: (_) => _json({
          'items': [
            {
              'id': 'h1',
              'query': 'My landlord won\'t return deposit',
              'detectedDomain': 'Property & Land',
              'classificationReason': 'Matched to property.',
              'needsClarification': false,
              'clarificationQuestion': '',
              'lawyers': [_recommendedLawyerJson],
              'createdAt': '2026-12-20T10:00:00Z',
            },
          ],
          'total': 1,
        }),
        onAi: (_) => _json({}),
      );
      final repository = SearchCollectionsRepositoryImpl(api: harness.api);

      final entries = await repository.listHistory();

      expect(harness.backend.requests.single.path, '/api/search-history');
      expect(entries, hasLength(1));
      final entry = entries.single;
      expect(entry.id, 'h1');
      expect(entry.query, 'My landlord won\'t return deposit');
      expect(entry.domainLabel, 'Property & Land');
      expect(entry.lawyers.single.name, 'Adv. Nidhi Bose');
      expect(entry.lawyers.single.yearsExperience, 18);
      expect(entry.createdAtMillis, greaterThan(0));
    });

    test('lists saved searches and supports save/delete endpoints', () async {
      final harness = _Harness(
        onBackend: (options) {
          if (options.path == '/api/saved-searches' && options.method == 'GET') {
            return _json({
              'items': [
                {
                  'id': 's1',
                  'historyId': 'h1',
                  'name': 'Tenant deposit',
                  'query': 'My landlord won\'t return deposit',
                  'practiceArea': 'Property & Land',
                  'detectedDomain': 'Property & Land',
                  'lawyers': [_recommendedLawyerJson],
                  'createdAt': 1766224800000,
                },
              ],
              'total': 1,
            });
          }
          return _json({});
        },
        onAi: (_) => _json({}),
      );
      final repository = SearchCollectionsRepositoryImpl(api: harness.api);

      final saved = await repository.listSaved();
      expect(saved, hasLength(1));
      expect(saved.single.historyId, 'h1');
      expect(saved.single.domainLabel, 'Property & Land');
      expect(saved.single.lawyers.single.lawyerId, 'ADV-000001');

      await repository.saveSearch('h1');
      await repository.deleteSaved('s1');
      await repository.deleteHistory('h1');

      final requests = harness.backend.requests;
      expect(requests[1].path, '/api/saved-searches');
      expect(requests[1].method, 'POST');
      expect(_bodyOf(requests[1])['historyId'], 'h1');
      expect(requests[2].path, '/api/saved-searches/s1');
      expect(requests[2].method, 'DELETE');
      expect(requests[3].path, '/api/search-history/h1');
      expect(requests[3].method, 'DELETE');
    });
  });
}
