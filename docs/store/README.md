# Acorn Math: Arithmetic

## Google Play copy for review

**Hold the purchase wording until the full-game unlock is implemented and tested.** The current game does not enforce the free boundary. This draft assumes one purchase for the rest of Arithmetic. Confirm the offer before submission.

### Short description

Roll dice, solve puzzles and guide Bolt through five worlds of arithmetic.

### Full description

Bolt has a lava river to cross. The dice show 3 and 2. Which stone is five steps away?

Choose a landing spot, open treasure chests and take on the Skeleton Dragon. Play the first level of the Lava Caves for free, including the boss fight. A grown-up can unlock the rest of the game with one purchase.

Across ten levels, children start with counting dots and work up to addition, subtraction, multiplication and division. Find the missing number, spot equal groups and share treasures evenly. Earn gems to spend on heroes, dice and equipment.

Travel from the Lava Caves through the Crystal Mines, the Bog and the Mushroom Forest, then head into space. Children can play offline, and separate profiles let siblings return to their own adventures on a shared device.

## Artwork and screenshots

- [Play icon](../../art/icon/icon.png) · 512 × 512. The [adaptive source](masters/Bolt-adaptive-large.png) uses a different crop and larger badge. Keep the solo acorn on both. The [themed master](masters/Acorn-math-themed.svg) uses a transparent lattice and ±.
- [Feature graphic](play-feature.png) · 1024 × 500. The approved [master](masters/Dragon-open-claw.png) has a large foreground claw and open jaw. Earlier artwork stays in the design archive.
- [Splash](../../art/icon/splash.png) · 960 × 540. Use the [green title](masters/Arithmetic-title.png), [green badge](masters/Acorn-insignia.png) and [small solo badge](masters/Acorn-solo.png). The [autumn set](masters/autumn) is for later. The masters are outside the game export.
- Capture the signed game on phone and tablet with fictional profiles. Start with the crossing, dragon duel and world map. Follow with the hero selection, shop, equal groups and division. Use actual earned levels and hide test overlays. Keep live pairing codes, real names and purchase details out of screenshots.
- Aim for at least three 1920 × 1080 landscape gameplay captures for [Play game recommendations](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en). Check current console previews before publishing.

## Local packaging check · 0.81.0 (102)

An **unsigned** Gradle release bundle passed bundletool validation. Its manifest identified com.omegasyrus.acornmath, target API 36, min API 24 and no debug flag. Both ARM architectures were present. The bundle requested 16 KB page alignment and the two ARM64 libraries had 16 KB load segment alignment. This is a file inspection, not a runtime test on a 16 KB device.

All 22 content JSON files matched the game source, the boot image matched byte for byte and the packaged launcher images were reviewed. The install-time asset pack contained the compiled project and excluded the tools, tests, spec and docs directories. The separate unsigned APK passed tools/android/verify_apk.py with --unsigned.

### Repeat the check

Use a fresh disposable checkout with Godot 4.7.2, matching Android build templates, Android SDK and JDK configured. Leave the committed sideload preset and the private sideload signing key alone. In the disposable copy of export_presets.cfg set gradle_build/use_gradle_build to true, gradle_build/export_format to 1 and package/signed to false under preset.0.options. Create the build directory and run the following commands. The second import checks that dependent resources resolve after the initial import.

```sh
godot --headless --path . --import
godot --headless --path . --import
godot --headless --path . --install-android-build-template --export-release Android build/inspection.aab
bundletool validate --bundle=build/inspection.aab
bundletool dump manifest --bundle=build/inspection.aab
bundletool dump config --bundle=build/inspection.aab
```

Do not submit the inspection package. For release, settle signing and migration, enable signing with a dedicated Play upload key, allocate a fresh version and follow the [distribution checklist](../google-play-checklist.md). Keep game ID acorn-math and the existing save location intact.
