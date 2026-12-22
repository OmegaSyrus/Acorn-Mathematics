# Acorn Math launch preparation

**Release candidate 0.75.0 · Android code 96 · package `com.omegasyrus.acornmath`**

**Hold distribution until the release APK has the original signer and passes a clean install and an in-place upgrade.** Release builds use Acorn Arithmetic for Family. Editor and debug builds still use staging. Offline play works without a parent account.

## Owner priorities

1. **Recover the original signing environment.** Open the Claude project that built [0.73.0](https://github.com/OmegaSyrus/Acorn-Mathematics/pull/78) and use the request below. Preserve the installation on the tablet and keep secrets out of Git, chat and build attachments.
2. **Test the parent experience.** Use your own adult test account on the [published parent site](https://omegasyrus.github.io/Acorn-Backend/web/). Try Google and email separately, sign out and sign back in. With the signed candidate, scan a pairing code from a fictional child profile and check a report and a change to a time limit.
3. **Choose the launch route.** Confirm sideload pilot or Play distribution. Set the support contact, privacy and deletion instructions and data retention schedule. Keep weekly mail off until delivery is configured and tested.

### Request for the previous Android builder

> In the environment that signed Acorn Math 0.73.0, check the release keystore certificate against SHA-256 f51ca04bbc25f722a827422acc745021ffb4dfe4d5348bae46faf4032b8f8783. Report whether it matches and where the build configuration or encrypted backup is managed. Keep the key and passwords private. If it’s missing, stop before signing. Do not generate a replacement.

After confirming the match and completing the phone retest, supply the performance revision `368e0985b05aa32c65c6cd6dd55a6247f03cb99c` to that builder. This revision is local to the release worktree until shared. Use [the build steps below](#build-and-test). Request the signed APK, commit ID, file SHA-256 and signer verification. The older offline snapshot `3d4b85c` predates the production Family integration and device fixes.

The local handoff file `build/acorn-96-368e098.bundle` (SHA-256 `75f8fee402e853b87c79b055d697106257ac1e941a96b1260de894c7270f50a9`) contains the candidate commits since `a5904ae`. Keep it with the project. In a full clone of Acorn-Mathematics with that base commit, verify and import the bundle, then build from a new worktree.

```sh
git bundle verify /path/to/acorn-96-368e098.bundle
git fetch /path/to/acorn-96-368e098.bundle HEAD
git worktree add --detach ../acorn-96 368e0985b05aa32c65c6cd6dd55a6247f03cb99c
cd ../acorn-96
```

The public **certificate** fingerprint matches both the archived 0.25.0 APK and the installed 0.73.0 (code 94) base APK on the SM-T227U tablet.

```text
f51ca04bbc25f722a827422acc745021ffb4dfe4d5348bae46faf4032b8f8783
```

Each APK has a different **file** hash. The signing certificate should stay the same for a sideload upgrade. A prior APK identifies the certificate but does not contain the private signing key. If the original builder no longer has it, check the organization's encrypted backups and any Play Console signing enrollment before deciding how to proceed. Preserve the installed app and its data. See [Android app signing](https://developer.android.com/studio/publish/app-signing).

## Acorn Grown-ups and parent agents

**Product direction.** Acorn Grown-ups is the shared family app for every Acorn game. Keep its brand and sign-in independent of the first game's public name. Use the game name on each report, control group and pairing confirmation.

**What works today.** The parent app reads `GET /v1/children/{child}/report`. The report groups results by game and includes worlds, recent skills and practice suggestions when data exists. Records and settings still use a configured game. Separate database projects do not automatically share a family or child identity.

**Before connecting another product.** Define one parent sign-in and stable family and child IDs in Grown-ups. Require a parent to confirm each game's link. Map each game's local IDs explicitly, including profiles with identical nicknames. Keep consent, time limits, revocation and deletion separate by product. Test duplicate names, an unavailable game service and unlinking one game while another remains connected.

**Could a parent's own agent answer “What should my child aim to clear today?”** A suggestion is feasible from recent synced data. Direct agent access is unbuilt. For an initial pilot, consider a parent-previewed summary in Grown-ups that the parent can choose to share. Suggest one reachable goal, explain which recent skill led to it and show when the save last synced. If the next unlocked activity or today's remaining time is unknown, offer a practice target and avoid promising a specific unlock. Use a short warm-up for missing or stale data.

Before offering an external agent connection, define a read-only permission scoped to the chosen child and games. Require explicit parent approval, expiry and revocation. Return only the goal, rationale and freshness. Test denial across families, revoked access, missing data and a day with no play time left. Keep account credentials, raw answers and full saves out of agent responses. This is a proposed feature and should stay out of the launch listing until verified.

## Earlier offline checks · 21 December 2026

The offline package was exported from [game 3d4b85c](https://github.com/OmegaSyrus/Acorn-Mathematics/commit/3d4b85c1d4aa8658d2d898801cbe6de18d56d646). It includes the weapons, release fixes and snapshots of [world panels #80](https://github.com/OmegaSyrus/Acorn-Mathematics/pull/80) and [weapon art #81](https://github.com/OmegaSyrus/Acorn-Mathematics/pull/81). The following results describe that earlier snapshot.

| Check | Result |
|---|---|
| Full game battery | 37 of 37 jobs passed on Windows with Godot 4.7.2. All 308 Godot tests, Python reference tests, nine contract samples and 15 scene checks passed. The 18 playthroughs covered five worlds at six Levels with three answer patterns, for 90 world runs. |
| Test shutdown | The full run reported audio resources in use at exit. After a test-only cleanup, 25 follow-up checks passed without warnings, including the last world at all six Levels in all three modes. The exported game was unchanged. |
| Art and graphics | 330 files checked. No art regressions against the baseline. The art report flags 19 existing files for polish. A separate rendered run passed the weapon shop, all weapon fights, paired duel and staff carry. |
| PIN and reset | Simulated rapid taps, repeated digits, keyboard correction and wrong-PIN protection passed. A reset needs a PIN and targets the active player. Test real hardware below. |
| Packaged release | The Windows release runtime ignored debug unlocks and the desktop server override. Family stayed off and Reset stayed hidden without a PIN. |
| Android inspection | The unsigned export passed package ID, version, both ARM targets, content, permission and debug checks. Never install or distribute this inspection file. Recheck the actual signed build. |
| Backend | All 18 API tests, row-level access tests, type checking, generated contract and nine samples passed using Deno 2.3.3 and isolated PostgreSQL 15. The test environment simulates sign-in and storage. See the later production results below. |

## Online candidate checks

The game at `f35a3e0` selected Acorn Arithmetic, kept Debug off and started unpaired. All 309 game tests, Python reference tests and contract samples passed. Godot connected to Realtime and received a heartbeat.

[Backend 2f54efa](https://github.com/OmegaSyrus/Acorn-Backend/commit/2f54efa) is published. All 19 backend tests passed. A temporary fictional family verified pairing, reports, live limits, private storage and save restoration. The test data was removed. Website and redirect checks passed. Actual email delivery, an interactive Google login and scanning a QR code with a real phone remain open.

## Automated checks for the online candidate

The full run passed 36 of 37 jobs. The unit runner had already loaded the previous UI helper when the new nickname test was added and reported a missing method. A clean rerun on `31e2943` passed all 18 unit and scene jobs, including 310 Godot tests, Python reference tests, nine contract samples and 15 scene checks. The original run passed art and all 18 playthroughs across five worlds. All 37 jobs passed across the two runs. Repeat the full battery on a fixed revision before signing.

Local reports are in `tools/battery/out/device96/summary.md` and `tools/battery/out/device-final/summary.md`. The unsigned Android inspection on `31e2943` passed ID, version, content and build checks. It did not verify a release signature.

## Device checks · 21 December 2026

The release-mode QA builds used a separate Android ID (`com.omegasyrus.acornmath.devicecheck96`) and a test signing key. All device tests used fictional players. The QA apps stayed unpaired. Both were removed after the initial two-device tests. The separate phone performance pass is recorded below. The tablet retained 0.73.0 and the phone had no Acorn installation afterward. These checks cover app behavior and do not establish update compatibility with the original installation.

| Device | Starting state | Result |
|---|---|---|
| Samsung SM-T227U tablet · Android 14 · 1340 × 800 | Acorn 0.73.0 (94) installed | Isolated install and update passed. Original signer identified. |
| Samsung SM-S901W phone · Android 16 · 2340 × 1080 | No Acorn install | Isolated install and update passed. |

- Reproduced a keyboard covering Next and a five-letter name getting cut to four. Verified the complete replacement name, inline Next with the keyboard open, a 12-character cap and full nicknames in the picker after reopening.
- Set the PIN twice with rapid repeated digits. Wrong entries were rejected, Clear and re-entry worked, and the Family screen stayed unpaired.
- Confirmed that the shop showed all eight items with the basic shield equipped. Tested correct and wrong answers on the Lava Caves crossing. Defeated Blorp the Ember Troll with two basic shield blocks and two bashes on each device. All four answers were visible during the observed rolls. Both returned to the crossing with three hearts.
- Backgrounded and resumed the game, then installed a QA update. Robin resumed on the same rock with one gem and all three hearts.
- Reset was hidden before PIN setup. Verified cancellation, the revised single-player prompt, a three-second hold and wrong PIN rejection. Reset the second fictional player and confirmed a fresh tutorial. After cold restart Robin still had the original saved crossing and gem.

## Phone performance · 21 December 2026

**Samsung SM-S901W, Android 16, landscape 2340 × 1080.** The phone reported 120 Hz throughout the sampled gameplay. Power saving was off at the start. Measurements used a release export with its own app ID and test key. All runs used an unpaired fictional profile. No display or power settings were changed.

Each window uses Android SurfaceFlinger presentation timestamps for the game’s SurfaceView. Successive samples overlapped. The first sample supplied the starting point. We removed duplicate timestamps and unpresented frames, then divided the number of presentation intervals by elapsed time. Screenshots were taken outside the measured windows. These short runs measure visible frame pacing. Input latency, sprite animation cadence and sustained thermal performance were outside the test.

| Activity on the starting build | Duration | Average FPS | 99th percentile frame interval | Longest frame interval |
|---|---:|---:|---:|---:|
| Animated menu | 10.29 s | 119.46 | 8.37 ms | 16.73 ms |
| Lava Caves crossing | 10.23 s | 119.54 | 8.37 ms | 8.49 ms |
| Entering the first fight | 9.37 s | 119.13 | 8.37 ms | 33.46 ms |
| Block | 7.22 s | 119.57 | 8.37 ms | 8.37 ms |
| Shield bash | 7.21 s | 119.57 | 8.37 ms | 8.37 ms |

### Loading checks

The route opened Shop, selected Weapons, went back, selected Play and entered Lava Caves. The starting build used the game code at `31e2943`. The first run created a new crossing. Subsequent launches used a saved crossing. Song choice can vary. The table shows the longest interval between frames around each tap.

| Revision | Longest interval opening Shop | Longest interval entering Lava Caves |
|---|---:|---:|
| Starting build, two passes | 66.9 ms on both | 108.7 and 92.0 ms |
| Drawing changes at `39887b2`, two passes | 33.5 ms on both | 75.3 and 83.7 ms |

Rounded buttons now use row fills and dice reuse their unmarked faces. Revision `368e098` also loads music in the background and reuses the area data and tutorial hand texture. Local comparisons matched the original pixels for 75 button cases, 348 dice cases and the tutorial hand. The unsigned 0.75.0 (96) package passed content inspection. Nine targeted Godot scene checks passed. An additional touch test verified quick song changes, pause and resume during a load, and stop before completion.

**Pending phone retest.** The phone disconnected before the update to `368e098`. Rerun the route, measure active combat, verify music after resuming, and remove only the temporary `com.omegasyrus.acornmath.devicecheck96` app. Repeat the battery and verify the signed release.

## Release checklist## Release checklist

| Gate | Evidence to collect | Status |
|---|---|---|
| Code | Review the revisions above and confirm code 96 has never been distributed. Increase the code if it has. | Integrated on candidate branches |
| Automated tests | Run the full battery from the final commit. Keep the summary and logs. See [test instructions](test-battery.md). | Passed across two runs. Repeat on the final frozen revision |
| Android package | Build an APK for sideloading. Verify ID, code, ABIs, content, internet permission and original signer. | Unsigned package inspected. Signature pending |
| Device | Repeat the checks with the signed release package. | Two isolated test installs passed initial checks. Original app upgrade pending |
| Family | Verify parent sign-in and phone-to-tablet pairing with the signed game. | Production API and website live. Interactive acceptance pending |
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

### Signed release acceptance

- [ ] Upgrade a test tablet in place. Check existing profiles, gems, purchased heroes, toppers, Level progress and a saved crossing. Keep a separate save backup.
- [ ] On a clean install, create two profiles. Before a PIN exists, Reset is hidden. Set a PIN in Grown-ups. Enter rapid repeated digits, try a wrong PIN, then cancel a reset. Confirm the save is intact. Use a disposable profile to verify a successful reset leaves the other child alone.
- [ ] Confirm there is no Debug button, debug corner hold or F1 shortcut. Check the Level picker against earned progress.
- [ ] Play through a tutorial, an error, a miniboss, and a boss. Check portrait and answer visibility on a 4:3 tablet and a wide screen. Test audio, sleep, resume and an interrupted save.
- [ ] Buy a weapon and reload. Verify two Acorn Shield bashes, a failed bow chain, staff charges between fights and a safe boomerang return.
- [ ] Turn off networking and play. For an offline release confirm the Family button is absent. For an online launch verify pairing, consent, restore, limits and unlinking with test data.

## Set up Family in production

### 1. Verify the target

Use [Acorn Arithmetic](https://supabase.com/dashboard/project/xwwjnwnegrdapqkwkfbf) in Oregon (`us-west-2`). Keep the old staging project separate. Its parent accounts, data and device tokens do not transfer automatically. The API URL is `https://xwwjnwnegrdapqkwkfbf.supabase.co/functions/v1/api/v1`.

### 2. Deploy and verify the backend

Use the reviewed Acorn-Backend checkout and its `docs/deploy.md`. Supabase CLI 3 reads the existing `supabase/config.toml`. Review the migration dry run and configuration diff before applying changes. Check the private storage bucket, Realtime enablement and the `api` function. Run `node tools/check_connection.mjs` from the backend root. Record the live result below.

- [ ] Verify email sign-in and [Google OAuth](https://supabase.com/docs/guides/auth/social-login/auth-google). The redirect URI for the Google web client is `https://xwwjnwnegrdapqkwkfbf.supabase.co/auth/v1/callback`. Store credentials in the backend's ignored environment file.
- [x] Publish the parent website and set the site and pairing URLs.
- [x] Publish the build 96 manifest and check the latest manifest route.
- [ ] Scan the actual tablet QR code with a second device and finish pairing.
- [ ] Confirm production publisher access, schedule retention and check the job result. Configure secure mail delivery and test weekly reports before offering them to families.

### 3. Check the game

Use fictional profiles and a disposable adult account. Check that the release starts unpaired and that consent starts off. Confirm Guest sends no records. Link a child, opt in and finish a run while Records is open. Verify the report updates after upload without a page refresh. Change bedtime and check that the online tablet fetches it. Disconnect, play, reconnect and confirm the offline batch syncs once. Restore purchases and staff charge. Unlink and verify further parent changes stop reaching that tablet. Remove the test family.

**Release record** — online game commit 368e098 · online backend commit 2f54efa · build/code 0.75.0/96 · signer confirmed ___ · file SHA-256 ___ · battery reports device96 and device-final · QA devices SM-T227U and SM-S901W · signed devices ___ · production health check ___ · owner/date ___.
