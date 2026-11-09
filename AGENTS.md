# Project verification

- Native SwiftUI app, iOS 18 minimum; Xcode 26 SDK supplies iOS 26 system styling. Keep newer APIs behind availability checks.
- `project.yml` is the XcodeGen source of truth. Run `xcodegen generate` after adding sources or targets.
- Tests: `xcodebuild -project LamyneeBooking.xcodeproj -scheme LamyneeBooking -destination 'platform=iOS Simulator,name=iPhone 16e' -derivedDataPath build/Verification test -quiet`.
- Release check: `xcodebuild -project LamyneeBooking.xcodeproj -scheme LamyneeBooking -configuration Release -destination 'generic/platform=iOS Simulator' -derivedDataPath build/ReleaseVerification build -quiet`.
- Web reference: sibling `../frontdeskai/apps/lamynee-booking`. iOS calls REST endpoints through `LamyneeAPIService`, not the Supabase Swift SDK. Native `/api/ios/*` routes live in `apps/lamynee-booking/src/app/api/ios/[...path]/route.ts` with helpers in `src/lib/ios/`.
- DEBUG builds auto-start a localhost-only preview as user `0814272b-2e97-41cd-96f5-c9f865909179` when `next dev` is running on `127.0.0.1:3001`; pass `--disable-local-dev` to keep the normal login screen (UI tests do this). Release builds still require real sign-in.
- Keep secrets in the existing local xcconfig setup; do not print or commit them. UI tests override session defaults for their process only and never submit sign-in or booking mutations.
