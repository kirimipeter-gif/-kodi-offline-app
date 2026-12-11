# KODI. Updated launch policies

## Brand
Use the supplied official KODI. logo in `assets/kodi_logo.png`. Preserve its orange house/wordmark, underline and exact tagline styling. Do not substitute a text-only logo.

## Listing content
- Photos only; video upload is not supported.
- Maximum 6 photos per property listing.
- Description maximum 250 words. Validate on save; display a live word count.
- Listing identity is the property, not the advertiser's paid time. A paid listing period cannot be repurposed to advertise a different property.
- Proposed edit policy: minor corrections (spelling, description, rent, contact and replacement photos within the six-photo limit) may be submitted for review. Changing the actual property, county/town, category or property identity requires a new listing and a new paid period. Material edits may be held for admin review. Edits never extend expiry.

## Listing periods and rates
- Standard listing period: maximum 30 days per purchase.
- Standard daily rate initially KSh 50; administrator may change it to any non-negative amount.
- Seven-day and 30-day package totals are calculated from the active daily rate.
- A rate change applies to new listings and renewals. Already-paid active periods retain the price and expiry agreed at purchase.

## Platform-wide promotions
- A promotion is a campaign set by the administrator and applies consistently to all advertisers and eligible listings during its active window.
- Promotional daily rate may be KSh 0.
- Promotion start and end are admin-controlled; campaign maximum is 14 days.
- The promotion ends automatically. New/renewed listings then use the standard rate.
- A listing activated during a promotion must not receive free time beyond the campaign end. No listing can exceed the 30-day maximum period. Any extension after campaign end uses the prevailing standard rate.

## Administration
- Separate, private admin access; no public admin registration option.
- Admin can approve, suspend, return for review and remove listings.
- Admin can change standard rates and configure/disable platform-wide promotions.
- Admin credentials must be established privately and never hardcoded in the source or APK.

## Content protection
- Android `FLAG_SECURE` is applied by the GitHub Actions Android build workflow to block ordinary screenshots and most screen recordings on supported Android versions.
- App UI should not expose copy, save, download or share controls for listing text/photos. Do not enable text selection on protected listing content.
- No mobile app can guarantee prevention of all capture (for example, an external camera, rooted/modified device, or compromised OS). Do not market this as absolute protection.

## App menu
Include Settings, Dark/Light Mode, App Version, Help & FAQs, Contact Us, About KODI., Terms & Conditions and Privacy Policy. Before public launch, replace placeholder help/contact/legal content with reviewed, real information. Theme switching and all menu destinations must be tested before release.

## Offline limitation
These controls are local to one device in the offline build. Platform-wide campaign enforcement across multiple phones, shared listing moderation, paid activation, exact expiry enforcement and administrator authority across all users require the later cloud backend. The offline app is a local prototype and must not be represented as a live nationwide marketplace.
