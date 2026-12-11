# Implementation status for this updated package

## Present in source
- Official supplied KODI. logo asset is bundled and used on welcome screen.
- Listing creation selects images only (no video picker), maximum six photos.
- Description live word counter and save-time maximum of 250 words.
- Admin can set standard daily rate to zero or a positive amount.
- Admin can configure a platform-wide promotional daily rate and a campaign duration capped at 14 days.
- Existing admin moderation controls remain: approve, suspend, return to review, permanently remove.
- Main app has a three-dot menu with the agreed entries.
- GitHub Android workflow sets Android `FLAG_SECURE` to block ordinary screenshots and most screen recording on supported devices.

## Policy specified but still requires engineering before launch
- Enforce maximum 30-day listing purchase/expiry and exact renewal behaviour.
- Enforce promotion campaign end against every eligible listing, including the rule that a listing created near campaign end cannot receive free days beyond campaign end.
- Make the promotion truly platform-wide. Offline data is local to one phone; cloud/server enforcement is required for all advertisers on separate phones.
- Implement controlled editing: minor changes can be submitted for review; changing property identity/location/category requires a new listing and new paid period; edits do not reset expiry.
- Implement real dark/light theme switching and complete Settings/help/contact/legal pages with reviewed content.
- Add robust password hashing (a modern password KDF), secure local secret storage, and cloud-side authorization in the future backend. The current prototype's local salted SHA-256 is not production-grade password storage.
- Add full privacy/security review, accessibility, QA, and real-device testing.

## Build status
No APK is included in this source package. GitHub Actions must run and pass `flutter analyze` and `flutter build apk --release`; then the artifact must be installed and tested. Do not treat source upload as proof of a successful build.
