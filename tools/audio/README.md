# Sound for Vesperwake

All audio plays offline. The game loads the rendered effects and music in `res://audio`. This folder is excluded from Godot's import and export steps.

* `masters/` contains the original ElevenLabs sound effects for the eight schools, Blink, damage, enemy attack, defeat, five creature calls, footsteps and six ambient loops. The prompts are in `generate.py`.
* `render.py` trims the casts, layers pitched transients, and adds reverberation. It synthesizes the staff, bell, interface, loot, level and victory cues directly.
* The original score **Last Tide** has two synchronized 96-second stems in D minor at 80 BPM. The combat stem fades in during a fight. Ambience crossfades between harbor, orchard, furnace, cistern, glass forest and belfry while both music stems keep time. All musical parts, synthesis and mix parameters are in `render.py`.

To rebuild the shipped audio from existing masters, run `uv run tools/audio/render.py` from the project root. This step makes no sound generation API calls.

To replace a master, set `ELEVENLABS_API_KEY` or create `~/.config/vesperwake/elevenlabs.key` with mode 600. Run `python3 tools/audio/generate.py --list` to see cue names. Move the old master out of this folder first. Running `python3 tools/audio/generate.py fire` requests the missing fire effect and uses ElevenLabs credits. Re-render after changing a master.
