# App Store compliance answers (1.0)

Everything App Store Connect asks about privacy, age rating, encryption and content rights for
Last Word, so it can be filled in one pass (#183, epic #188). Keep it in step with
`App/PrivacyInfo.xcprivacy` and the privacy policy (`web/share-worker/src/legal.ts`): when what
leaves the phone changes, all three change in the same PR.

## Before submitting (Hugo)

- [ ] **Domain, deploy, support email**: `lastwordbar.app` (#195). Follow "Go-live checklist" in
      `web/share-worker/README.md`: deploy the worker (adds the custom domains, `/privacy`,
      `/support`, `/terms` and the landing page; share links, the API, KV data and the AASA file
      are untouched), then Email Routing for `support@lastwordbar.app` (`SUPPORT_EMAIL` in
      `legal.ts`). The app builds its share and About links from `ShareLinks.baseURL`.
- [ ] **CloudKit**: CloudKit Console › `iCloud.com.hugodelahousse.BartendersDeal` › Schema ›
      Deploy Schema Changes… to Production. TestFlight and App Store builds use the production
      environment; until it's deployed, sync fails there with "unknown record type".
- [ ] **Privacy report** (optional check): Xcode › Organizer › the 1.0 archive › right-click ›
      Generate Privacy Report. It should list exactly what's under "Privacy manifest" below.
- [ ] **TestFlight upload from CI** (#232), once the new signing is on `main`:
      1. developer.apple.com › Certificates, Identifiers & Profiles › Certificates: revoke the
         "Apple Development" certificates created by the API key. Keep your Mac's own (its serial
         number is in Keychain Access) and every distribution certificate. Note how many are left.
      2. Actions › TestFlight › Run workflow on `main`, with a version that has a `CHANGELOG.md`
         section. Don't re-run the failed v0.4.0/v0.5.0 runs: they use the old script.
      3. The run is green, the certificate count hasn't changed, and the build finishes processing.
         In that build, check iCloud sync, a share link and Safari › Share › Last Word.
      4. If signing fails: Run workflow with "development signing" ticked, then revoke the
         certificate it made.
- [ ] Fill in App Store Connect with the answers below.
- [ ] Paste the review notes from `review-notes.md`.

## URLs for App Store Connect

| Field | URL |
|---|---|
| Privacy Policy URL | `https://lastwordbar.app/privacy` |
| Support URL | `https://lastwordbar.app/support` |
| Marketing URL (optional) | `https://lastwordbar.app/` |
| (Terms, linked from About and the pages) | `https://lastwordbar.app/terms` |
| (Support email, if asked) | `support@lastwordbar.app` |

They answer once the worker is deployed on the domain (go-live checklist above).

## App Privacy ("nutrition label")

**Do you or your third-party partners collect data from this app?** Yes.

| Data type | Collected | Purposes | Linked to the user | Tracking |
|---|---|---|---|---|
| User Content › Other User Content | Yes | App Functionality | Yes | No |
| Contact Info › Name | Yes | App Functionality | Yes | No |

Everything else: **not collected**.

Why:
- **Share links are the only data that leaves the phone and stays on our side.** When the user
  taps Share, the app uploads the recipe(s) (or their favorites with the recipes), the date and,
  if set, their sharing name ("Shared by Hugo"). It's stored in Cloudflare KV under a random id
  until someone asks for removal. Purpose: the link working (App Functionality).
- **Name**: the sharing name is free text the user types and can leave empty. It's published
  with the share, so it's declared.
- **Linked to the user: Yes, for both.** App Store Connect counts a name as a direct identifier
  that must be stripped before collection for data to be "not linked", and personal data as
  linked. We store the name as typed, together with the recipe. No account or device id is
  attached.
- **iCloud sync isn't "collection"**: recipes, bars, favorites and preferences sync through the
  user's private CloudKit database and iCloud key-value store, which we can't read.
- **Importing a recipe from a link isn't "collection"** (#205): the iPhone fetches the page the
  user gives it directly from that site and reads it on device. No server of ours or proxy is
  involved, and we never see the address. The site sees a normal request. The page's images are
  never imported; the saved recipe credits the page (`sourceURL`). The share extension passes
  Safari's copy of the page to the app through their App Group container, on the device; the app
  deletes it once the recipe opens.
- **Photos aren't collected**: menu and shelf scans are read on device (Vision, Apple's
  on-device model) and never uploaded or kept.
- **Apple Intelligence** (Foundation Models) runs on device. **Siri** requests go to Apple under
  its own policy, not to us.
- **No analytics, crash SDKs, ads or tracking.** Crash reports users share with developers come
  through Apple and aren't declared.
- **IP addresses**: the worker uses the client IP for its upload rate limit (in memory, not
  stored). Cloudflare's Workers Logs (`observability` in `wrangler.jsonc`) keep request metadata
  for a few days for operations and security; that's operational logging, not collection for a
  purpose on Apple's list, so it isn't declared. To remove any doubt, set
  `"observability": { "enabled": false }` before deploying. Hugo's call.

## Privacy manifest

`App/PrivacyInfo.xcprivacy` (app) and `App/MakeItWidget/PrivacyInfo.xcprivacy` (Live Activity).
Both are in the Release archive (checked with an unsigned archive build for #183).

- `NSPrivacyTracking` false, no tracking domains.
- Collected data types: Other User Content and Name, as above.
- Required-reason APIs, confirmed against the archive's imported symbols (`nm -u`):
  - **UserDefaults** `CA92.1` (the app's own preferences, bar, shopping list).
  - **File timestamp** `C617.1`: CocktailPlates' `RenderCache` trims its cache by modification
    date; `AppServices` reads the app binary's date for its seed version. Both inside the app's
    container.
  - Not used: system boot time, disk space, active keyboards.
- The widget and the share extension (`App/ShareExtension/PrivacyInfo.xcprivacy`) use none of
  them and collect nothing.
- The SwiftPM resource bundles (AppFeatures, CatalogKit, CocktailPlates, RecipeKit) are our own
  code linked into the app, covered by the app's manifest. No third-party SDKs ship (the only
  external package, swift-snapshot-testing, is test-only).

## Age rating

Target: **18+** (frequent alcohol references; Hugo's decision in #188).

| Question | Answer |
|---|---|
| Alcohol, Tobacco, or Drug Use or References | **Frequent** (it's a cocktail app) |
| Parental Controls / Age Assurance (in-app controls) | No |
| Unrestricted Web Access | No (links open in Safari; no in-app browser) |
| User-Generated Content | No: there's no feed or directory. A shared recipe reaches someone only through a link the sender gives them, like a file. Shares can be reported and removed (support page, README › Moderation). |
| Messaging and Chat | No |
| Advertising | No |
| Medical or Treatment Information, Health or Wellness Topics | No |
| Gambling, Simulated Gambling, Contests | No |
| Violence (cartoon, realistic, graphic), Horror/Fear | None |
| Profanity or Crude Humor | None |
| Sexual Content or Nudity, Mature or Suggestive Themes | None |
| Loot boxes | No |

**Age gate**: not required. Guideline 1.4.3 forbids apps that *encourage excessive* alcohol use;
it doesn't require an age gate for recipe apps. The 18+ rating, "Please drink responsibly" on the
pages and in the store description, and no drinking games or binge framing cover it.

## Export compliance

- `ITSAppUsesNonExemptEncryption = NO` is in the Info.plist (`project.yml`), so App Store
  Connect doesn't ask per build.
- If asked: "Does your app use encryption?" → only exempt encryption: HTTPS through Apple's
  `URLSession` (share links), CloudKit, nothing of our own. No export documentation, no French
  encryption declaration needed.

## Content rights

"Does your app contain, show, or access third-party content?" → **Yes**, and we have the rights:

- **Recipes**: the IBA official cocktails' specs (ingredients, measures, glass, garnish) are
  facts, credited in About with a link to the IBA list. Descriptions and methods are written for
  Last Word, not copied.
- **Art**: drink and bottle illustrations are ours, drawn procedurally or generated for this app
  (#182 makes the bottle art generic and drops brand labels).
- **Fonts**: Big Shoulders Display, Cormorant Garamond and IBM Plex Mono, under the SIL Open
  Font License 1.1, license files bundled (CocktailPlates `Resources/Fonts`), credited in About.
- **Brand names** (common brands on ingredient pages): nominative use, no logos, no endorsement.
  The Terms of Use page carries the disclaimer (`legal.ts`); #182 settles the final wording.

## Entitlements for distribution

- **aps-environment**: `development` in `project.yml`; the App Store export (`scripts/testflight`,
  method `app-store-connect`) re-signs with the App Store profile, whose `aps-environment` is
  `production` (checked in the local "iOS Team Store Provisioning Profile:
  com.hugodelahousse.BartendersDeal", December 2026). The script checks the exported app has it
  before uploading.
- **iCloud**: container `iCloud.com.hugodelahousse.BartendersDeal` (CloudKit) and the key-value
  store. Needs the schema deployed to Production (checklist above).
- **Associated domains**: `applinks:lastwordbar.app`, plus the old
  `applinks:bartenders-deal-share.delaho-h.workers.dev` so links sent before #195 still open the app.

## In the app

Ingredients › **About Last Word** (a quiet line at the foot of the page, out of every journey's
way): version and build, Privacy Policy, Support, Terms of Use, the IBA attribution, font
licenses.
