import 'package:askvocate/core/theme/app_theme.dart';
import 'package:askvocate/core/widgets/app_bottom_nav.dart';
import 'package:askvocate/features/auth/domain/auth_session.dart';
import 'package:askvocate/features/auth/domain/user_role.dart';
import 'package:askvocate/features/home/data/home_repository.dart';
import 'package:askvocate/features/home/presentation/widgets/client_home_view.dart';
import 'package:askvocate/features/home/presentation/widgets/lawyer_home_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _client = AuthSession(
  userId: 'c1',
  name: 'Asha Verma',
  email: 'asha@example.com',
  role: UserRole.client,
);

const _lawyer = AuthSession(
  userId: 'l1',
  name: 'Rohan Mehta',
  email: 'rohan@example.com',
  role: UserRole.lawyerExperienced,
);

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: child),
  );
}

void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('Client home renders the full feed for the signed-in client', (
    tester,
  ) async {
    _useTallViewport(tester);

    await tester.pumpWidget(
      _wrap(ClientHomeView(session: _client, feed: sampleHomeFeed)),
    );

    expect(find.textContaining('Good to see you, Asha'), findsOneWidget);
    // Hero CTA + quick action tile.
    expect(find.text('Find an Advocate'), findsNWidgets(2));
    expect(find.text('Upcoming Appointments'), findsOneWidget);
    expect(find.text('Explore Legal Services'), findsOneWidget);
    expect(find.text('Top Rated Lawyers'), findsOneWidget);
    expect(find.text('Have a legal question?'), findsOneWidget);
    expect(find.text('Start AI chat'), findsOneWidget);
    expect(find.text('Legal Insights'), findsOneWidget);
    expect(find.text('Adv. Anjali Sharma'), findsWidgets);
    expect(find.text('YOUR PRACTICE'), findsNothing);
  });

  testWidgets('Selecting a category filters the top-rated lawyers', (
    tester,
  ) async {
    _useTallViewport(tester);

    await tester.pumpWidget(
      _wrap(ClientHomeView(session: _client, feed: sampleHomeFeed)),
    );

    expect(find.text('Adv. Vikram Malhotra'), findsOneWidget);

    await tester.tap(find.text('Family'));
    await tester.pumpAndSettle();

    expect(find.text('Adv. Rajesh Kumar'), findsWidgets);
    expect(find.text('Adv. Vikram Malhotra'), findsNothing);
    expect(find.text('Adv. Sneha Reddy'), findsNothing);

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    expect(find.text('Adv. Vikram Malhotra'), findsOneWidget);
  });

  testWidgets('Lawyer home shows the workspace grid and insights', (
    tester,
  ) async {
    _useTallViewport(tester);

    await tester.pumpWidget(
      _wrap(LawyerHomeView(session: _lawyer, feed: sampleHomeFeed)),
    );

    expect(find.textContaining('Good to see you, Rohan'), findsOneWidget);
    expect(find.text('YOUR PRACTICE'), findsOneWidget);
    expect(find.text('View Appointments'), findsOneWidget);
    expect(find.text('Your workspace'), findsOneWidget);
    expect(find.text('Appointments'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('My profile'), findsOneWidget);
    expect(find.text('Legal insights'), findsOneWidget);
    expect(find.text('Ideas and insights'), findsOneWidget);

    // Client-only sections stay hidden.
    expect(find.text('Find an Advocate'), findsNothing);
    expect(find.text('Explore Legal Services'), findsNothing);
    expect(find.text('Have a legal question?'), findsNothing);
  });

  testWidgets('Client home scrolls end-to-end on a phone-width viewport '
      'without layout overflow', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(ClientHomeView(session: _client, feed: sampleHomeFeed)),
    );

    await tester.dragUntilVisible(
      find.text('Legal Insights'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();

    expect(find.text('Legal Insights'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Lawyer home scrolls end-to-end on a phone-width viewport '
      'without layout overflow', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(LawyerHomeView(session: _lawyer, feed: sampleHomeFeed)),
    );

    await tester.dragUntilVisible(
      find.text('Ideas and insights'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ideas and insights'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Client home builds offscreen sections lazily', (tester) async {
    await tester.pumpWidget(
      _wrap(ClientHomeView(session: _client, feed: sampleHomeFeed)),
    );

    // Default 800x600 viewport: the bottom insight carousel is far below the
    // fold and should not be inflated on the first frame.
    expect(find.text('Legal Insights'), findsNothing);

    await tester.dragUntilVisible(
      find.text('Legal Insights'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();

    expect(find.text('Legal Insights'), findsOneWidget);
  });

  group('AppBottomNav', () {
    testWidgets('clients get Home, Cases, Ask, Messages, Profile', (
      tester,
    ) async {
      final taps = <int>[];
      var askTapped = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            bottomNavigationBar: AppBottomNav(
              currentIndex: 0,
              isLawyer: false,
              onDestinationSelected: taps.add,
              onAsk: () => askTapped++,
            ),
          ),
        ),
      );

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Cases'), findsOneWidget);
      expect(find.text('Ask'), findsOneWidget);
      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);

      await tester.tap(find.text('Cases'));
      await tester.tap(find.text('Messages'));
      await tester.tap(find.text('Ask'));
      await tester.pump();

      expect(taps, [1, 2]);
      expect(askTapped, 1);
    });

    testWidgets('lawyers get Schedule instead of Cases and no Ask button', (
      tester,
    ) async {
      final taps = <int>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            bottomNavigationBar: AppBottomNav(
              currentIndex: 0,
              isLawyer: true,
              onDestinationSelected: taps.add,
              onAsk: () {},
            ),
          ),
        ),
      );

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Schedule'), findsOneWidget);
      expect(find.text('Cases'), findsNothing);
      expect(find.text('Ask'), findsNothing);
      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);

      await tester.tap(find.text('Schedule'));
      await tester.pump();

      expect(taps, [1]);
    });
  });
}
