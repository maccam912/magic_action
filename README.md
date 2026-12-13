# Where Winter Goes

Play the two-scene prototype at Greyhook. Start with **The Last Ferry** and choose **Months later** after your first crossing to play **Seven Bells**.

- [Android APK](https://github.com/maccam912/magic_action/releases/latest/download/Where-Winter-Goes-Android.apk) · Installs separately from Vesperwake. Play in portrait with an up-to-date Android System WebView.
- [Offline browser download](https://github.com/maccam912/magic_action/releases/latest/download/Where-Winter-Goes.html) · Save the HTML file and open it in a browser.
- [Game design and campaign](docs/where-winter-goes/README.md) · The full campaign is in design.

To test from source, open `docs/where-winter-goes/the-last-ferry.html` directly. Run `node docs/where-winter-goes/check-crossing.mjs` to check every three-move sequence. The Android build packages the same file and uses the same release number. The build script needs JDK 17, the Android 36 platform, build tools 36.1.0 and `ANDROID_HOME`. It produces an unsigned APK.

```sh
mkdir -p build
bash tools/winter-android/build.sh 1 0.1.1 "$PWD/build/Where-Winter-Goes-Android.apk"
```

# Vesperwake

A solo, real-time spellcraft RPG for Android and desktop. Ascend a drowned cathedral city, break the seals and end the bishop’s vigil. Six winding districts hold 64 named places, 13 springs and six guardians. Clear the campaign to unlock Higher Tide, a harder return journey with your current build.

**[Download the latest release](https://github.com/maccam912/magic_action/releases/latest)** · [All builds](https://github.com/maccam912/magic_action/releases) · [Build status](https://github.com/maccam912/magic_action/actions/workflows/build.yml)

![A lone mage at the start of the Salt Quay beneath the eclipse](docs/salt-quay.png)

## Playing

- On Android, install the signed ARM APK. Play in landscape.
- On Windows x64, extract the ZIP and start Vesperwake.exe.
- On Linux x64, extract the archive and run `./Vesperwake.x86_64`.
- On macOS, extract the universal app. It is ad hoc signed and has no Apple notarization. Gatekeeper may prompt on first open.

| Action | Desktop | Touch |
| --- | --- | --- |
| Move | WASD, arrows, or right-click to walk toward a point | Drag on the left |
| Cast | 1–4 or Q, E, R, F | Hold a spell |
| Blink | Space or Shift | Double chevron |
| Focus an enemy or aim at the ground | Left click | Tap the field |
| Change spells or relics | Tab, B, or I | Book |
| Choose a destination or travel | M | Compass |
| Cycle camera views | V | Settings → Camera view |
| Pause | Esc or P | Pause |

Your staff fires on its own by default. Turn it off in Settings and hold the field or left mouse button for manual fire. Every spell has its own cooldown. There is no mana pool.

## Explore Vesper

Pick a place on the map to preview a route. **Set course** replaces the gold objective arrow with a teal direction marker. The marker follows the bends in the road and steps aside during fights. Select the same place and choose Clear course to return to the main objective. Travel between the entrance, broken seals and awakened springs is free outside combat.

![Chart of the Cloister of Glass showing trails, barriers and a route to the first seal](docs/chart.png)

The adaptive camera opens up on quiet stretches and pulls back overhead as danger approaches. Vista keeps the lower angle while you explore. Choose Overhead for a consistent tactical view. Reduced motion also locks the view overhead and disables combat flashes and shake.

![The blue aurora over the Choir Cistern](docs/choir.png)

## Spellcraft

- Drench a crowd before casting Fork. Change to Rime for a freeze, then follow with Fault.
- Throw a glass vessel with Gale or lure a cantor into shooting it. Watch what spills out.
- A gap can be crossed in a blink. A bridge of stone or ice lasts for the rest of the district.
- Follow the light from a red crystal to its keeper. Kill the keeper or cast the ward’s own element on the crystal. Destroy every crystal in a district to challenge its guardian.
- Stop a hart mid-charge with Briar. Take advantage of the brief weakness after an interruption or collision.
- Mantas electrify nearby pools. Ground a current with earth or ice. Turn hostile ground into a healing garden with Reclaim.
- Approach drops to pick them up. Step into a spring to receive a relic and a permanent six extra health.

![A warded crystal guarded by a crab on the Salt Quay with the touch interface](docs/ward.png)

![The spellbook with all eight schools and their level requirements](docs/grimoire.png)

All eight schools are available from the start. Two more spells unlock at each level through level nine. The first eight distinct springs you awaken each teach one more spell, for **32 spells** in total. Skipped springs can be found in Higher Tide. Open the book during a fight to pause and change the four on your bar. Find 12 relics across three gear slots. Higher ranks equip on pickup, and the relics page lets you choose a favorite effect.

The game saves locally every few seconds, at milestones, and on pause. Falling brings you back to the last checkpoint. Higher Tide carries your build forward. New Journey asks before replacing progress. The game plays offline.

**Upgrading from 0.1.1001** keeps your district, level, XP, spells, relics, kill count, broken seal count and guardian victories. The coastline has changed, so you resume on safe ground with fresh local encounters, crossings and drops. The final district now has three seals. A completed district stays complete.

Settings include 30, 60 and 120 FPS limits, three camera distances, 3D resolution, volume, reduced motion and a frame-rate counter. The default target is 60. Actual frame rates depend on hardware, display refresh rate and thermal conditions.

## Build from source

Use Godot 4.7.2 with matching export templates and Git LFS. The combined checks also use Node.js for the ferry prototype. The checked-in scene, models and audio are ready for the editor. Blender and ElevenLabs are only needed to recreate assets.

```sh
git lfs install
git clone https://github.com/maccam912/magic_action.git
cd magic_action
git lfs pull
git lfs fsck
GODOT_BIN=godot bash tools/check.sh
godot --path .
```

Run `godot --script tools/benchmark.gd -- --test` on a graphical desktop to measure a sustained combat scene at 1280×720. Run `mkdir -p build && godot --script tools/gallery.gd -- --test` to capture the screens. Both tools isolate the player's save. The automated campaign plays through the complete route using normal movement, spells and Blink. The other suites check all 70 landmark and exit routes, spawn clearance, spring rewards, enemy attacks, spell interactions, saves, UI navigation, difficulty cycles and audio playback.

The workflow builds every revision in a branch push. It verifies Git LFS, imports the project, runs checks and exports the four platforms. Main branch builds become numbered GitHub Releases. Other branches get downloadable Actions artifacts. Pull requests run checks without signing. Version codes use the workflow run number times 1,000 plus the position in the push. The highest published code becomes Latest.

For a fork, configure `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` as repository secrets for release signing. The keystore and key must use the same password. Keep the original keystore backed up outside Git so Android upgrades keep working.

## Project map

- `game/run.gd` contains combat, reactions, enemy AI, progression and save data.
- `game/atlas.gd` builds each district’s terrain, routes, collision and story beats. `game/grimoire.gd` holds the spell and relic catalogues.
- `game/stage.gd` presents live encounters. `game/world.gd` constructs the city using batched scenery and custom shaders. `game/horizon.gd` adds the distant city and sky. `game/spell_fx.gd` creates the spell meshes.
- `game/main.gd` handles inputs, screens and persistence. `game/hud.gd` draws the interface.
- `game/figure.gd` poses the 11 original Blender rigs. Regenerate with `blender -b -t 2 -P tools/figures/sculpt.py`. The stone material generator is in `tools/world/masonry.py`.
- The [audio notes](tools/audio/README.md) describe the ElevenLabs effects, synthesized cues and original adaptive score. The [art notes](docs/art.md) include the generated title background prompt.

Built with [Godot Engine](https://godotengine.org/license/). [Cinzel](https://github.com/google/fonts/tree/main/ofl/cinzel) and [DM Sans](https://github.com/google/fonts/tree/main/ofl/dmsans) are distributed under the SIL Open Font License. See the accompanying licenses in `art/ui`.
