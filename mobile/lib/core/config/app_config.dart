/// Runtime configuration.
///
/// Override at build/run time with `--dart-define`, e.g.
/// `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080`
/// (emulator) or `http://<LAN-IP>:8080` (Wi-Fi phone).
abstract final class AppConfig {
  static const appName = 'Askvocate';

  /// Spring Boot backend (auth, profiles, documents, saved chats).
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  /// FastAPI AI service (lawyer matching, legal assistant).
  static const aiBaseUrl = String.fromEnvironment(
    'AI_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );

  static const connectTimeout = Duration(seconds: 10);
  static const receiveTimeout = Duration(seconds: 15);

  /// Document verification runs OCR/QR/face checks server-side.
  static const uploadTimeout = Duration(seconds: 120);

  /// The assistant provider can take up to 60 s before replying.
  static const aiReceiveTimeout = Duration(seconds: 90);

  /// Web OAuth client ID — must match the backend's `google.oauth.web-client-id`.
  ///
  /// Provide it with `--dart-define=GOOGLE_WEB_CLIENT_ID=...` or reuse the
  /// legacy `app/.env` file (key `GOOGLE_CLIENT_ID`) via
  /// `--dart-define-from-file=../app/.env`.
  static const _legacyGoogleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: _legacyGoogleClientId,
  );
}
