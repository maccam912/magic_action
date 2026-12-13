# Vesperwake

A solo, real-time spellcraft RPG for Android and desktop. Ascend a drowned cathedral city, break the seals and end the bishop’s vigil. A short, self-contained campaign with six districts, six guardian encounters and a harder return journey called Higher Tide.

**[Download the latest release](https://github.com/maccam912/magic_action/releases/latest)** · [All builds](https://github.com/maccam912/magic_action/releases) · [Build status](https://github.com/maccam912/magic_action/actions/workflows/build.yml)

![An encounter at a mooring on the Salt Quay with the touch interface](docs/salt-quay.png)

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
| Pause and inspect the map | Esc, P, or M | Pause |

Your staff fires on its own by default. Turn it off in Settings and hold the field or left mouse button for manual fire. Every spell has its own cooldown. There is no mana pool.

A few things to try

- Drench a crowd before casting Fork. Change to Rime for a freeze, then follow with Fault.
- Throw a glass vessel with Gale or lure a cantor into shooting it. Watch what spills out.
- A gap can be crossed in a blink. A bridge of stone or ice lasts for the rest of the district.
- Break the red crystals to unbind each guardian. Side paths lead to caches. Approach loot to pick it up.

![The spellbook with all eight schools and their level requirements](docs/grimoire.png)

All eight schools are available from the first room. Two more spells unlock at each level through level nine, for 24 in all. Open the book during a fight to pause and change the four on your bar. Find 12 relics across three gear slots. Higher ranks equip on pickup, and the relics page lets you choose a favorite effect.

The game saves locally every few seconds, at milestones, and on pause. Falling brings you back to the last broken seal or the district entrance. Higher Tide carries your build forward. New Journey asks before replacing progress. The game plays offline.

Settings include 30, 60 and 120 FPS limits, three camera distances, 3D resolution, volume, reduced motion and a frame-rate counter. The default target is 60. Actual frame rates depend on hardware, display refresh rate and thermal conditions.

## Build from source

Use Godot 4.7.2 with matching export templates and Git LFS. The checked-in scene, models and audio are ready for the editor. Blender and ElevenLabs are only needed to recreate assets.

```sh
git lfs install
git clone https://github.com/maccam912/magic_action.git
cd magic_action
git lfs pull
git lfs fsck
GODOT_BIN=godot bash tools/check.sh
godot --path .
```

Run `godot --script tools/benchmark.gd -- --test` on a graphical desktop to measure a sustained combat scene at 1280×720. Run `mkdir -p build && godot --script tools/gallery.gd -- --test` to capture the screens. Both tools isolate the player's save. The automated campaign plays through the complete route using normal movement, spells and Blink. The other suites check spell interactions, save round trips, UI navigation, difficulty cycles and audio playback.

The workflow builds every revision in a branch push. It verifies Git LFS, imports the project, runs checks and exports the four platforms. Main branch builds become numbered GitHub Releases. Other branches get downloadable Actions artifacts. Pull requests run checks without signing. Version codes use the workflow run number times 1,000 plus the position in the push. The highest published code becomes Latest.

For a fork, configure `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` as repository secrets for release signing. The keystore and key must use the same password. Keep the original keystore backed up outside Git so Android upgrades keep working.

## Project map

- `game/run.gd` contains combat, reactions, enemy AI, progression and save data.
- `game/atlas.gd` defines district layouts, routes and story beats. `game/grimoire.gd` holds the spell and relic catalogues.
- `game/stage.gd` presents live encounters. `game/world.gd` constructs the city using batched scenery and custom shaders.
- `game/main.gd` handles inputs, screens and persistence. `game/hud.gd` draws the interface.
- `game/figure.gd` poses the six original Blender rigs. Regenerate with `blender -b -t 2 -P tools/figures/sculpt.py`. The stone material generator is in `tools/world/masonry.py`.
- The [audio notes](tools/audio/README.md) describe the ElevenLabs effects, synthesized cues and original adaptive score. The [art notes](docs/art.md) include the generated title background prompt.

Built with [Godot Engine](https://godotengine.org/license/). [Cinzel](https://github.com/google/fonts/tree/main/ofl/cinzel) and [DM Sans](https://github.com/google/fonts/tree/main/ofl/dmsans) are distributed under the SIL Open Font License. See the accompanying licenses in `art/ui`.
