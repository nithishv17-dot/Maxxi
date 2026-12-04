# 🔥 Maxxi — Workout Accountability & Strength Tracker

**Maxxi** is a dark-mode Flutter workout accountability and strength-tracking application paired with an escalating Android Home Screen Widget (`com.maxxi.maxxi`) and a Node.js/Express + MongoDB Atlas serverless cloud-sync backend.

---

## ✨ Core Features

- **Accountability Escalation & Native Android Widget (`StreakWidgetProvider.kt`)**:
  - Track daily consistency across four training splits: **Chest & Triceps**, **Back & Biceps**, **Shoulder & Cardio**, and **Legs & Forearms** (one logged workout per day completes your daily goal).
  - Escalates hourly on your Android Home Screen Widget when today's workout is incomplete (`Level 1`–`Level 6`, driven offline by `workmanager` and optional local notifications) and switches to **Completed** (`Streak Safe!`) immediately after logging.
- **Muscle Exercises & Set Logger (`muscle_exercises_screen.dart`)**:
  - Collapsible muscle groups with a modal set logger supporting **Single-Box (`12 rps` ON)** (`[weight] kg`, defaulting to 12 reps) and **Double-Box (`12 rps` OFF)** (`[weight] × [reps] reps`) modes.
  - Per-set **Dumbbell `2×` toggle** doubles single-dumbbell weight for live **Session Volume** and saved set tokens.
  - Displays exercise **PR** and **Previous** session benchmarks right above the set inputs.
- **Calendar-Bucketed Strength Graphs & History (`strength_graphs_screen.dart`, `history_screen.dart`)**:
  - Plots **Self Weight** and muscle-group exercises across real Monday-anchored calendar weeks (`W1`–`W8`) with true per-point dates (`dd MMM yyyy`), aggregating same-day sets cleanly instead of creating false multi-week progression.
  - Includes **Weight** | **Volume** metric toggles, **PR** / **Prev** strips, multi-line **Overview** vs. **Isolate line** views, monthly workout calendar, and volume notes.
- **Weekly Check-In Scale OCR (`weekly_checkin_screen.dart`)**:
  - Guides weekly weigh-in photos and extracts scale weight automatically via ML Kit text recognition (`google_mlkit_text_recognition`).
- **Multi-User Isolation & Google OAuth (`auth_service.dart`, `backend/`)**:
  - Supports Email/Password auth and native Google Sign-In (`idToken` verified server-side via `google-auth-library` and issued a session JWT).
  - Every query, sync endpoint, and local cache (`SharedPreferences` / SQLite) is strictly scoped to `userId`; new accounts start completely empty.

---

## 🛠 Tech Stack

- **Mobile App**: Flutter / Dart (`^3.11.1`), Provider, SQLite (`sqflite`), `shared_preferences`, `home_widget`, `workmanager`, `flutter_local_notifications`, `google_sign_in`, `google_mlkit_text_recognition`
- **Android Host**: Kotlin (`MainActivity.kt`, `StreakWidgetProvider.kt`), Gradle Kotlin DSL
- **Backend API**: Node.js, Express (`^4.21.2`), MongoDB Atlas (`mongodb`), `bcryptjs`, `jsonwebtoken`, `google-auth-library`, deployed on Vercel (`backend/app.js` + `backend/vercel.json`)
- **Testing & Linting**: `flutter_test`, `flutter_lints`, Node built-in test runner (`node --test`)

---

## 📁 Repository Structure

```text
Maxxi/
├── .gitignore                        # Excludes build/, .dart_tool/, .gradle/, node_modules/, .env, keystores & OS junk
├── .metadata                         # Flutter project metadata
├── README.md                         # Project documentation
├── analysis_options.yaml             # Dart static analysis & lint rules
├── pubspec.yaml                      # Flutter dependencies & asset declarations
├── pubspec.lock                      # Locked Dart/Flutter package versions
├── android/
│   ├── .gitignore                    # Android build & local credential ignores
│   ├── build.gradle.kts              # Root Gradle configuration
│   ├── settings.gradle.kts           # Gradle module & plugin resolution
│   ├── gradle.properties             # Gradle & AndroidX properties
│   ├── gradle/wrapper/
│   │   └── gradle-wrapper.properties # Pinned Gradle distribution version
│   └── app/
│       ├── build.gradle.kts          # Application ID (com.maxxi.maxxi) & build config
│       ├── proguard-rules.pro        # R8/ProGuard rules
│       └── src/
│           ├── debug/AndroidManifest.xml
│           ├── profile/AndroidManifest.xml
│           └── main/
│               ├── AndroidManifest.xml
│               ├── kotlin/com/maxxi/maxxi/
│               │   ├── MainActivity.kt
│               │   └── StreakWidgetProvider.kt
│               └── res/              # Native widget XML layouts, drawables & launcher mipmaps
├── assets/
│   ├── icon/                         # App launcher icon & Set Logger 2x dumbbell button icon
│   └── mascot/                       # In-app Maxxi mascot & escalation backgrounds
├── backend/
│   ├── .env.example                  # Sample backend environment variables
│   ├── package.json                  # Express API dependencies & test script
│   ├── package-lock.json             # Locked Node.js dependencies
│   ├── vercel.json                   # Vercel serverless routing -> backend/app.js
│   ├── app.js                        # Vercel serverless Express entrypoint
│   ├── server.js                     # Local HTTP server entrypoint
│   ├── src/
│   │   ├── app.js                    # Express app factory & sanitized error handler
│   │   ├── config/db.js              # Serverless-cached MongoDB Atlas connection
│   │   ├── middleware/auth.js        # JWT auth middleware (req.userId)
│   │   ├── routes/auth.js            # Register, login & Google ID token verification
│   │   ├── routes/sync.js            # User-scoped workouts, check-ins, settings & set history sync
│   │   └── services/userState.js     # Clean initial user state builder & loader
│   └── test/
│       └── api.test.js               # Backend auth, error sanitization & isolation tests
├── lib/
│   ├── main.dart                     # Flutter entrypoint, provider wiring & widget launch handler
│   ├── core/
│   │   ├── constants/app_constants.dart
│   │   └── theme/app_theme.dart
│   ├── models/                       # auth_user, escalation_level, exercise_log, streak_state, weekly_checkin, workout_entry
│   ├── screens/                      # home, muscle_exercises, strength_graphs, history, weekly_checkin, settings, auth/, widgets/
│   └── services/                     # api_client, auth, cloud_sync, database, notifications, photo_storage, streak, weight_ocr, widget, background_worker
├── scripts/
│   └── generate_mascot.py            # Mascot asset helper script
├── test/
│   └── widget_test.dart              # Unit & widget test suite
└── web/                              # Flutter web entrypoint, manifest & icons
```

---

## 🚀 Setup & Local Development

### Prerequisites
- **Flutter SDK** (`^3.11.1`) and **Android SDK** (API 21+)
- **Node.js** (18+) and a **MongoDB Atlas** cluster (for backend sync)

### 1. Backend Setup (`backend/`)
```bash
cd backend
cp .env.example .env
npm install
```
Fill in `backend/.env` with your MongoDB Atlas URI (`MONGODB_URI`), database name (`MONGODB_DB_NAME`), JWT secret (`JWT_SECRET`), and Web OAuth Client ID (`GOOGLE_CLIENT_ID`), then start the local dev server:
```bash
npm start
```
For production deployment on Vercel, set the same environment variables in your Vercel project dashboard (routed via `backend/vercel.json` to `backend/app.js`).

### 2. Flutter App Setup & Run
```bash
flutter pub get
flutter run --dart-define=GOOGLE_CLIENT_ID=<YOUR_WEB_OAUTH_CLIENT_ID>
```
Optional backend override for local testing (defaults to `https://maxxi-rho.vercel.app`):
```bash
flutter run \
  --dart-define=GOOGLE_CLIENT_ID=<YOUR_WEB_OAUTH_CLIENT_ID> \
  --dart-define=MAXXI_API_URL=http://10.0.2.2:4000
```

---

## 🧪 Verification & Testing

Run static analysis, Flutter tests, and backend tests:
```bash
# Flutter analysis & unit/widget suite
flutter analyze
flutter test

# Backend API tests
cd backend && npm test
```

---

## 📦 Building & Signing the Android Release APK

Build the release APK with your Web OAuth Client ID compiled into the app:
```bash
flutter build apk --release --dart-define=GOOGLE_CLIENT_ID=<YOUR_WEB_OAUTH_CLIENT_ID>
```
Verify the generated APK and inspect its signing certificate fingerprint:
```bash
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
```

---

## 🔐 Environment & Signing Notes

- **Secrets & Keystores**: Never commit `backend/.env`, `*.jks`, `*.keystore`, `key.properties`, or `android/local.properties`. Only `backend/.env.example` should be committed as a template.
- **Google OAuth Configuration**:
  1. Register package name **`com.maxxi.maxxi`** and the **SHA-1 certificate fingerprint** printed by `apksigner verify --print-certs` on your Google Cloud **Android** OAuth 2.0 Client.
  2. Pass your Google Cloud **Web** OAuth 2.0 Client ID identically to both Flutter (`--dart-define=GOOGLE_CLIENT_ID=...`) and the backend (`GOOGLE_CLIENT_ID` in `backend/.env` / Vercel).
