import 'package:askvocate/core/network/api_exception.dart';
import 'package:askvocate/core/theme/app_theme.dart';
import 'package:askvocate/features/lawyers/data/lawyer_discovery_repository.dart';
import 'package:askvocate/features/lawyers/domain/lawyer_models.dart';
import 'package:askvocate/features/lawyers/presentation/lawyer_profile_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeDiscovery implements LawyerDiscoveryRepository {
  _FakeDiscovery({this.profile, this.error});

  final LawyerProfile? profile;
  final Exception? error;
  int calls = 0;

  @override
  Future<LawyerMatchResult> match(
    String query, {
    bool recordInSearchHistory = true,
  }) async =>
      throw UnimplementedError();

  @override
  Future<LawyerProfile> fetchProfile(String recordId) async {
    calls++;
    if (error != null) throw error!;
    return profile!;
  }
}

const _profile = LawyerProfile(
  recordId: 'ADV-000001',
  name: 'Adv. Nidhi Bose',
  gender: 'Female',
  designation: 'Advocate / Senior Practitioner',
  barCouncil: 'Bar Council of Chhattisgarh',
  enrollmentNumber: 'CG/30659/2006',
  enrollmentDate: '20-08-2006',
  advocateStatus: 'Practising',
  yearsExperience: 18,
  state: 'Chhattisgarh',
  district: 'Raipur',
  city: 'Raipur',
  pincode: '728104',
  primaryCourt: 'Chhattisgarh High Court',
  otherCourts: 'District Court, Raipur',
  primaryPracticeArea: 'Property Law',
  secondaryPracticeAreas: 'Contract Law; Public Interest Litigation',
  practiceType: 'Chambers',
  firm: 'Talwar Thakore & Associates',
  barMembership: 'State Bar Council Member',
  lawDegree: 'B.A. LL.B. (Hons.)',
  lawSchool: 'University of Madras',
  languages: 'English, Gujarati',
  consultationMode: 'Online',
  availability: 'Not accepting new matters',
  email: 'nidhi.bose@example.com',
  phone: '-9639333495',
  officeAddress: '775, Commercial Complex, Raipur',
  rating: 4.4,
  consultationFee: 125000,
  casesHandled: 2301,
  verificationStatus: 'Verified',
  experienceLevel: '18 years',
);

Widget _app(_FakeDiscovery repository) {
  return ProviderScope(
    overrides: [lawyerDiscoveryRepositoryProvider.overrideWithValue(repository)],
    child: MaterialApp(
      theme: AppTheme.light,
      home: const LawyerProfileScreen(lawyerId: 'ADV-000001'),
    ),
  );
}

void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 4200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('Renders the dataset profile, details and action bar',
      (tester) async {
    _useTallViewport(tester);
    final repository = _FakeDiscovery(profile: _profile);
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();

    expect(repository.calls, 1);
    expect(find.text('Adv. Nidhi Bose'), findsOneWidget);
    expect(
      find.textContaining('Adv. Nidhi Bose practices in Property Law'),
      findsOneWidget,
    );
    // Hero verification badge + details row.
    expect(find.text('Verified'), findsNWidgets(2));
    expect(find.text('4.4'), findsOneWidget);
    // Location stat card + City and District detail rows.
    expect(find.text('Raipur'), findsWidgets);

    expect(find.text('Practice'), findsOneWidget);
    expect(find.text('Enrollment & education'), findsOneWidget);
    expect(find.text('Courts & location'), findsOneWidget);
    expect(find.text('Consultation & contact'), findsOneWidget);

    expect(find.text('CG/30659/2006'), findsOneWidget);
    expect(find.text('Chhattisgarh High Court'), findsOneWidget);
    expect(
      find.text('Contract Law • Public Interest Litigation'),
      findsOneWidget,
    );
    expect(find.text('₹1,25,000'), findsOneWidget);
    expect(find.text('nidhi.bose@example.com'), findsOneWidget);

    expect(find.text('Message'), findsOneWidget);
    expect(find.text('Book Appointment'), findsOneWidget);
  });

  testWidgets('Profile scrolls on a phone-width viewport without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(_FakeDiscovery(profile: _profile)));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('Consultation & contact'),
      find.byType(Scrollable).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();

    expect(find.text('Consultation & contact'), findsOneWidget);
    expect(find.text('Book Appointment'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Shows an error with retry when the profile fails to load',
      (tester) async {
    _useTallViewport(tester);
    final repository = _FakeDiscovery(
      error: const ApiException(message: 'Advocate not found', statusCode: 404),
    );
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();

    expect(find.text('Couldn’t load profile'), findsOneWidget);
    expect(find.text('Advocate not found'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(repository.calls, 2);
  });
}
