import 'package:material_ui/material_ui.dart';

/// One page of the onboarding carousel. Copy mirrors the legacy string
/// resources so both roles tell the same story.
class OnboardingSlide {
  const OnboardingSlide({
    required this.title,
    required this.description,
    required this.icon,
    this.isFinal = false,
  });

  final String title;
  final String description;
  final IconData icon;
  final bool isFinal;
}

const _finalSlide = OnboardingSlide(
  title: "Let's start exploring",
  description: '',
  icon: Icons.rocket_launch_rounded,
  isFinal: true,
);

const _clientSlides = <OnboardingSlide>[
  OnboardingSlide(
    title: 'Welcome to Askvocate!',
    description: 'Want help with finding verified lawyers near you?',
    icon: Icons.balance_rounded,
  ),
  OnboardingSlide(
    title: 'Find Verified Lawyers',
    description:
        'Browse through hundreds of certified legal professionals filtered '
        'by specialization, location, and ratings.',
    icon: Icons.manage_search_rounded,
  ),
  OnboardingSlide(
    title: 'Book & Consult Instantly',
    description:
        'Schedule consultations at your convenience, chat with your lawyer, '
        'and track your case — all in one place.',
    icon: Icons.event_available_rounded,
  ),
  OnboardingSlide(
    title: 'Secure & Confidential',
    description:
        'Your legal matters and chat history are protected with top-grade '
        'privacy and end-to-end encryption.',
    icon: Icons.verified_user_rounded,
  ),
  _finalSlide,
];

const _lawyerSlides = <OnboardingSlide>[
  OnboardingSlide(
    title: 'Welcome to Askvocate!',
    description: 'Ready to connect with clients and expand your legal practice?',
    icon: Icons.gavel_rounded,
  ),
  OnboardingSlide(
    title: 'Showcase Your Practice',
    description:
        'Create a professional profile with your specializations, experience, '
        'and fees to attract the right clients.',
    icon: Icons.badge_outlined,
  ),
  OnboardingSlide(
    title: 'Manage Your Bookings',
    description:
        'Accept consultation requests, manage your schedule, and communicate '
        'with clients seamlessly.',
    icon: Icons.event_note_rounded,
  ),
  OnboardingSlide(
    title: 'Verified Lawyer Badge',
    description:
        'Gain trust with verified legal credentials, high client ratings, and '
        'top platform visibility.',
    icon: Icons.workspace_premium_rounded,
  ),
  _finalSlide,
];

List<OnboardingSlide> onboardingSlidesFor({required bool isLawyer}) =>
    isLawyer ? _lawyerSlides : _clientSlides;
