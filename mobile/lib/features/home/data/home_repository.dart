import '../domain/home_models.dart';

/// Source of the Home feed. Swap [SampleHomeRepository] for an HTTP-backed
/// implementation once the backend exposes home content endpoints.
abstract interface class HomeRepository {
  Future<HomeFeed> fetchFeed();
}

/// Local sample content ported from the legacy Kotlin `LawyerRepository` so
/// the Home screen can be built before home-feed APIs exist.
class SampleHomeRepository implements HomeRepository {
  const SampleHomeRepository();

  @override
  Future<HomeFeed> fetchFeed() async => sampleHomeFeed;
}

const sampleHomeFeed = HomeFeed(
  categories: [
    LegalCategory(id: '1', name: 'All'),
    LegalCategory(id: '2', name: 'Business'),
    LegalCategory(id: '3', name: 'Criminal'),
    LegalCategory(id: '4', name: 'Family'),
    LegalCategory(id: '5', name: 'Property'),
    LegalCategory(id: '6', name: 'Corporate'),
  ],
  topLawyers: [
    FeaturedLawyer(
      id: '1',
      name: 'Adv. Anjali Sharma',
      specialty: 'Corporate Law',
      rating: 4.9,
      reviewCount: 120,
      location: '2.5 km away',
      bio:
          'Anjali Sharma is a senior corporate lawyer with over 10 years of '
          'experience helping startups and enterprises with compliance, '
          'contracts, and mergers.',
      yearsExperience: 10,
      isVerified: true,
      consultationFee: 1500,
    ),
    FeaturedLawyer(
      id: '2',
      name: 'Adv. Rajesh Kumar',
      specialty: 'Family Law',
      rating: 4.7,
      reviewCount: 85,
      location: '5.0 km away',
      bio:
          'Rajesh specializes in family law and dispute resolution, offering '
          'compassionate legal support for divorce, custody, and inheritance '
          'issues.',
      yearsExperience: 8,
      isVerified: true,
      consultationFee: 1500,
    ),
    FeaturedLawyer(
      id: '3',
      name: 'Adv. Priya Singh',
      specialty: 'Property Law',
      rating: 4.8,
      reviewCount: 94,
      location: '3.2 km away',
      bio:
          'Priya is an expert in real estate and property disputes, helping '
          'clients navigate complex property transactions and litigation.',
      yearsExperience: 12,
      isVerified: false,
      consultationFee: 1500,
    ),
    FeaturedLawyer(
      id: '4',
      name: 'Adv. Vikram Malhotra',
      specialty: 'Criminal Law',
      rating: 4.6,
      reviewCount: 72,
      location: '4.1 km away',
      bio:
          'Vikram is a dedicated criminal defense attorney with a track '
          'record of handling high-stakes cases and protecting civil '
          'liberties.',
      yearsExperience: 7,
      isVerified: true,
      consultationFee: 1500,
    ),
    FeaturedLawyer(
      id: '5',
      name: 'Adv. Sneha Reddy',
      specialty: 'Business Law',
      rating: 4.9,
      reviewCount: 110,
      location: '1.8 km away',
      bio:
          'Sneha provides comprehensive legal services for small to medium '
          'businesses, focusing on intellectual property and commercial '
          'contracts.',
      yearsExperience: 9,
      isVerified: true,
      consultationFee: 1500,
    ),
  ],
  upcomingAppointments: [
    HomeAppointment(
      id: '1',
      lawyerName: 'Adv. Anjali Sharma',
      date: 'Sept 25, 2026',
      time: '10:00 AM',
      type: 'Online',
      status: 'Confirmed',
    ),
    HomeAppointment(
      id: '2',
      lawyerName: 'Adv. Rajesh Kumar',
      date: 'Sept 28, 2026',
      time: '02:30 PM',
      type: 'In-person',
      status: 'Confirmed',
    ),
  ],
  insights: [
    LegalInsight(
      id: '1',
      title: 'Know Your Rights',
      description: 'Basic legal rights every citizen should know.',
      category: 'General',
    ),
    LegalInsight(
      id: '2',
      title: 'Legal Process Guide',
      description: 'Step-by-step guide to filing a civil suit.',
      category: 'Civil',
    ),
    LegalInsight(
      id: '3',
      title: 'Cyber Crime Laws',
      description: 'Understanding the IT Act and your protection.',
      category: 'Cyber',
    ),
  ],
);
