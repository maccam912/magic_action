#!/usr/bin/env python3
"""Generate the game's sound library with ElevenLabs. Requires Python 3.9+."""

import argparse
import fcntl
import http.client
import json
import os
import stat
import sys
import tempfile
import urllib.error
import urllib.request
from dataclasses import dataclass
from pathlib import Path

DESTINATION = Path(__file__).resolve().parent / "masters"
KEY_FILE = Path.home() / ".config" / "vesperwake" / "elevenlabs.key"
ENDPOINT = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"


@dataclass(frozen=True)
class Cue:
    seconds: float
    loop: bool
    prompt: str
    model_id: str = "eleven_text_to_sound_v3"


CUES = {
    "crab": Cue(1.05, False, "A giant armored crab, threatening fast hard clack of pincers followed by a short gritty shell scrape, close, clear isolated fantasy creature sound, no music."),
    "hart": Cue(1.68, False, "An ancient stag giving one short eerie resonant warning bugle in a deep forest, a hollow breathy rush and antlers trembling, dark fantasy creature, isolated, no music."),
    "drake": Cue(1.60, False, "A small winged lava drake snarls with a deep reptile breath that spews a flash of roaring sparks, isolated dark fantasy attack sound, no music."),
    "manta": Cue(1.31, False, "A flying deep sea ray gives a single mournful, liquid, descending whale cry, rippling and alien, short close creature sound, no music."),
    "weaver": Cue(1.06, False, "A glass spider makes a sudden scattering crystalline chitter, high scraping bowed crystal harmonics, sharp and organic. Isolated dark fantasy creature, no music."),
    "orchard": Cue(9.0, True, "Looping dawn ambience. Gentle leaves rustle in the canopy, tiny songbirds far apart, distant sighing trees in a tranquil mountain forest. No music, no voices."),
    "kiln": Cue(9.0, True, "Looping vast industrial cavern. Slow hot rumbling blast furnace breath, occasional soft popping embers, quiet ominous metallic creaking reverberating from very far away, no music."),
    "cavern": Cue(9.0, True, "Immense submerged cathedral ambience. A far waterfall, sparse echoing drips landing on a deep pool. Seamless quiet steady bed, realistic detailed stereo field recording, no music, no voices."),
    "glass": Cue(9.0, True, "Looping airy winter wind through an enormous frosted forest. Sparse tiny crystalline wind chimes like ice on branches, spacious hushed atmosphere. No music."),
    "summit": Cue(9.0, True, "Looping deep winds high up in an open stone belfry over the sea, low rushing gusts, faint flapping banners, a distant large bronze resonance. No music, no voices."),
    "stride": Cue(.61, False, "One isolated quick firm boot footstep on wet rough gravel, short gritty crunch and cloth scuff, close dry recording, no background sounds."),

    "fire": Cue(
        1.15,
        False,
        "A powerful fireball spell launching with an instant tight explosive whoomph, trail of sizzling embers. One isolated fantasy action RPG sound, no music.",
    ),
    "lightning": Cue(
        1.05,
        False,
        "Single dramatic lightning spell. Loud crisp electric snap into sharp sizzling arcing voltage, deep thunderous impact with a short tail. Dry, close, no music.",
    ),
    "ice": Cue(
        1.25,
        False,
        "A single burst of brittle crystalline ice rapidly growing then shattering into tiny sparkling shards. Punchy crunchy onset, crisp, magical, no music.",
    ),
    "water": Cue(
        1.15,
        False,
        "Magic water surge. One sudden weighty splash from a powerful spiral of water hitting stone with a clean foamy spray. Isolated, wide and close.",
    ),
    "wind": Cue(
        1.20,
        False,
        "Single air spell like a violent swirling gust flying past very fast, rising airy whoosh ending with a low pressure thump. Isolated, no music.",
    ),
    "void": Cue(
        1.30,
        False,
        "One dark magic implosion. Sinister breathy reversed spectral hiss sucked into a deep bass pulse and a hollow dimensional tear. Powerful, quick, no speech or music.",
    ),
    "earth": Cue(
        1.25,
        False,
        "One chunky stone spell. Immediate heavy ground slam cracking blocks of rock then small pebbles clattering on flagstones. Isolated physical impact. No music.",
    ),
    "nature": Cue(
        1.15,
        False,
        "One rapid magical growth of thorny tree roots. Sudden close-up creaking woody twigs bursting upward with rushing leaves. Clear crunchy attack. No music.",
    ),
    "blink": Cue(
        0.70,
        False,
        "Short, swift, whispery magical teleport spell, airy zip into a bright shimmering glass ping. Tight clean isolated game action. No voice.",
    ),
    "hurt": Cue(
        0.65,
        False,
        "One sharp hard impact against a leather coat with an underlying low chest thump, metal buckle rattle. Close dry foley. No voice.",
    ),
    "enemy": Cue(
        0.95,
        False,
        "A short sinister metallic shriek as an ancient bronze golem jerks into motion. Hollow and echoing, immediate onset. Isolated, no music.",
    ),
    "kill": Cue(
        1.45,
        False,
        "An ancient clockwork knight shatters. Deep metallic crunch, scattered scraps of metal ringing on stone, spectral sigh. Single impact, isolated.",
    ),
    "harbor": Cue(
        13,
        True,
        "Calm dark fantasy ambience. Soft lapping of water under stone arches, distant airy breeze through ruined cathedral windows, occasional water droplets with long echo. Wide stereo. No music or voices.",
    ),
}


def api_key():
    value = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if not value:
        try:
            with KEY_FILE.open(encoding="utf-8") as handle:
                info = os.fstat(handle.fileno())
                if (
                    not stat.S_ISREG(info.st_mode)
                    or info.st_uid != os.getuid()
                    or info.st_mode & 0o077
                ):
                    raise ValueError(
                        f"Use a key file owned by you with mode 600: {KEY_FILE}"
                    )
                value = handle.read(2048).strip()
        except FileNotFoundError:
            pass
    if not value:
        raise ValueError(
            f"Set ELEVENLABS_API_KEY or put the raw key in {KEY_FILE} (mode 600)."
        )
    if (
        not value.isascii()
        or not value.isprintable()
        or any(c.isspace() for c in value)
    ):
        raise ValueError("The API key must contain one token.")
    return value


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        # A redirect must never forward the private xi-api-key header.
        return None


def looks_like_mp3(header):
    return header[:3] == b"ID3" or (
        len(header) >= 2 and header[0] == 0xFF and header[1] & 0xE0 == 0xE0
    )


def generate(name, key, destination):
    cue = CUES[name]
    body = json.dumps(
        {
            "text": cue.prompt,
            "duration_seconds": cue.seconds,
            "loop": cue.loop,
            "model_id": cue.model_id,
        }
    ).encode()
    request = urllib.request.Request(
        ENDPOINT,
        data=body,
        headers={
            "Content-Type": "application/json",
            "Accept": "audio/mpeg",
            "xi-api-key": key,
        },
    )
    opener = urllib.request.build_opener(NoRedirect())
    try:
        with opener.open(request, timeout=120) as response:
            sound = response.read()
            expected = response.headers.get("Content-Length")
            if (
                (expected and int(expected) != len(sound))
                or len(sound) < 512
                or not looks_like_mp3(sound)
            ):
                raise ValueError(
                    f"{name}: ElevenLabs returned incomplete or unexpected audio."
                )
    except urllib.error.HTTPError as error:
        error.close()
        raise ValueError(
            f"{name}: ElevenLabs returned HTTP {error.code}. Check key permissions, credits and rate limits."
        ) from None
    except http.client.IncompleteRead:
        raise ValueError(
            f"{name}: transfer ended early. No audio file was written."
        ) from None
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(
            dir=destination.parent, prefix=f".{name}-", delete=False
        ) as handle:
            temporary = Path(handle.name)
            handle.write(sound)
            handle.flush()
            os.fsync(handle.fileno())
        temporary.replace(destination)
    finally:
        if temporary:
            temporary.unlink(missing_ok=True)


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "cues", nargs="*", metavar="CUE", help="one or more cue IDs from --list"
    )
    parser.add_argument(
        "--list", action="store_true", help="list cues without contacting ElevenLabs"
    )
    parser.add_argument(
        "--all",
        action="store_true",
        help="generate all missing cues (uses API credits)",
    )
    args = parser.parse_args()
    if args.list:
        for name, cue in CUES.items():
            print(
                f"{name:15s} {cue.seconds:4.1f}s  {'loop' if cue.loop else 'one-shot'}"
            )
        return
    if bool(args.cues) == args.all:
        parser.error("specify cue IDs or --all")
    names = list(CUES) if args.all else list(dict.fromkeys(args.cues))
    unknown = [name for name in names if name not in CUES]
    if unknown:
        parser.error("unknown cue(s): " + ", ".join(unknown))
    DESTINATION.mkdir(parents=True, exist_ok=True)
    # Serialize generation across simultaneous CLI calls to avoid duplicate paid requests.
    directory_fd = os.open(DESTINATION, os.O_RDONLY)
    try:
        fcntl.flock(directory_fd, fcntl.LOCK_EX)
        key = None
        for name in names:
            destination = DESTINATION / f"{name}.mp3"
            if destination.exists():
                with destination.open("rb") as handle:
                    if destination.stat().st_size < 512 or not looks_like_mp3(
                        handle.read(4)
                    ):
                        raise ValueError(
                            f"{destination} is not a valid MP3. Move it aside before regenerating."
                        )
                print(f"Kept {destination.name}")
                continue
            if key is None:
                key = api_key()
            print(f"Generating {name}…", flush=True)
            generate(name, key, destination)
            print(f"Wrote {destination.name}")
    finally:
        os.close(directory_fd)


if __name__ == "__main__":
    try:
        run()
    except (ValueError, OSError) as error:
        sys.exit(str(error))
