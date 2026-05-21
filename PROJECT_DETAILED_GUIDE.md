# The Sentinel - Detailed Project Guide

## 1) What this project is

**The Sentinel** is a Flutter-based AI compliance auditing platform for teams that verify documents (invoices, contracts, IDs, manifests, and similar files).

It is designed for two user roles:

- **Admin**: defines and deploys compliance policies, monitors team risk, and manages users.
- **Auditor**: scans documents from file/camera, gets AI verdicts, and logs results to the cloud.

Core idea:

1. Admin writes policy in plain English.
2. AI converts policy to structured JSON rules.
3. Auditors scan documents.
4. AI checks document against active rules.
5. Result is stored, scored, and shown in dashboards/reports.

---

## 2) How it works (end-to-end flow)

## Authentication and startup

- App entry is in `lib/main.dart`.
- Firebase initializes first.
- `AuthService` (`lib/services/auth_service.dart`) listens to auth state and loads user profile from Firestore.
- Routing is role-aware:
  - Admin routes: `/admin`, `/analytics`, `/management`
  - Auditor routes: `/auditor`, `/history`, `/report`
- If Firebase setup is invalid, app shows `FirebaseSetupErrorScreen`.

## Rule creation and deployment (Admin)

In `AdminDashboardScreen`:

1. Admin enters policy text.
2. `VerificationEngine.parseRules()` sends policy to Groq LLM and gets strict JSON.
3. JSON preview is shown for validation.
4. On deploy, `FirestoreService.deployRules()`:
   - deactivates previous active rules for that team
   - creates a new active rule version
5. `NotificationService.notifyTeamAuditors()` writes notifications for team auditors.

## Scan pipeline (Auditor)

In `AuditorDashboardScreen`, `_handleScan()` runs the main pipeline:

1. Check connectivity.
2. Fetch active team rules from Firestore.
3. If input is PDF, rasterize first page to image.
4. Optimize image and send to Groq vision model.
5. Parse AI JSON response into `VerificationReport`.
6. Upload evidence image to Firebase Storage (with graceful fallback).
7. Build `ScanModel`.
8. Generate tamper-evident SHA-256 hash via `AuditService`.
9. Save scan to Firestore.
10. If failed scan, notify admin.
11. Open `ReportScreen` with full result details.

## Reporting and analytics

- `HistoryScreen`: chronological team scan log.
- `ReportScreen`: single scan details + export options.
- `AnalyticsScreen`: charts, pass/fail metrics, anomaly detection, auditor performance.
- `ReportExportService`:
  - PDF monthly dossier generation
  - Excel audit archive generation

---

## 3) Tech stack

## Frontend/UI

- **Flutter** (Dart)
- **Provider** for app state (`AuthService`, rules provider)
- **Google Fonts** for custom branding
- **fl_chart** for analytics visualizations
- **flutter_markdown** for rich violation details

## Backend services (BaaS)

- **Firebase Core**
- **Firebase Auth** (email/password auth)
- **Cloud Firestore** (users, rules, scans, notifications)
- **Firebase Storage** (scan evidence uploads)
- **Firebase Messaging** + local notifications

## AI and document processing

- **Groq API** for:
  - policy text -> JSON rules parsing
  - multimodal image-based compliance analysis
- **image** package for resizing/compression
- **pdfx** for PDF page rasterization

## Export and sharing

- **pdf** and **printing** for report generation/share
- **excel** for spreadsheet exports

## Platform/build

- Android: Gradle Kotlin DSL (`android/*.gradle.kts`)
- iOS: standard Flutter Runner plist setup

---

## 4) Code structure explanation

## Entry and routing

- `lib/main.dart`
  - App bootstrap
  - Firebase initialization guard
  - Theme + route generation + route protection

## Models

- `lib/models/user_model.dart`: user identity, role, team, status
- `lib/models/rules_model.dart`: policy version, raw policy, parsed JSON, metadata
- `lib/models/scan_model.dart`: scan payload, AI output, timing, storage URL, hash

## Services

- `auth_service.dart`: sign-in/register/reset/sign-out, user profile hydration
- `firestore_service.dart`: read/write abstraction for rules/scans/users
- `verification_engine.dart`: AI integrations (rules parsing + scan analysis)
- `audit_service.dart`: SHA-256 integrity hashing/verification
- `storage_service.dart`: image upload + progress stream
- `notification_service.dart`: notification persistence and local display
- `compliance_score_service.dart`: weighted scoring + grade mapping
- `report_export_service.dart`: PDF/Excel generation
- `test_data_injector.dart`: synthetic data seeding for analytics tests

## Screens

- `login_screen.dart`: authentication + registration UI
- `admin_dashboard_screen.dart`: policy authoring/deployment + admin monitoring
- `auditor_dashboard_screen.dart`: evidence capture + scan execution
- `report_screen.dart`: decision details + export actions
- `history_screen.dart`: stream-based scan history
- `analytics_screen.dart`: KPI dashboard and charts
- `team_management_screen.dart`: invite simulation + deactivation
- `notifications_screen.dart`: in-app directive feed
- `firebase_setup_error.dart`: setup diagnostics

## Provider

- `providers/compliance_rules_provider.dart` stores current policy text/JSON in memory.

---

## 5) Security and integrity design

- Role-based route protection in app routing.
- User active-status check at login (`isActive` gate).
- Rule versioning with single active version per team.
- Scan integrity hashing (SHA-256) to detect tampering.
- Team-scoped Firestore queries (`teamId` isolation pattern).
- Notification trail persisted in Firestore.

Note:
- API keys should always be injected securely via build/runtime variables.

---

## 6) Why this architecture is useful

## Operational advantages

- **Fast policy iteration**: Admin writes plain English instead of hand-coding rules.
- **Consistent audits**: same active rules are enforced across all auditors.
- **Traceability**: every scan carries metadata, timestamps, and integrity hash.
- **Scalable workflow**: cloud-backed streams support team dashboards in real time.
- **Actionable monitoring**: analytics quickly surface anomalies and weak points.
- **Export-ready compliance**: one-click PDF and Excel for stakeholders/regulators.

## Engineering advantages

- Clear separation of concerns (models/services/screens).
- Firebase-first architecture reduces backend ops complexity.
- Provider keeps state management lightweight and readable.
- Modular services make future refactoring/replacement easier (e.g., switch AI vendor).

---

## 7) Suggested improvements (next version)

1. Move all secrets to secure config only (no fallback keys in source).
2. Add Firestore Security Rules documentation and strict enforcement examples.
3. Add repository/unit/widget tests for:
   - `VerificationEngine` response parsing
   - `AuditService` hash verification
   - admin deploy flow and scan flow happy/failure paths
4. Introduce typed DTO validation for AI JSON before use.
5. Implement server-side notification dispatch (Cloud Functions) for FCM fan-out.
6. Add CI checks (`flutter analyze`, `flutter test`, formatting).

---

## 8) Quick mental model

- **Policy brain**: `AdminDashboardScreen` + `VerificationEngine.parseRules()`
- **Scan engine**: `AuditorDashboardScreen._handleScan()` + `VerificationEngine.analyzeDocument()`
- **Data backbone**: `FirestoreService` + Firebase collections
- **Trust layer**: `AuditService` hash
- **Insight layer**: `AnalyticsScreen` + `ReportExportService`

If you understand those five layers, you understand the project.
