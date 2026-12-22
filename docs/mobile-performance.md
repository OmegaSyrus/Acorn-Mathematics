# Mobile performance

## Device support

The Android export uses Godot's [Compatibility renderer](https://docs.godotengine.org/en/stable/about/system_requirements.html).
The 0.81.0 inspection build accepts Android 7.0 (API 24) and OpenGL ES 3.0,
targets API 36 and includes 32-bit ARMv7 and 64-bit ARMv8 in one 117.3 MiB
APK. All four screen sizes are enabled. The APK verifier checks those
minimums, architectures and screen sizes on each build. A device that meets
the manifest requirements still needs a playtest to establish usable frame
rates and memory headroom.

The art check limits each texture dimension to 2,048 pixels. The Mushroom
Forest miniboss attack now uses a 720 × 738 sheet with three rows of three
frames. Its nine 240 × 246 frames retain their original pixels.

## Choosing a frame rate

Tap **Frame rate** on the main menu or pause menu. Picking an option
applies it immediately and saves it in `user://frame_rate.cfg` for everyone
on this device. Back or a tap outside closes the picker without a change.
The pause menu stays open until you resume play.

| Choice | Gameplay | Menus and thinking time |
|---|---|---|
| Native (default) | Display refresh rate | Up to 30 FPS |
| 30, 45, 60, 90, 120 or 144 FPS | Selected limit | Up to 30 FPS |
| Battery saver | Up to 30 FPS | Up to 15 FPS |

These are upper limits. Native uses [Godot's Android frame pacing](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-display-window-frame-pacing-android-swappy-mode)
or desktop VSync. Actual performance depends on the display, OS and GPU.
The graphics and resolution stay the same at every setting.

Android [power saving](https://developer.android.com/reference/android/os/PowerManager#isPowerSaveMode())
and [battery game mode](https://developer.android.com/reference/android/app/GameManager#GAME_MODE_BATTERY)
temporarily apply Battery saver. The game checks on startup, when it regains
focus and every three seconds in the foreground. The check mark still shows
the saved choice, which takes effect when both system modes are off. On a
device without these services the manual choices still work.

Rolls, camera moves, combat, rewards and touch use the gameplay limit.
Input keeps that limit for at least 450 ms during play. Godot skips drawing
unchanged frames, so the pause panel holds one pose. Background processing
is capped at 10 FPS if the OS keeps it running. A lower launch cap wins.

After two minutes without input or active play, the tablet can use its own
screen timeout. The game also releases the keep-awake request in the
background. Speech and game timers continue to use their existing clocks.
The desktop game uses the same picker. Embedded desktop test scenes can
opt into the policy with `-- --mobile-pacing`.

## Desktop comparison

The table compares commit `96eabd0` with the initial optimization in
`8abdbaf`, before the picker. Both runs used a 60 FPS ceiling, Godot 4.7.2,
Windows, an RTX 4090,
OpenGL Compatibility at 1340 × 800, dummy audio and VSync off. These are
measurements of rendering work. Battery drain and temperature require a
device test.

| Scene | Draw calls/s before | Draw calls/s after | Drawn FPS before → after |
|---|---:|---:|---:|
| Menu | 2,031 | 1,045 | 60 → 30 |
| Roll prompt | 7,310 | 2,662 | 60 → 30 |
| Rolling | 16,504 | 6,831 | 60 → 60 |
| Stone question | 13,239 | 3,817 | 60 → 30 |
| Paused | 14,162 | 0 | 60 → 0 |
| Shield question | 14,340 | 3,307 | 60 → 30 |
| Attack | 14,477 | 6,532 | 60 → 60 |

During rolling and attacks, 95% of the observed intervals between drawn
frames were at most 16.94 ms and 16.70 ms respectively. The pause panel
still accepts input while it skips drawing. Pixel comparisons matched in
72 dice views and 60 crossing views across all five worlds.

In a separate cache stress test, a fresh process loaded all 107 opponent
strips in sequence, released each fighter, then requested all 2,340 hero
frames in catalog order. After five settling frames, Godot reported 335.12
MiB of additional texture memory before the change and 1.34 MiB after.
The new caches retain only the current hero setup and live opponents.
This deliberately visits the entire catalog. Typical sessions use a subset,
and this measurement excludes other sources of memory use.

## Repeating the checks

With Godot on PATH or `GODOT` set to its executable, run the following
from the project root. Both commands use disposable profiles.

    python3 -I tools/battery/run_battery.py --suite checks
    python3 -I tools/battery/run_battery.py --suite profile

The first command exercises touch, both menus, saved limits, simulated
Android power services, pause, background, resume and screen changes.
The second opens a window and writes the measurements to
`tools/battery/out/logs/profile.log`. It plays Lava Caves Level 3 with seed 2
and restores the first monster from seed 7. Each quiet sample lasts two
seconds after 1.2 seconds to settle. Each action sample lasts one second.
The benchmark counts draw calls only when Godot reports a newly drawn frame.

## Tablet comparison

1. Compare signed builds on the same unplugged device with the same player,
   brightness, refresh rate, volume and network state. Start each run at a
   similar charge and temperature. Use a test profile.
2. Time equal stretches of active play, thinking at a question and pause.
   Repeat in reverse build order. Keep screen-on time equal for the energy
   comparison and check automatic sleep separately.
3. Record charge consumed, elapsed time, thermal status and frame timing.
   Use longer runs if the device only reports whole battery percentages.
   Check taps, counting audio, dice readability, fights, resume and saves.
4. On an older ARMv7 tablet, revisit all five worlds, swap equipment and
   monitor memory. Check the miniboss attack, including its last frame.
   Record the model, OS, RAM and GPU with any proposed minimum device.
5. On a high-refresh screen, select Native and compare a roll with a 60 FPS
   limit. Enable Android Battery Saver, change the saved choice in the pause
   menu and check that disabling Battery Saver restores the latest choice.
   Repeat with the Android game battery mode if available.
