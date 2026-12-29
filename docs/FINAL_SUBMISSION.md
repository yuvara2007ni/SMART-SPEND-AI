# Smart Spend AI — Final Project Submission Package (Day 5 & Day 6)

> **Project:** Smart Spend AI — An Intelligent Student Expense Management System
> **Repository:** https://github.com/yuvara2007ni/SMART-SPEND-AI
> **Packaged Release APK:** `release_apk/app-release.apk` (built by GitHub Actions run [`52466712161`](https://github.com/yuvara2007ni/SMART-SPEND-AI/actions/runs/52466712161))
> **Local Web Preview (with SQLite backend):** `local_web_preview/start_preview.bat` → `http://localhost:8080`

---

## 1. Verified Build & Environment Results (Real CI Output)

These figures come directly from GitHub Actions run **`52466712161`** (`ubuntu-latest`):

| Item | Verified Result |
|---|---|
| **Flutter SDK** | `Flutter 3.50.4 • channel stable` |
| **Dart / DevTools** | `Dart 3.14.4 • DevTools 2.61.0` |
| **Java JDK** | `17.0.21+2` (Temurin) |
| **`flutter pub get`** | Succeeded |
| **`flutter analyze`** | Completed in `5.4s` — **0 compile errors**, `25` info hints (Flutter 3.47+ deprecation notice recommending `package:material_ui/material_ui.dart` instead of `package:flutter/material.dart`) |
| **`flutter test`** | Auto-generated `test/widget_test.dart` created by `flutter create` failed to load (expects default `MyApp` counter widget). **Status:** Replace/remove `widget_test.dart` before re-running if you want a clean green test step. Actual unit test files present in repo: `date_utils_test.dart`, `money_utils_test.dart`, `smart_advisor_engine_test.dart`, `validators_test.dart` |
| **`flutter build apk --release`** | `✓ Built build/app/outputs/flutter-apk/app-release.apk (53.8MB)` (`51.31 MiB` on Windows Explorer) |
| **Local Python/SQLite Web API Check** | `/api/health` OK, `15` default categories, SRS §15.2 sample data seeded (`₹8,000` income, `₹3,659` expense, `₹4,341` balance, `61.0%` of `₹6,000` budget, `5/7` advisor data guard) |

> **Note on honest reporting:** Phone/device tests, performance timings (`NFR-01`..`NFR-05`), and screenshots have **not** been executed yet. Fill in the blank templates below only after you test the APK on your Android phone.

---

## 2. Manual Functional Test Cases Template (SRS §12.2)

Test on your Android phone after installing `app-release.apk`, then fill in **Actual Result** and **Status**:

| ID | Scenario | Expected Result | Actual Result | Status (Pass/Fail) |
|---|---|---|---|---|
| **TC-01** | Open with sample records | Dashboard totals are correct | _To fill after testing_ | _Pending_ |
| **TC-02** | Add a valid expense | Record stored; dashboard, budget, and history update | _To fill after testing_ | _Pending_ |
| **TC-03** | Save empty or zero amount | Rejected with inline message; nothing saved | _To fill after testing_ | _Pending_ |
| **TC-04** | Edit and delete an expense | Totals follow each change; delete asks confirmation | _To fill after testing_ | _Pending_ |
| **TC-05** | Add, edit, and delete income | Balance follows each change | _To fill after testing_ | _Pending_ |
| **TC-06** | Add and delete categories | Duplicate names and used categories are blocked | _To fill after testing_ | _Pending_ |
| **TC-07** | Set overall & category budgets | Spent, remaining, and % used are correct | _To fill after testing_ | _Pending_ |
| **TC-08** | Cross 80% and 100% of budget | Each alert triggers once per month | _To fill after testing_ | _Pending_ |
| **TC-09** | View daily, weekly, monthly reports | Figures and charts match stored records | _To fill after testing_ | _Pending_ |
| **TC-10** | Evaluate advisor with sample data | Matching rules appear sorted by priority with exact numbers | _To fill after testing_ | _Pending_ |
| **TC-11** | Use advisor with < 7 expenses | Insufficient data message appears; budget alerts still work | _To fill after testing_ | _Pending_ |
| **TC-12** | Search and filter history | Only matching records appear; Clear Filters resets all | _To fill after testing_ | _Pending_ |
| **TC-13** | Restart app in aeroplane mode | All data and core features remain available offline | _To fill after testing_ | _Pending_ |
| **TC-14** | Change theme & erase all data | Theme persists after restart; erase needs 2 confirmations | _To fill after testing_ | _Pending_ |
| **TC-15** | Refuse or disable notifications | App still saves transactions; no crash; alerts shown in-app | _To fill after testing_ | _Pending_ |

---

## 3. Screenshot Checklist (Capture on Your Android Phone)

Take these screenshots on your phone for your college report and slides:

- [ ] **1. Dashboard (Light Mode)** — balance, monthly income/expense, budget bar, top advisor tip, recent 5 items
- [ ] **2. Dashboard (Dark Mode)** — proving Material 3 dark theme persistence
- [ ] **3. Add / Edit Transaction** — showing validation error for empty or `0` amount
- [ ] **4. Transaction History** — with search text and filter chips active
- [ ] **5. Budgets Screen** — overall + category limits with 80% or 100% badge
- [ ] **6. Analytics Screen** — category pie/donut chart and spending bar chart
- [ ] **7. Smart Advisor Screen** — cards showing exact numbers and rule IDs
- [ ] **8. Budget Alerts Screen** — showing triggered 80% / 100% alert history
- [ ] **9. Settings Screen** — theme selector, notifications toggle, categories, reset option
- [ ] **10. Offline Proof** — app running with Aeroplane Mode ON

---

## 4. Final Project Documentation

### 4.1 Problem & Objectives
College students spend small amounts daily on food, travel, recharge, stationery, and entertainment. Paper notes get lost and spreadsheets are slow on phones. **Smart Spend AI** solves this with a fast, offline, single-user Android app that:
1. Records income and expenses in under 10 seconds.
2. Shows balance, monthly totals, and budget progress on one screen.
3. Warns at 80% and 100% of monthly/category budgets (once per month).
4. Visualizes spending with daily, weekly (Mon–Sun), and monthly charts.
5. Gives **rule-based, explainable** savings advice (`SA-01` to `SA-07`) with zero internet required.

### 4.2 Four-Layer Architecture
```text
Presentation (lib/features/, lib/widgets/)
        ↓
State Management (lib/providers/)
        ↓
Business Logic & Repositories (lib/core/, lib/data/repositories/)
        ↓
Local Storage (SQLite via sqflite + SharedPreferences)
```
Screens **never** execute SQL directly. All money is stored as **integer paise** (`100 paise = ₹1`) to prevent floating-point rounding drift (`0.1 + 0.2 != 0.3`).

### 4.3 Database Schema (SQLite)
- **`categories`**: `id`, `name` (1–30 chars, unique per type case-insensitively), `type` (`income`/`expense`), `icon`, `color`, `is_default`.
- **`transactions`**: `id`, `type`, `amount_paise` (`CHECK > 0`), `category_id` (FK `ON DELETE RESTRICT`), `date` (`YYYY-MM-DD`), `note` (`≤ 100 chars`), `created_at`, `updated_at`. Indexed on `date` and `category_id`.
- **`budgets`**: `id`, `month` (`YYYY-MM`), `category_id` (`NULL` for overall budget), `limit_paise` (`> 0`). Protected by **partial unique indexes**:
  - `idx_budgets_overall_month` on `(month) WHERE category_id IS NULL`
  - `idx_budgets_category_month` on `(month, category_id) WHERE category_id IS NOT NULL`
- **`alerts`**: `id`, `month`, `category_id`, `level` (`80`/`100`), `message`, `is_read`, `created_at`. Protected by partial unique indexes so each threshold fires only once per month.

### 4.4 Smart Advisor Rules (`SA-01` to `SA-07`)
| Rule | Condition | Priority | Output |
|---|---|---|---|
| **SA-01** | Budget used ≥ 100% | 1 | Overspent amount; limit to essentials |
| **SA-02** | Budget used 80%–99.9% | 2 | Remaining budget & safe daily spend (skipped if SA-01) |
| **SA-03** | Budget % used > Month % passed + 10 pts | 3 | Ahead-of-pace warning & safe daily spend (skipped if SA-01) |
| **SA-04** | Category > 20% above same days last month | 4 | Names category & % increase (needs ≥ 7 expenses) |
| **SA-05** | One category > 40% of monthly expenses | 5 | Shows saving from cutting by 10% |
| **SA-06** | ≥ 8 expenses under ₹100 in last 7 days | 6 | Combined total of small buys |
| **SA-07** | Income > 0 and savings < 10% of income | 7 | Suggests 10% savings target |

### 4.5 Edge Cases Handled
- **No budget set:** Budget rules skipped; advisor suggests setting one.
- **No data / < 7 expenses:** Friendly empty states; pattern rules (`SA-04`..`SA-07`) skipped.
- **Editing/deleting after an alert:** Alerts stay accurate when spending changes; stale alerts clear in the local web backend.
- **Notification permission denied (Android 13+):** Transactions still save safely; warnings remain visible inside the app.
- **Double-tapping Save:** Disabled while saving to prevent duplicate entries.
- **Deleting a used category:** Blocked via foreign key (`ON DELETE RESTRICT`) and repository check.

### 4.6 Scope Note (Release APK Signing)
- The GitHub Actions build currently outputs a standard **release APK** (`app-release.apk`) built with Flutter's release pipeline. For Play Store distribution you would generate a private upload keystore (`key.jks`) and configure `signingConfigs.release` in `android/app/build.gradle.kts`. For college demo/sideloading, `app-release.apk` installs directly on Android phones.

### 4.7 Limitations & Future Enhancements
- **v1.0 Limitations:** Single user, local-only (no cloud sync), no app lock or SQLite encryption, manual transaction entry, INR only.
- **Future Scope:** PIN/fingerprint app lock, encrypted backup/restore, CSV/PDF export, recurring bills, savings goals, receipt OCR, ML forecasts, regional languages.

---

## 5. 12-Slide Presentation Outline with Speaker Notes

1. **Slide 1 — Title Slide:** Smart Spend AI, student name, register number, department, guide, academic year.
   *Speaker note:* Introduce Smart Spend AI as a fully offline Android expense manager built specifically for college students.
2. **Slide 2 — Problem Statement:** Small daily cash/UPI spends add up quickly; paper notes get lost; spreadsheets are clunky on phones.
   *Speaker note:* Explain why students run out of allowance before month-end without clear daily limits.
3. **Slide 3 — Objectives & Success Criteria:** < 10s entry, exact to 1 paisa, 80%/100% alerts, explainable advisor, 100% offline.
   *Speaker note:* Highlight that offline privacy and exact calculations were our top priorities.
4. **Slide 4 — Scope (In vs Out):** Included (CRUD, budgets, charts, advisor, history, alerts, dark mode). Excluded (login, cloud sync, SMS reading, ML APIs, iOS/web).
   *Speaker note:* Explain how scoping kept the project realistic for a 6-day individual build.
5. **Slide 5 — Tech Stack:** Flutter, Dart (null safety), Material 3, `sqflite`, `provider`, `fl_chart`, `shared_preferences`, `flutter_local_notifications`, `intl`.
   *Speaker note:* Emphasize free, open-source tools with zero server or API cost.
6. **Slide 6 — System Architecture:** 4-layer diagram (`UI → Provider → Repository/Logic → SQLite`).
   *Speaker note:* Mention that screens never run SQL directly, keeping code clean and testable.
7. **Slide 7 — Database Design:** ER diagram (`categories`, `transactions`, `budgets`, `alerts`), foreign keys, and partial unique indexes.
   *Speaker note:* Point out why we store money as integer paise and how SQLite handles `NULL` in unique indexes.
8. **Slide 8 — Smart Advisor Rules:** Table of `SA-01` to `SA-07` with worked example (`₹6,000` budget, `₹3,659` spent).
   *Speaker note:* Stress that rules are deterministic and explainable — every tip shows the exact numbers used.
9. **Slide 9 — UI/UX & Material Design 3:** Teal palette (`#005C55` / `#80D5CB`), Light & Dark modes, icons + text + colour for accessibility, 48dp touch targets.
   *Speaker note:* Show how color is never used alone to convey income, expense, or warning states.
10. **Slide 10 — App Walkthrough (Screenshots):** Insert phone screenshots of Dashboard, Add Transaction, History, Budgets, Analytics, Advisor, Settings.
    *Speaker note:* Walk the examiner through adding one expense and watching the balance, chart, and budget bar update instantly.
11. **Slide 11 — Testing & CI Build:** GitHub Actions run `52466712161`, Flutter `3.50.4`, Dart `3.14.4`, `app-release.apk` (`51.31 MiB`), plus your real manual TC-01..TC-15 results.
    *Speaker note:* Be honest about automated CI results and manual phone verification.
12. **Slide 12 — Limitations, Future Work & Conclusion:** App lock, cloud backup, PDF/CSV export, receipt scanning. Thank you & Q&A.
    *Speaker note:* Summarize the value delivered and invite questions.

---

## 6. 30 Viva Questions with Simple Answers

1. **What is Smart Spend AI?** — An offline Android expense manager for college students that tracks income/expenses, manages monthly budgets, shows charts, and gives rule-based savings advice.
2. **Why did you choose Flutter?** — One Dart codebase produces fast native Android apps with rich Material 3 widgets and a strong package ecosystem.
3. **Why is the app completely offline?** — For student privacy, zero hosting cost, instant speed, and full functionality without internet or aeroplane mode.
4. **Why store money as integer paise instead of `double`?** — Floating-point math (`0.1 + 0.2`) causes tiny rounding errors; integer paise (`100 = ₹1`) are exact to 1 paisa.
5. **What architecture did you use?** — A 4-layer architecture: Presentation (`features/`), State Management (`providers/`), Repositories & Business Logic (`data/repositories/`, `core/`), and Storage (`sqflite`, `shared_preferences`).
6. **Why shouldn't screens run SQL directly?** — Separation of concerns makes code easier to read, test, debug, and change without breaking UI widgets.
7. **What state management did you use and why?** — `provider` (`ChangeNotifier`), because it is lightweight, official, easy to understand, and ideal for small-to-medium apps.
8. **What is SQLite / `sqflite`?** — A lightweight relational database stored as a single file directly on the Android device.
9. **What tables exist in your database?** — `categories`, `transactions`, `budgets`, and `alerts` (plus `settings` in the local web preview; `SharedPreferences` on Android).
10. **How do you guarantee only one overall budget per month in SQLite?** — SQLite treats `NULL` values as distinct in normal `UNIQUE` constraints, so we use a partial unique index: `CREATE UNIQUE INDEX ... ON budgets (month) WHERE category_id IS NULL`.
11. **What does `PRAGMA foreign_keys = ON` do?** — Enables foreign key enforcement on every SQLite connection so invalid `category_id`s cannot be inserted and used categories cannot be deleted.
12. **What happens if the user tries to delete a category with transactions?** — `ON DELETE RESTRICT` and a repository check block it and show a friendly error message.
13. **How do you prevent SQL injection?** — Every SQL query uses parameterised `?` placeholders instead of string concatenation.
14. **Why use `SharedPreferences` along with SQLite?** — `SharedPreferences` is ideal for tiny key-value preferences like `theme_mode` and `notifications_enabled`, while SQLite handles structured relational data.
15. **What is the Smart Advisor?** — A deterministic, rule-based engine (`SA-01` to `SA-07`) that evaluates spending records locally and displays prioritised savings tips with exact figures.
16. **Why rules instead of Machine Learning?** — ML needs large datasets, extra size/power, and often cloud APIs. Rules work immediately on small student data, are 100% offline, and are completely explainable.
17. **What is the safe daily spend formula?** — `(Remaining budget) ÷ (Days left in the month including today)`, rounded down to the paisa (zero if budget is already exceeded).
18. **Why does the advisor skip SA-04 to SA-07 when there are fewer than 7 expenses?** — To avoid misleading pattern advice when there is too little data; budget rules still work.
19. **When do SA-02 and SA-03 get skipped?** — When `SA-01` applies (budget already at or above 100%), so the user isn't flooded with redundant warnings.
20. **How do budget notifications work on Android 13+?** — We declare `POST_NOTIFICATIONS` in `AndroidManifest.xml` and request runtime permission using `flutter_local_notifications`.
21. **What happens if the user denies notification permission?** — Saving transactions still works; the error is caught safely and warnings appear inside the app.
22. **How do you stop duplicate 80% or 100% alerts in the same month?** — The `alerts` table records triggered thresholds with partial unique indexes so each level notifies only once per month.
23. **How do you validate user inputs?** — Amount must be numeric, `> 0`, ≤ 2 decimals, and ≤ `₹1,00,00,000`; category is required; date cannot be in the future; note ≤ 100 characters.
24. **How do you prevent duplicate transactions from double-tapping Save?** — The Save button is disabled immediately while the async save request runs.
25. **Which chart library did you use?** — `fl_chart` on Android (pie/donut chart for categories and bar chart for spending over time) and inline SVG charts in the local web preview.
26. **How is accessibility handled?** — Income/expense/warning states pair icons and text with color; minimum 48dp touch targets; clear empty states; Light/Dark themes.
27. **How is a week defined in Analytics?** — Monday to Sunday (business rule `BR-05`).
28. **How did you build the Android APK?** — Using a **GitHub Actions** cloud workflow (`.github/workflows/build_apk.yml`) that runs Flutter `3.50.4` on `ubuntu-latest`, adds `POST_NOTIFICATIONS` and Java desugaring, and outputs `app-release.apk` (`51.31 MiB`).
29. **What is core library desugaring and why was it added?** — It lets newer Java time APIs used by `flutter_local_notifications` run cleanly on older Android versions (`minSdk 24` / Android 7.0+).
30. **What are the biggest future improvements for v2.0?** — PIN/biometric app lock, encrypted database backup/restore, CSV/PDF export, recurring expenses, savings goals, and receipt scanning.
