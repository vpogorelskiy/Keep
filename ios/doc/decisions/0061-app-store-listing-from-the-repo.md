# 0061. The App Store listing is uploaded from the repo (2026-12-08)

Status: Accepted (KEEP-165)

**Decision:**
- The listing is tracked under `ios/fastlane/`: `metadata/` in deliver's layout (20 store languages),
  `age_rating.json`, `in_app_purchases.yml` (the tips) and `tip_review_screenshot.png`. `check_metadata` checks
  it offline.
- `upload_metadata` runs deliver for the Release app with no binary, no screenshots, no new version and no
  submission. `upload_tips` writes the tips of the Release and Beta apps through the App Store Connect API,
  finding each by product ID. Both take `dry_run:true`. `verify_metadata` reads everything back.
- The repo is the source of truth: an upload overwrites what was typed into App Store Connect. The dry run
  shows those values first. A tip's country availability is the exception: it's set once, then left alone.
- The App Review contact comes from `KEEP_REVIEW_*` environment variables. The files hold no personal contact
  details, and the lanes never print them.

**Why:** Texts typed into App Store Connect have no review or history and can't be repeated. The repository
becomes public, so the contact can't be a tracked file.

**Rejected:**
- *Typing the listing and the tips into App Store Connect:* 20 languages of five fields, plus three purchases
  with 20 languages each, in two apps.
- *deliver's `review_information/*.txt` for the contact:* tracked personal data. `check_metadata` fails on any
  file there but `notes.txt`.
- *Our own API upload for the listing too:* deliver already does it and is maintained.
- *`fastlane produce` / `create_app_in_app_purchase` for the tips:* they need an Apple ID login with
  two-factor codes, not the API key, and use the old purchase endpoints.
- *Submitting from the lane:* submitting is a release decision, made by hand.

**Consequences:**
- A text change is a commit, then `upload_metadata` (and `upload_tips` for tip texts).
- A new app language that App Store Connect offers needs a metadata folder, tip texts and an entry in
  `AppStoreMetadata::STORE_LOCALES`.
- Only an editable version can be changed; after release, the next version must exist first.
- Support and marketing URLs are added as `metadata/<locale>/support_url.txt` and `marketing_url.txt`.
- The privacy policy URL is `metadata/<locale>/privacy_url.txt`, required in every locale: the policy file the
  app opens (`AppLinks`), in the locale's language (KEEP-161). The App Privacy answers (the label) aren't in
  the repo: fastlane uploads them only with an Apple ID login (`upload_app_privacy_details_to_app_store`), not
  the API key, so they're entered in App Store Connect by hand.
