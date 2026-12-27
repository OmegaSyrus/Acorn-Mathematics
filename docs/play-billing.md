# Acorn Math: Arithmetic · full game

Lava Caves level 1 is always free to play and replay, including the crossing, miniboss, skeleton dragon and earned rewards. US$4.99 once removes the commercial restriction on the rest of Arithmetic for every player in this installation. Players keep their own progress. Normal world progression and parent level controls still apply. The purchase covers this game only.

The game, Play integration, isolated verification service and test store are implemented. The Play product, verification deployment, production keys and real store acceptance are outstanding. Use the [distribution checklist](google-play-checklist.md) before inviting families.

## Parent experience

Open **Grown-ups → enter or set the device PIN → Full game**. Buy shows Play's local price and opens the Google Play confirmation sheet. Restore purchase checks the active Play account without starting checkout. The in-game gem shop stays separate. There's no Acorn family account requirement.

- The same purchasing store account can restore on another device or after reinstallation. Restoring access does not recover progress. Preserve saves or use the separate family restore flow.
- Launch, foregrounding and opening Full game check ownership. A previously verified installation keeps access during an outage. New installs and pending purchases get Lava 1 until verified. An empty successful Play inventory or confirmed revocation removes paid access. Recognition of an offline refund or account change waits for reconnection.
- Each profile keeps its marks and selected level. When an unverified player replays Lava 1, the app holds their paid run separately on that device until the same world and level are opened after restore. The extra checkpoint is local and cleared on reset or profile deletion.
- The private sideload build and editor stay unrestricted for internal QA. They include no Play purchase flow. Never distribute those builds as the free public game.

## Google account and release configuration

1. Complete organization verification, payments setup and Play App Signing. Confirm the final package before registration. This branch uses `com.omegasyrus.acornmath`. Preserve any existing tablet app signed with a different key. Test Play on a separate install. Use a dedicated Play upload key.
2. List the game for free. Create the one-time in-app product **`acorn_arithmetic_full`**, with one active, backward-compatible Buy option. Use the title **Full game** and description **Play all five worlds and ten levels of Acorn Math: Arithmetic.** Set the US base price to **USD 4.99** and review each market. Keep the standard single quantity. Do not add rentals, preorders, consumables or subscriptions. Play supplies the displayed price, including local currency. The test store alone uses a fixed price.
3. Enable the [Google Play Developer API](https://developers.google.com/android-publisher/getting_started). Give a dedicated service identity only the Play permissions needed to read this app's purchases. Test the Android Publisher scope. Keep all credentials outside the project and game.
4. Deploy the verifier below, set the build variables and choose a new version code. Upload the signed bundle to internal testing. Set up [license testers](https://developer.android.com/google/play/billing/test) separately. Confirm a test instrument before buying.

## Purchase verifier

Build the service using `tools/android/play-verifier` as the Docker context, or run `npm ci --ignore-scripts`, `npm test`, then `npm start` there with Node 24. Configure Application Default Credentials for the service identity at runtime. Use a private secret mount if necessary. Default port is 8080.

Expose only HTTPS POST `/verify` at the gateway, without redirects. Set request limits, rate limiting and an upstream quota alert before opening access. Disable body logging and tracing of outbound purchase URLs, including proxy and APM collection. Include purchase verification in the privacy and Data safety review. The app sends only a purchase token. The verifier has no family API, child identifier, saved game or database. Never put a token in logs or analytics.

The endpoint queries [purchases.productsv2.getproductpurchasev2](https://developers.google.com/android-publisher/api-ref/rest/v3/purchases.productsv2/getproductpurchasev2) for the fixed package. It only accepts the expected product and a completed, permanent purchase. The game also checks the signed Play receipt locally. A verified grant is a single on/off entitlement. The native plugin caches the signed receipt in private Android storage, acknowledges unacknowledged purchases after granting access and never consumes them. Errors can be retried, including on resume or manual restore. There is no background notification or server-side account ledger. Check failed acknowledgements promptly because Play can refund [unacknowledged orders](https://developer.android.com/google/play/billing/lifecycle/one-time).

## Build and verify

Use Godot 4.7.2 stable with matching Android export templates, JDK 21, and Android SDK 36. Set `GODOT`, `JAVA_HOME` and `ANDROID_HOME`. The build helper stages the Gradle project in a temporary directory and leaves the sideload preset untouched. The `acorn_play` feature restricts access even if the plugin is absent.

```sh
python -I tools/android/build_play.py --unsigned build/play-inspection.aab
```

Without credentials this is an inspection artifact only. Never upload it. A configured release needs the following environment settings.

| Setting | Value |
| --- | --- |
| `ACORN_PLAY_LICENSE_KEY` | This Play app's Base64 RSA public licensing key |
| `ACORN_PLAY_VERIFY_URL` | Full HTTPS URL ending in `/verify` |
| `ACORN_PLAY_UPLOAD_PATH` | Dedicated upload keystore outside the repository |
| `ACORN_PLAY_UPLOAD_USER` | Upload key alias |
| `ACORN_PLAY_UPLOAD_PASSWORD` | Secret supplied by the release environment |

```sh
python -I tools/android/build_play.py build/play-release.aab
bundletool validate --bundle=build/play-release.aab
```

Choose a fresh output path. The helper rejects the known sideload certificate and checks the signed bundle against the specified upload certificate. Protect signing logs. The final Play-delivered app uses the Play app signing certificate.

## Acceptance

- Run `python -I tools/battery/run_battery.py --suite quick`. The free Lava check plays the crossing and boss offline, verifies the reward and replays. The billing check uses a local test store through the real menus. Run the verifier tests separately with `npm test` in its directory.
- On a Play install, check localized pricing and a changed price, adult PIN, supervised purchase approval, cancellation, decline, pending completion, duplicate callback, interrupted acknowledgement, reinstall, second device, refund and account switch. Verify a transaction is acknowledged in Play and never consumed.
- Test offline starts before and after purchase, verifier outages, a family save restored onto an unpaid install, paid checkpoint recovery, sibling isolation and a guest. Verify no purchase data enters family backups, logs or agent output.
- For iPhone and iPad, the game access and Grown-ups screens can use another provider. That release still needs StoreKit, a separate non-consumable product and Apple testing. No cross-store entitlement is implied.
