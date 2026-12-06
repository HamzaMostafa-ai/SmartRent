# Apartment Management (Flutter)

Local-first rent manager: units & residents, rent tracking, WhatsApp bill reminders,
expense log, net-gain dashboard, and PDF/CSV transcripts. All data lives in SQLite on the phone.

## Build the APK

### A) GitHub Actions (no local Android Studio)
1. Push this folder to a GitHub repo's `main` branch.
2. Open Actions > "Build Release APK" > download the `rent-manager-release-apk` artifact.

### B) Locally
```bash
flutter pub get
bash tool/setup_android.sh      # creates android/, patches manifest, generates icons from the logo
flutter build apk --release     # build/app/outputs/flutter-apk/app-release.apk
```

`tool/setup_android.sh` runs `flutter create` only if `android/` is missing, adds the
`<queries>` block for WhatsApp (Android 11+), and names the app "Apartment Management".

## Notes
- Phone numbers: `01012345678` is converted to `201012345678`; `+` / `00` prefixes are respected.
- Net gain = rent collected (by billing month) minus logged expenses.
- Exports try the public Downloads folder, then fall back to app storage; use "Share or open" to move the file anywhere.
- Schema additions vs. the spec: `apartments.is_archived`, `rent_payments.payment_method`, `expenses.receipt_note`.
