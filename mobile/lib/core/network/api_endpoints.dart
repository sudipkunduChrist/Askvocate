/// Paths and helpers mirroring the existing Spring Boot and FastAPI contracts.
/// Kept in one place so the Flutter client stays traceable to the backend.
abstract final class ApiEndpoints {
  // ── Backend: users & auth ────────────────────────────────────────────
  static const login = '/api/users/login';
  static const googleAuth = '/api/users/auth/google';
  static const registerClient = '/api/users/register/client';
  static const registerLawyerFresher = '/api/users/register/lawyer/fresher';
  static const registerLawyerExperienced =
      '/api/users/register/lawyer/experienced';
  static const session = '/api/users/session';
  static const logout = '/api/users/logout';

  static String client(String id) => '/api/users/client/$id';
  static String lawyerFresher(String id) => '/api/users/lawyer/fresher/$id';
  static String lawyerExperienced(String id) =>
      '/api/users/lawyer/experienced/$id';

  // ── Backend: my documents (lawyer only) ──────────────────────────────
  static const myDocuments = '/api/my-documents';
  static String documentDetail(String type) => '/api/my-documents/$type';
  static String documentNumber(String type) => '/api/my-documents/$type/number';
  static String documentUploadAsync(String type) =>
      '/api/my-documents/$type/async';
  static String documentJob(String jobId) => '/api/my-documents/jobs/$jobId';
  static const panQrText = '/api/my-documents/PAN/qr-text';
  static const barIdCode = '/api/my-documents/BAR_COUNCIL_ID/code';
  static String documentMedia(String type, String side) =>
      '/api/my-documents/$type/media/$side';

  // ── Backend: live selfie (lawyer only) ───────────────────────────────
  static const selfieChallenge = '/api/documents/selfie/challenge';
  static const selfieVerify = '/api/documents/selfie/verify';

  // ── Backend: saved AI chats (client only) ────────────────────────────
  static const aiChats = '/api/ai-chats';
  static String aiChat(String id) => '/api/ai-chats/$id';

  // ── Backend: search history & saved searches (client only) ───────────
  static const searchHistory = '/api/search-history';
  static String searchHistoryItem(String id) => '/api/search-history/$id';
  static const savedSearches = '/api/saved-searches';
  static String savedSearch(String id) => '/api/saved-searches/$id';

  // ── AI service (FastAPI, no auth) ────────────────────────────────────
  static const recommend = '/recommend';
  static const legalAssistantChat = '/legal-assistant/chat';
  static String lawyerProfile(String recordId) => '/lawyers/$recordId';
}
