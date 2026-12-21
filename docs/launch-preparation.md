# Acorn Math launch preparation

**Release candidate 0.75.0 · Android code 96 · package `com.omegasyrus.acornmath`**

The game works offline. This candidate keeps the Family button and network sync off in release builds until a production API is set. Editor and debug builds still use staging. Decide whether the first public launch includes the parent website before preparing the store listing.

## Terrence's first two steps

1. **Find the signing environment.** Open the Claude project that built [0.73.0](https://github.com/OmegaSyrus/Acorn-Mathematics/pull/78). Use the request below. Keep the keystore and its password out of Git, chat and release attachments.
2. **Prepare Family sync if you want it at launch.** Sign in to the [Supabase dashboard](https://supabase.com/dashboard/projects). Find the organization that owns Acorn. Check for an existing production project first. The current project whose reference starts with `maphrtpq` is staging. Leave it intact. The [production walkthrough](#set-up-family-in-production) below starts from that point.

### Request for the previous Android builder

> In the same build environment that signed Acorn Math 0.73.0, check whether the original Acorn release keystore is available. Tell me only whether the signing certificate matches the SHA-256 below. If it matches, build the approved release commit with tools/android/build_apk.sh and return the signed APK, its file SHA-256 and the commit ID. Keep the keystore and passwords private. If the key is missing, stop and tell me where its secure backup or environment configuration was managed.

The public **certificate** fingerprint was verified on the archived 0.25.0 APK and matches the abbreviated fingerprint in [the later build notes](https://github.com/OmegaSyrus/Acorn-Mathematics/pull/78).

```text
f51ca04bbc25f722a827422acc745021ffb4dfe4d5348bae46faf4032b8f8783
```

Each APK has a different **file** hash. The signing certificate should stay the same for a sideload upgrade. A prior APK identifies the certificate but does not contain the private signing key. If the original builder no longer has it, check the organization's encrypted backups and any Play Console signing enrollment before deciding how to proceed. Preserve the installed app and its data. See [Android app signing](https://developer.android.com/studio/publish/app-signing).

## Release checklist

| Gate | Evidence to collect | Status |
|---|---|---|
| Code | Record final game and backend commit IDs. Integrate the weapons branch and any separate polish branches selected for launch. Check that version and code are unused. | Open |
| Automated tests | Run the full battery from the final commit. Keep the summary and logs. See [test instructions](test-battery.md). | Repeat after merges |
| Android package | Build an APK for sideloading. Verify ID, code, ABIs, content, internet permission and original signer. | Unsigned package inspected. Signature pending |
| Device | Perform the upgrade and clean-install checks below. Record device, Android version and results. | Open |
| Family | Either publish the production service, website and game together, or keep Family disabled and remove online promises from the listing. | Offline default |
| Store | Choose distribution channel, regions, price and age audience. Confirm current store requirements and appropriate package format. For a Play launch prepare a signed app bundle in addition to the sideload build. | Open |
| Privacy and support | Confirm data collected in the chosen build, retention, consent, guest behavior, deletion, support email and public privacy policy. Review child-directed app disclosures and complete the store questionnaires. | Open |
| Listing | Approve title, short description, icon, launch screen, phone and tablet screenshots, promo art and optional trailer. Verify art, music and voice licensing records. | Open |
| Pilot | Have a few families try a new profile, a difficult crossing, the shop and returning to a save. Track issues and retest fixes. | Open |
| Launch | Name the release owner, log the signed artifact hash, choose rollout date and monitoring window, and record the previous known-good build and a rollback plan. | Open |

### Build and test

Run these from a clean game checkout with Godot 4.7.2 and Python with Pillow. The battery uses separate temporary player folders on Windows and Linux. Linux with Xvfb also captures rendered screen checks. A headless run exercises input and game logic without taking screenshots.

```sh
python3 -I tools/battery/run_battery.py --suite all
```

In the existing Linux signing environment, configure the SDK, JDK, export templates and release environment variables listed in [build_apk.sh](../tools/android/build_apk.sh). Keep the secrets in the build environment. The script runs [the APK verifier](../tools/android/verify_apk.py), including [Android's signature check](https://developer.android.com/tools/apksigner).

```sh
bash tools/android/build_apk.sh build/acorn-0.75.0.apk
sha256sum build/acorn-0.75.0.apk
```

If the version changes, update `export_presets.cfg`, `logic/core/build_info.gd`, and `docs/contract/samples/manifest.json` together. Verify the final release on a real device, including any new polish. Keep the game and backend save schemas consistent when adding fields.

### Tablet acceptance

- [ ] Upgrade a test tablet in place. Check existing profiles, gems, purchased heroes, toppers, Level progress and a saved crossing. Keep a separate save backup.
- [ ] On a clean install, create two profiles. Before a PIN exists, Reset is hidden. Set a PIN in Grown-ups. Enter rapid repeated digits, try a wrong PIN, then cancel a reset. Confirm the save is intact. Use a disposable profile to verify a successful reset leaves the other child alone.
- [ ] Confirm there is no Debug button, debug corner hold or F1 shortcut. Check the Level picker against earned progress.
- [ ] Play through a tutorial, an error, a miniboss, and a boss. Check portrait and answer visibility on a 4:3 tablet and a wide screen. Test audio, sleep, resume and an interrupted save.
- [ ] Buy a weapon and reload. Verify two Acorn Shield bashes, a failed bow chain, staff charges between fights and a safe boomerang return.
- [ ] Turn off networking and play. For an offline release confirm the Family button is absent. For an online launch verify pairing, consent, restore, limits and unlinking with test data.

## Set up Family in production

### 1. Create or identify the project

In Supabase select **New project** only if there is no production project. Choose the intended organization and the Canada region in the [backend deployment plan](https://github.com/OmegaSyrus/Acorn-Backend/blob/main/docs/deploy.md). Use a password manager for the database password. Review any plan charges before accepting them.

Once the project is ready, copy its **project reference** from project settings. The reference is the public identifier in the project URL. It is safe to share just this identifier with the developer. Keep the database password, access tokens, service keys, cron secret and publisher key private.

The game API will be `https://<ref>.supabase.co/functions/v1/api/v1`. The first `v1` belongs to Supabase Functions, the second to the game API. A project alone does not serve this URL until the function is deployed.

### 2. Install the backend

Use a separate clean checkout of **Acorn-Backend**. From its root, follow the [Supabase environment guide](https://supabase.com/docs/guides/deployment/managing-environments). Replace `<ref>` with the production reference. Confirm the target and review the dry run before applying migrations.

```sh
python3 -I tools/check_contract.py
npx supabase@2 login
npx supabase@2 link --project-ref <ref>
npx supabase@2 db push --dry-run
npx supabase@2 db push
```

Confirm the migrations created the private family bucket. In [Edge Function secrets](https://supabase.com/docs/guides/functions/secrets), set separate random production values for `ACORN_PUBLISH_KEY` and `ACORN_CRON_KEY`. Store matching cron credentials in the production Vault as described in the backend plan. Configure `ACORN_PAIR_URL` as the parent site's full URL ending in `/#pair`. Set `ACORN_APP_URL` to the site root.

Deploy the repository's `api` function from that checkout. Its checked-in configuration supports device tokens and the application handles authentication. Keep that configuration paired with this handler. See [Supabase function deployment](https://supabase.com/docs/guides/functions/deploy).

```sh
npx supabase@2 functions deploy api --project-ref <ref>
curl --fail https://<ref>.supabase.co/functions/v1/api/v1/health
```

Expect `{"ok":true,"api":"v1"}`. Schedule the daily retention job from the backend plan. Before promising weekly reports, configure a verified mail sender, production SMTP and the weekly job. Test email delivery to a designated test account.

### 3. Connect the parent web app

- [ ] Confirm the production parent site URL. The current [web app instructions](https://github.com/OmegaSyrus/Acorn-Backend/blob/main/web/README.md) use `https://omegasyrus.github.io/Acorn-Backend/web/`. If staging stays there, host production separately.
- [ ] Configure email sign-in and the correct [redirect URLs](https://supabase.com/docs/guides/auth/redirect-urls) in Authentication. For [Google sign-in](https://supabase.com/docs/guides/auth/social-login/auth-google), use the callback shown by the production project.
- [ ] In the production copy of `web/config.js`, set the production Supabase URL, public publishable key, API URL and `staging: false`. Do not put a service-role key in the web app. Publish the reviewed site and test sign-in.
- [ ] From the game checkout, use a secure build job with `ACORN_PUBLISH_KEY` to publish the game's manifest as described in step 9 of the backend plan. Use the build code from the manifest. Check `GET /games/acorn-math/manifests/latest` on the production API before inviting testers.

### 4. Enable the game

Set `production_url` under `[acorn_family]` in the release checkout's `project.godot` to the tested HTTPS API URL above. Leave the debug URL alone. Rebuild, verify the signature and run the device tests. Use a disposable adult account and fictional profiles. Confirm a Guest sends no records, consent starts off, the correct child is linked, an offline record syncs once, and a restore preserves purchases and staff charge. Unlink the test tablet and remove the test family.

**Release record** — game commit ___ · backend commit ___ · build/code ___ · signer confirmed ___ · file SHA-256 ___ · battery report ___ · devices ___ · production health check ___ · owner/date ___.
