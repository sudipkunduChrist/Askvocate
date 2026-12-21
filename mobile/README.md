# Askvocate mobile (Flutter)

Flutter client for Askvocate — replacing the legacy native Android app inside
`app/` (kept untouched as a reference until parity is approved).

- Application ID: `com.askvocate.app`
- Android minSdk 28 / targetSdk 36
- State: Riverpod · Routing: go_router · Networking: Dio
- Theme: single brand source in `lib/core/theme/app_theme.dart`
  (final palettes — light "Lavender + Indigo": canvas `#F5F2FF`, cards
  `#FFFFFF`, selected `#E9E5FF`, primary `#6554D9`, secondary `#9B8CF5`,
  text `#17143A` / `#686486`, borders `#DDD8F5`; dark "Navy + Blue": canvas
  `#0B1220`, cards `#17243A`, selected `#1C315B`, primary `#4169F5`,
  secondary `#38BDF8`, text `#F8FAFC` / `#A5B2C7`, borders `#2B3850`;
  amber `#EDA312` as highlight accent only; Plus Jakarta Sans)

## Run

```bash
cd mobile
flutter pub get
flutter run
```

Base URLs default to the local dev servers via `adb reverse`:

```bash
adb reverse tcp:8080 tcp:8080   # Spring backend
adb reverse tcp:8000 tcp:8000   # FastAPI AI service
```

Override them with `--dart-define`:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080 \
            --dart-define=AI_BASE_URL=http://10.0.2.2:8000
```

Cleartext HTTP is enabled for debug/profile builds only; release builds require
HTTPS endpoints.

## Structure (feature-first)

```
lib/
  app.dart, main.dart
  core/
    config/     app_config.dart (base URLs, timeouts)
    network/    api_client.dart, api_endpoints.dart, api_exception.dart, token_store.dart
    router/     app_router.dart, app_routes.dart
    theme/      app_theme.dart, theme_mode_provider.dart
    widgets/    shared buttons, fields, cards, badges, loaders, empty/error states
  features/
    <feature>/data, domain, presentation
```

Phase 1 style guide is still reachable at `/style-guide`.

Phase 2 entry point is Splash (`/splash`): it restores the session from secure
storage, validates it with `GET /api/users/session`, then routes to Home or
Role Selection. Auth stack: Role Selection → Onboarding → Client / Lawyer
Sign Up, plus Sign In (email + Google). Session token and profile are stored in
`flutter_secure_storage` only. `HomeScreen` is a Phase 3 placeholder that shows
the signed-in account and Sign Out.
