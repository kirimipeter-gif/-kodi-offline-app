# KODI. — Offline Android Launch Build

**Tagline:** Rent. Fast. Easy.  
**Brand colours:** Orange, white and black.  
**Product:** A direct owner-to-customer rental-property marketplace.

This is an offline-first Flutter source project. Accounts, property records, rate settings and moderation records are stored locally on the Android device using SQLite; copied listing photos are stored in the app documents directory.

## Included in this source version

- Separate Owner and Customer accounts; multiple local accounts can be created and switched on one phone.
- Email/password login for local customer and owner accounts.
- Private administrator access, separate from public registration. Long-press the KODI. logo on the welcome/login screen to open the private admin entry.
- First administrator setup: create a private username and a password of at least 10 characters. Do this yourself before allowing anyone else to use the device. The password is stored as a salted hash, not as plain text and not hardcoded in source.
- Admin dashboard to approve, suspend, return to review, and permanently remove owner listings.
- Admin-controlled daily listing rate, initially KSh 50. Seven-day and 30-day amounts are calculated from the current daily rate.
- Rate-change history stored locally. New rates are for new listing periods/renewals; existing periods are not repriced by this offline prototype.
- Owner property creation, photo selection, pause/resubmit and removal.
- New owner listings start as **Pending approval** and are not shown to customers until an administrator approves them.
- Customer browse/search by keyword, category and county; all 8 agreed categories and all 47 Kenyan counties.
- Direct phone and WhatsApp launch actions.
- Orange, white and black KODI. visual identity.

## Important offline limitations and security notes

- This is a local prototype. Accounts, properties, moderation and rate changes exist only on the phone where they were created. Admin cannot moderate listings stored on other people's phones until cloud services are added.
- The KSh rate is a local setting only. No real payment collection, M-Pesa verification, automatic paid activation or timed listing expiry is implemented in offline mode.
- Calling and WhatsApp require a working network and the relevant phone app.
- The private admin entry is intentionally not shown as a public registration role. However, offline device-level protection is not equivalent to server-side security. Anyone who gets the unlocked device before the first admin setup could claim the initial admin account. Secure the device and set up admin first. Do not treat local admin controls as protection against a technically skilled person with device access.
- Admin credentials are not embedded in the APK. The administrator chooses them during first-run setup. Keep the password private and do not share it.
- Listings and accounts are not shared between phones. There is no nationwide public marketplace until cloud sync is built.

## Build the Android APK

Requires Flutter stable, Android Studio, Android SDK and a connected Android device or emulator.

1. Open a terminal in this project folder.
2. Generate the Android platform scaffold:

   ```bash
   flutter create --platforms=android --org ke.co.kodi --project-name kodi_offline .
   ```

3. Install dependencies and analyze the project:

   ```bash
   flutter pub get
   flutter analyze
   ```

4. Connect an Android phone with USB debugging enabled, or start an emulator:

   ```bash
   flutter run
   ```

5. Build a release APK:

   ```bash
   flutter build apk --release
   ```

   APK output: `build/app/outputs/flutter-apk/app-release.apk`.

The repository includes a GitHub Actions workflow at `.github/workflows/build-android-apk.yml`. After uploading the project files to a GitHub repository, open **Actions → Build KODI Android APK → Run workflow**. Download the APK from the completed workflow's **Artifacts** section. A successful CI build is still not a substitute for installing and testing on a real Android phone.

For a Play Store release, configure a private signing key and complete Google Play requirements. Do not publish an unsigned/debug APK as a production release.

## Future cloud upgrade

A later engineering phase can add Supabase authentication, cloud database/storage, synchronisation, server-side admin roles and audit logs, server-enforced listing moderation, listing expiry, verified Safaricom Daraja callbacks and payment reconciliation. Never put service-role keys, database passwords or Safaricom secrets in the mobile application or public repository.

## Updated launch requirements (December 2026)

See `docs/UPDATED_LAUNCH_POLICIES.md` for the agreed final rules, including the official supplied logo, six-photo limit, 250-word description limit, 30-day standard listing cap, global 14-day promotion cap (including KSh 0), admin moderation, content protection, edit restrictions and app menu.

The source now includes the supplied logo asset, photo-only multi-image selection capped at six, description word-count validation, an admin control for platform-wide promotional rate/duration, support for a zero standard rate, and an Android `FLAG_SECURE` setting injected by the GitHub Actions build workflow.

**Not yet production-complete:** This remains an offline prototype. Campaign expiry and paid listing lifecycle enforcement across devices, listing edit/review workflow, fully functional dark/light theme and final legal/help/contact pages still require implementation and testing. Offline records cannot enforce a platform-wide promotion across separate phones. These are required before public launch or before describing the app as production-ready. The build workflow must complete successfully and the APK must be installed and tested on a real Android device.
