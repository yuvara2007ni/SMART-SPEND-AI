# Smart Spend AI — Intelligent Student Expense Management System

An offline Android app built with Flutter, Dart (null safety), Material Design 3, `sqflite`, `provider`, `fl_chart`, `shared_preferences`, and `flutter_local_notifications`.

No backend, login, cloud sync, or paid services. All money is stored as **integer paise** to prevent floating-point rounding errors.

## Architecture
`UI (lib/features/) -> Provider (lib/providers/) -> Repository (lib/data/repositories/) -> SQLite (lib/data/database/)`

## Commands to Run (on a machine with Flutter installed)
```powershell
# 1. Generate Android scaffolding around lib/, test/, and pubspec.yaml
flutter create --org com.example.smartspend --platforms android .

# 2. Install packages and verify stable versions
flutter pub get
flutter pub outdated

# 3. Static analysis & unit tests
flutter analyze
flutter test

# 4. Run on device/emulator
flutter run

# 5. Build release APK (Day 6)
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

## Verification Status
- **Static analysis (`flutter analyze`):** Not Run (Flutter SDK not installed in sandbox)
- **Unit tests (`flutter test`):** Not Run
- **Android release APK (`flutter build apk --release`):** Not Run

## Day 6 Screenshot Checklist
1. Dashboard (with sample balance, monthly income/expense, budget bar, top advisor tip, recent 5 transactions)
2. Dashboard in Dark Mode
3. Add / Edit Transaction form (with inline validation error)
4. Transaction History with search & filters applied
5. Budgets screen (overall + category budgets, 80% / 100% badges)
6. Analytics screen (pie chart & bar chart)
7. Smart Advisor screen (cards showing exact numbers behind each tip)
8. Budget Alerts screen
9. Settings screen (theme switcher, notifications toggle, categories, reset)

## 12-Slide PPT Outline
1. Title & Student Details
2. Problem Statement
3. Objectives & Success Criteria
4. Scope (Must / Should / Could / Out of Scope)
5. System Architecture (4-layer diagram)
6. Database Design (ER Diagram & SQLite partial unique indexes)
7. Smart Advisor Rules (Explainable formulas, no ML)
8. UI/UX & Material Design 3 Tokens (Light + Dark)
9. Core Screens Walkthrough (Screenshots)
10. Testing Strategy & Results (Unit / Functional / Offline)
11. Limitations & Future Enhancements
12. Conclusion & Thank You

## Viva Q&A (Quick Prep)
- **Why store money as integer paise?** Floating-point math (`0.1 + 0.2`) introduces rounding drift; integers are exact to 1 paisa.
- **How do you ensure only one overall budget per month in SQLite?** SQLite treats `NULL`s as distinct in normal `UNIQUE` constraints, so we use a partial unique index: `CREATE UNIQUE INDEX idx_budgets_overall_month ON budgets (month) WHERE category_id IS NULL`.
- **Why rule-based Smart Advisor instead of ML?** Offline reliability, zero server cost, instant evaluation on small student datasets, and 100% explainable tips that show the exact figures.
- **How are SQL injection and bad data prevented?** All queries use parameterised `?` placeholders, plus `CHECK` constraints, `PRAGMA foreign_keys = ON`, and `AppValidators`.
- **What happens if the user denies notification permission?** Saving transactions still succeeds; alerts are still logged in SQLite and shown inside the app.
