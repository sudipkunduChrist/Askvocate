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
    router/     app_router.dart, app_routes.dart, app_shell.dart (bottom-nav shell)
    theme/      app_theme.dart, theme_mode_provider.dart
    utils/      small shared helpers (coming-soon snackbar, name initials)
    widgets/    shared buttons, fields, cards, badges, loaders, empty/error
                states, bottom navigation bar, placeholder screen
  features/
    auth/       data, domain, application, presentation
    home/       domain models, sample repository, providers, feed widgets
    cases/      "Cases" (client) / "Schedule" (lawyer) tab placeholder
    messages/   Messages tab placeholder
    lawyers/    AI matching, advocate profiles, search history, saved searches
    profile/    account details + Sign Out (profile options pending)
    assistant/  Legal Assistant placeholder (opened from the centre Ask button)
    style_guide/
```

Phase 1 style guide is still reachable at `/style-guide`.

Phase 2 entry point is the Boot/loading screen (`/boot`), shown directly on
app launch. Its loading ring and status text track genuine `restoreSession`
progress (secure-storage read → session restore) and it routes to Home or
Role Selection as soon as that finishes. Cached sessions are validated in the
background with `GET /api/users/session`. Auth stack: Role Selection →
Onboarding → Client / Lawyer Sign Up, plus Sign In (email + Google). Google
sign-in (`POST /api/users/auth/google` without `targetRole`) only signs in an
existing account; new accounts are created only from the Sign Up screens'
"Sign up with Google" button, which sends the selected `targetRole`. Session
token and profile are stored in `flutter_secure_storage` only. Signing out
clears local storage immediately and best-effort revokes the token via
`POST /api/users/logout`.

Phase 3 adds the signed-in shell and the real Home feed. `AppShell` hosts a
`StatefulShellRoute` with four bottom-navigation branches — Home, Cases
(Schedule for lawyers), Messages, Profile — plus a centre "Ask" button for
clients that pushes the full-screen Legal Assistant placeholder. The Home feed
is role-aware:

- **Client** — greeting hero with Find an Advocate CTA, search pill, quick
  actions, upcoming appointments, category chips (filters the top-rated
  lawyers locally), top-rated lawyers, AI assistant promo and Legal Insights.
- **Lawyer** — "YOUR PRACTICE" hero with View Appointments CTA, a 2×2
  "Your workspace" grid (Appointments, Messages, My profile, Legal insights)
  and Ideas & insights.

Home content currently comes from `SampleHomeRepository` (ported from the
legacy Kotlin sample data) behind `HomeRepository` / `homeFeedProvider`. The
backend has no home-feed endpoints yet; swap in an HTTP implementation when
they exist without touching the UI. Appointments, messages and the assistant
are placeholders that signal "coming soon".

Phase 4 adds Lawyer Discovery & Profiles, wired to the AI service and the
Spring backend (no mock data):

- **Find Your Lawyer** (`/home/find-lawyers`, opened from the Home CTA, quick
  actions, search bar and "View all") — chat-style matching session: describe
  the case (8+ characters) and `POST /recommend` returns a detected legal area
  and ranked advocates, or a clarifying question (`needs_clarification`) that
  is appended to the query as `Clarification: <answer>` before re-matching.
  Each lookup is recorded with `POST /api/search-history` (best effort) and the
  screen has New chat and Previous chats actions. Previous sessions can be
  reopened from the in-chat sheet, the Search History screen, or the Home
  "Recent chats" section; `/home/find-lawyers?historyId=<id>` restores the
  stored query, clarification state and matched advocates.
- **Advocate profile** (`/home/lawyers/:lawyerId`) — `GET /lawyers/{record_id}`
  from the AI service: hero header with initials/verification, rating and
  location stats, About bio, and Practice / Enrollment & education / Courts &
  location / Consultation & contact detail sections (blank fields hidden).
  Message and Book Appointment show coming-soon notices until the lawyer
  joins Askvocate.
- **Search history** (`/home/search-history`, app-bar icon on Find Your
  Lawyer) — `GET /api/search-history`, with save to saved searches
  (`POST /api/saved-searches`) and delete (`DELETE /api/search-history/{id}`).
- **Saved advocates** (`/home/saved-advocates`) — `GET /api/saved-searches`
  with delete (`DELETE /api/saved-searches/{id}`).

These screens live inside the Home branch of the shell, so the system back
gesture returns to Find Your Lawyer / Home as expected.

## Performance tips

Debug builds (`flutter run`) are JIT-compiled with assertions enabled and can
show skipped frames on emulators. For real performance testing use a physical
device with `flutter run --profile` (or `--release`) before judging scroll
smoothness. The UI keeps rebuild scope tight (category filtering rebuilds only
the chips and lawyer row, the backdrop is a cached custom paint) and uses lazy
lists with default repaint boundaries.
