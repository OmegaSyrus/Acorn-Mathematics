# Acorn Math: Arithmetic · Google Play distribution

**Hold release.** The pilot uses Google Play. Start with an internal install and purchase test, then invite families to a closed test. The checks below track distribution separately from the [device test record](launch-preparation.md).

**Current build · 0.81.0 (102)** — unsigned APK and AAB inspected locally. No Play upload or billing integration. See the [listing draft and export notes](store/README.md).

## 1. Confirm the offer

- [x] Google Play listing and splash use **Acorn Math: Arithmetic**. Android launcher uses **Acorn Math**.
- [x] Use the [open-jaw dragon and foreground claw](store/play-feature.png), green sessile oak splash, Bolt with a solo acorn on both colour icons, and the leafless ± themed icon. Keep the original in-game treasure room. Reserve the autumn assets for later.
- [x] Offer Lava Caves level 1 free. The rest of this game is paid.
- [x] Set the offer to US$4.99 once for all of Arithmetic on this installation. All child profiles share access. See [billing and restore](play-billing.md).
- [ ] Confirm launch countries, local prices and migration for existing sideload families.
- [ ] Finish organization verification when the D-U-N-S number is ready. Match the legal name and address to the business record. Prepare website verification, public developer contacts, payments profile, support address and intended age groups.

## 2. Protect existing saves and settle signing before the first upload

- [x] The recovered sideload certificate matches the recorded 0.73.0 certificate and the installed 0.78.0 APK on SM-T227U. Only the separate QA app was found on SM-S901W. No upgrade was performed during this check.
- [ ] Store the sideload key and credentials separately in secure backups. Restrict access and change the disclosed password on a verified backup while retaining the key and certificate. Keep signing materials out of Git, logs and build artifacts.
- [ ] Check existing Play app registration and signing enrollment. Keep the sideload key for sideload upgrades. For Play use a dedicated upload key and Play App Signing. A newly generated Play signing key cannot update an installation signed with the old key directly. Before enrollment decide whether to use a distinct Play package for side-by-side testing or retain the package with a tested migration path. Check associated services and package registrations before changing IDs. Do not upload the sideload key by default.
- [ ] Preserve the tablet installation. Verify a backup and restore with disposable data, then test an in-place signed sideload upgrade from code 99. Use a separate device or preserved fixture for 0.73.0 compatibility. Never downgrade the tablet to recreate an old test.

## 3. Assemble one candidate

- [x] [PR 90](https://github.com/OmegaSyrus/Acorn-Mathematics/pull/90) merged release work and ten levels including multiplication and division. [PR 91](https://github.com/OmegaSyrus/Acorn-Mathematics/pull/91) added the family content client.
- [x] Verify a local unsigned Gradle bundle and a separate unsigned sideload APK. The bundle passed bundletool validation. Confirmed target API 36, ARM64 and ARMv7, game data, splash, and icon resources.
- [ ] Review newer Ellwynn dialogue and dice lesson changes on the local arithmetic branch before freezing. Check dice, weapons, clips, menu, saved crossings and all four operations in every world.
- [ ] Reserve an unused release code above 102 after checking Play Console and Git. Regenerate the game manifest and publish it for the selected build. Verify the name and level data in a parent report. Keep acorn-math stable.
- [ ] Configure the upload key and signed bundle build. Check current API and native library requirements, the Play-delivered certificate, launcher, device compatibility and migration.
- [ ] Run the full battery on the frozen revision. Record revision, artifact hashes, signing certificate, device models and results. Repeat clean install, update, resume, offline play, sound, PIN, shop, boss, 4:3 and wide-screen tests. Verify launcher masks and cold start.

## 4. Implement and test the unlock

- [x] Implement the full-game gate and PIN-protected purchase and restore controls. Keep earned gems separate.
- [ ] Activate `acorn_arithmetic_full` at US$4.99 in Play, deploy the [verification service](play-billing.md), configure the public licensing key and upload signer, and check the localized price on a Play install.
- [ ] Let a guest finish the entire first crossing, miniboss, boss, rewards and replays. Test map, level picker, deep links, resume and cloud restore so locked paths remain consistent without erasing progress.
- [ ] Verify purchases and grant access only after payment completes. Acknowledge once, never consume. Restore ownership on launch, resume and reinstall. Test pending, canceled, declined, refunded and revoked purchases, account changes, network loss and duplicate events. Preserve verified offline play.
- [ ] Test the same purchasing account on a second device and verify siblings' saves stay separate. Test a supervised device with an adult. Keep parent linking optional for guest play.

## 5. Prepare the listing and parent experience

- [ ] Reconcile the backend's local changes with its main branch. Verify matching database migrations, API and family settings before enabling goals, agent access or content packs in production. Keep unverified features out of the listing.

- [ ] Complete Acorn Grown-ups acceptance with fictional profiles. Check email and Google sign-in, QR pairing, consent, limits, reports, restore, deletion, unlinking and isolation between families and games. Check optional read-only parent agent access, expiry and revocation before advertising it.
- [ ] Confirm the privacy and account deletion URLs, support contact, data inventory including SDKs, retention, Data safety, target audience, Families policies, ads declaration, app access for reviewers, content rating and rights to all media.
- [ ] Use the [512 px icon](../art/icon/icon.png) and [1024 × 500 feature](store/play-feature.png). Capture actual phone and tablet gameplay with fictional profiles. Show a crossing, boss, map, heroes, shop, multiplication and division. Label paid content accurately. Check the listing preview and explain the free boundary upfront.

## 6. Run the pilot through Google Play

- [ ] Internal track — add adult Google accounts, distribute the opt-in link privately, confirm installation and updates through Play, and test a full purchase and restore. Add billing testers separately under license testing and verify a test payment method before purchase.
- [ ] Closed track — select families by email list or Google Group. Move participating internal testers out of the internal test first. Invite parents to opt in, install from Play, finish Lava 1, test the unlock, return the next day and provide private feedback. Use license testing for free simulated purchases. Track membership alone does not waive purchase charges.
- [ ] For personal accounts created after 13 November 2023, maintain at least 12 continuously opted-in closed testers for 14 consecutive days before applying for production access. Recruit extras and document actual use, feedback and fixes. Check the account dashboard for applicable requirements.
- [ ] Resolve crashes, broken purchases, blocked progression, save loss or cross-family disclosure before launch. Verify reviewer access and submit for production approval. Confirm launch countries, support owner, monitoring and a higher-code recovery build.

### Google references

[Testing tracks](https://support.google.com/googleplay/android-developer/answer/9845334?hl=en) · [Production access](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en) · [Android signing](https://developer.android.com/studio/publish/app-signing) · [Billing integration](https://developer.android.com/google/play/billing/integrate) · [Test purchases](https://developer.android.com/google/play/billing/test) · [Families](https://support.google.com/googleplay/android-developer/answer/9893335?hl=en)
