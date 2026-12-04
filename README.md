# 🔥 Maxxi — Daily Workout Streak Accountability App

<p align="center">
  <b>Maxxi</b> is a production-ready, cloud-synced mobile application featuring <b>Maxxi</b>, the accountability mascot who escalates on your Android 2x1 Home Screen Widget if you haven't logged today's workout.
</p>

---

## 📸 Key Features

- **🔥 4x2 Android Home Screen Widget:**
  - Standard 4x2 grid cells (`minWidth="250dp"`, `minHeight="110dp"`, resizable).
  - Strictly clean rounded corners (`20dp` radius), no distracting neon or outer glow, no clock/time labels.
  - Flame icon with large bold streak counter (e.g. `🔥 8`).
  - Short status quote (2 lines max, bold white text).
  - High-res transparent 3D character asset of Max on the right.
  - Tapping anywhere on the widget launches the app directly into the quick workout logger.

- **😡 The 6-Level Escalation Engine (When Today = INCOMPLETE):**
  Between 4:00 PM and 10:00 PM, Max automatically shifts through 6 anger levels to hold you accountable:
  | Level | Time Window | Background Color | Mascot Status Quote | Mascot Asset |
  | :--- | :--- | :--- | :--- | :--- |
  | **Completed** | Anytime after logging | `#1E3A8A` (Calm Blue) | *"Streak Safe!"* | `max_completed.png` |
  | **Level 1** | 4:00 PM (16:00) | `#1E293B` (Dark Slate Blue) | *"Come back soon!"* | `max_level_1.png` |
  | **Level 2** | 5:00 PM (17:00) | `#1E3A3A` (Muted Teal) | *"Still waiting..."* | `max_level_2.png` |
  | **Level 3** | 6:00 PM (18:00) | `#4A3B10` (Dark Amber/Gold) | *"Are we going?"* | `max_level_3.png` |
  | **Level 4** | 7:00 PM (19:00) | `#9A3412` (Burnt Orange) | *"YOU PROMISED!"* | `max_level_4.png` |
  | **Level 5** | 8:00 PM – 9:59 PM | `#7F1D1D` (Deep Crimson) | *"GO TO THE GYM NOW!"* | `max_level_5.png` |
  | **Level 6** | 10:00 PM – 11:59 PM | `#1C0A00` + Fire `#EA580C` | *"STREAK IS ON FIRE!"* | `max_level_6.png` |

- **🎯 Core Streak Rules & State Machine:**
  - **Daily Goal:** Log at least 1 of 4 workout categories per day (**Strength**, **Cardio**, **Core/Abs**, **Mobility/Walk**) to maintain your streak.
  - **Instant Gratification:** Logging a workout marks today as `COMPLETED`, increments the streak counter by `+1`, and immediately switches the Home Screen Widget to the **Completed State** (`#1E3A8A`).
  - **Midnight Reset:** If no workout is logged by 11:59 PM, the streak resets to `0` at midnight.

- **⚙️ Background Hourly Scheduling:**
  - Backed by `workmanager` executing offline background checks every 15 minutes to guarantee timely hourly widget transitions between 4:00 PM and midnight.
  - Optional hourly push notifications with `flutter_local_notifications` mirroring Max's current anger level.

- **🧪 Widget Tester (Debug Mode):**
  - Settings screen features 7 one-tap manual test buttons (Levels 1–6 + Completed) to push and preview any rage level in real-time.

---

## 🎨 Design System

- **Background Surfaces:** `#0B0F17` (primary background), `#121316` (cards & bottom sheets)
- **Primary Accent:** `#FF6B00` (warm workout orange)
- **Typography:** Bold modern sans-serif
- **Dark Mode:** 100% minimalist dark mode built for high contrast and OLED efficiency.

---

## 📁 Project Structure

```
Maxxi/
├── android/
│   └── app/src/main/
│       ├── AndroidManifest.xml                  # AppWidgetProvider & deep link config
│       ├── kotlin/com/maxxi/maxxi/
│       │   ├── MainActivity.kt                  # Flutter host activity
│       │   └── StreakWidgetProvider.kt          # Native 4x2 HomeWidgetProvider
│       └── res/
│           ├── drawable/                        # Transparent mascot PNGs & 20dp XML shapes
│           ├── layout/streak_widget.xml         # 4x2 Native Android RemoteViews layout
│           └── xml/streak_widget_info.xml       # AppWidgetProvider meta-data (min 250x110dp)
├── assets/
│   └── mascot/                                  # max_completed.png, max_level_1.png .. max_level_6.png
├── lib/
│   ├── main.dart                                # App entry point, widget launch handler & theme
│   ├── core/
│   │   ├── constants/app_constants.dart         # Preferences, tasks, widget keys & categories
│   │   └── theme/app_theme.dart                 # Minimalist Dark Theme (#0B0F17, #121316, #FF6B00)
│   ├── models/
│   │   ├── escalation_level.dart                # EscalationConfig state engine (Levels 1–6 + Safe)
│   │   ├── streak_state.dart                    # Reactive streak state model
│   │   └── workout_entry.dart                   # SQLite workout history entity
│   ├── services/
│   │   ├── background_worker.dart               # Workmanager hourly background scheduler
│   │   ├── database_service.dart                # SQLite database for offline workout logging
│   │   ├── notification_service.dart            # FlutterLocalNotifications for hourly nudges
│   │   ├── streak_service.dart                  # State management & daily streak state machine
│   │   └── widget_service.dart                  # HomeWidget platform sync service
│   └── screens/
│       ├── home_screen.dart                     # Live 4x2 widget preview, streak, weekly dots & panel
│       ├── history_screen.dart                  # Monthly calendar highlighting completed workout days
│       ├── settings_screen.dart                 # Nudges toggle, start hour slider & Widget Tester
│       ├── main_navigation_screen.dart          # Bottom navigation bar shell
│       └── widgets/
│           ├── streak_widget_preview.dart       # Pixel-perfect in-app 4x2 widget preview
│           ├── weekly_dots_card.dart            # Weekly 7-day progress dots card
│           └── workout_logging_panel.dart       # Bottom-anchored 4-category workout logger
├── scripts/
│   └── generate_mascot.py                       # Asset generator for Max across all 7 states
├── test/
│   └── widget_test.dart                         # Comprehensive unit & widget tests
└── pubspec.yaml                                 # Dependencies & asset declarations
```

---

## 🚀 Getting Started

### 1. Prerequisites
- Flutter SDK (3.11+ / Dart 3+)
- Android SDK (API level 21+)

### 2. Install Dependencies
```bash
flutter pub get
```

### 3. Run the App & Google Sign-In Configuration
Pass your Web OAuth Client ID via `--dart-define` (must match `GOOGLE_CLIENT_ID` in `backend/.env` / Vercel env vars):
```bash
flutter run --dart-define=GOOGLE_CLIENT_ID=57219954065-gp6oj91hc47p9ed2797r0clqjkf1fote.apps.googleusercontent.com
```

### 4. Adding the 4x2 Widget to Android Home Screen
1. Long-press on your Android launcher home screen.
2. Select **Widgets**.
3. Search for **Maxxi** and drag the **2x1 Mascot Streak Accountability** widget to your screen.
4. Tapping anywhere on the widget will directly open Maxxi into the workout logger.
