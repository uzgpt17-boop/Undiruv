# UNDIRUV PRO — Flutter Collector App

This is a native Flutter/Dart Android application for collection employees. It is separate from the existing web admin application at the repository root.

## App scope

- Collector-only authentication using the existing Supabase Auth accounts (username plus the @undiruv.local email suffix).
- Active collector profile verification; other roles are rejected by the mobile app.
- Assigned customer portfolio, category filters, and local search.
- Customer detail, debt history, payment history, contact editing, and payment promises.
- Payment recording, payment history, unpaid-to-cashier list, and cash handover requests.
- Employee reminders, read status, and promise completion.
- Offline customer portfolio and encrypted local payment queue.
- Idempotent payment sync using the record_customer_payment_offline RPC.
- Local customer and queued-operation data encrypted with AES-GCM; encryption key held in Android secure storage.
- Supabase RLS remains the source of authorization. The app never contains a service-role key.

## Offline and security behaviour

1. First sign-in and the initial assigned-portfolio download require an internet connection.
2. The app caches only records returned for the signed-in employee under the existing RLS rules.
3. Offline access is limited to 24 hours after the last successful server-side profile verification.
4. Payments recorded offline are stored as pending and do not count as server-confirmed until the Supabase RPC accepts them.
5. Every offline payment has a UUID idempotency key, so retries do not create duplicates.
6. When the network returns while the app is active, the queue is retried and the portfolio is refreshed.
7. Logging out clears the local portfolio, pending queue, and the local encryption key.
8. Promise creation, contact editing, and cashier handover require internet. These operations are not falsely shown as completed offline.

## Build

The GitHub Actions workflow .github/workflows/flutter-apk.yml generates the Android platform, installs the Flutter dependencies, runs formatting/analyzer/tests, and builds the release APK.

Required public build defines:
- SUPABASE_URL
- SUPABASE_PUBLISHABLE_KEY

The publishable key is public-client configuration. Never put the Supabase service_role or secret key into this app.

The APK is uploaded as the workflow artifact UNDIRUV-Yiguvchi-Android-APK.
