#!/usr/bin/env python3
"""Builds assets/sounds/*.wav from CC0 sound packs, synthesizing what they lack.

Usage: python3 tools/make_sounds.py [CACHE_DIR]

Needs ffmpeg and numpy. The packs are downloaded into CACHE_DIR (a temporary
folder by default) and are not committed; assets/sounds/CREDITS.md names them.
"""
import os
import subprocess
import sys
import tempfile
import urllib.request
import wave
import zipfile

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
SITE = "https://opengameart.org/sites/default/files/"
PACKS = {
    "owlish": "Game_SFX_by_OwlishMedia_0.zip",
    "rpg": "rpg_sound_pack.zip",
    "hundred": "100-CC0-SFX_0.zip",
    "creature": "80-CC0-creature-SFX_0.zip",
    "kenney": "RPGsounds_Kenney.zip",
    "retro": "The%20Essential%20Retro%20Video%20Game%20Sound%20Effects%20Collection"
             "%20%5B512%20sounds%5D.zip",
}

# name: (pack, file, longest in seconds, playback speed)
FROM_PACKS = {
    # The explorer and the powers.
    "whip": ("rpg", "swing", 0.3, 1.25),
    "whip_hit": ("hundred", "hit_02", 0.3, 1.0),
    "crit": ("hundred", "metal_02", 0.35, 1.3),
    "hurt": ("creature", "hurt_04", 0.4, 1.0),
    "death": ("retro", "sfx_sounds_falling1", 0.9, 0.8),
    "dash": ("rpg", "swing2", 0.3, 0.7),
    "perfect_dash": ("retro", "sfx_sounds_powerup6", 0.5, 1.0),
    "perfect_blast": ("retro", "sfx_exp_short_soft1", 0.5, 1.0),
    "step_stone": ("kenney", "footstep05", 0.2, 1.0),
    "step_planks": ("kenney", "footstep00", 0.2, 0.85),
    "shield": ("hundred", "metal_03", 0.35, 0.8),
    "revive": ("retro", "sfx_sounds_powerup1", 0.9, 0.8),
    "heal": ("rpg", "bubble2", 0.4, 1.2),
    "ember_burst": ("retro", "sfx_exp_medium3", 1.0, 1.0),
    "gale_arrow": ("owlish", "spring1", 0.35, 1.8),
    "stun": ("retro", "sfx_sounds_interaction1", 0.3, 0.8),
    "spirit_summon": ("rpg", "shade2", 0.7, 1.3),
    "spirit_strike": ("owlish", "tinywarble", 0.2, 1.4),
    "spirit_death": ("rpg", "shade1", 0.6, 0.8),
    "power_ready": ("retro", "sfx_coin_double3", 0.3, 1.2),
    # The bosses.
    "transform": ("creature", "roar_02", 1.3, 0.75),
    "boss_death": ("retro", "sfx_exp_long2", 2.2, 0.9),
    "slime_hop": ("rpg", "slime3", 0.4, 1.0),
    "slime_land": ("rpg", "slime8", 0.6, 0.75),
    "slime_roll": ("rpg", "slime10", 0.5, 0.6),
    "slime_spit": ("creature", "spit_01", 0.5, 1.0),
    "slime_split": ("owlish", "plop", 0.3, 0.6),
    "slime_puddle": ("rpg", "slime1", 0.3, 1.5),
    "golem_slam": ("hundred", "slam_02", 0.6, 0.7),
    "golem_charge": ("retro", "sfx_exp_short_soft2", 0.6, 0.7),
    "golem_meteor": ("retro", "sfx_exp_short_hard2", 0.6, 0.8),
    "tree_roots": ("kenney", "creak2", 0.8, 0.7),
    "tree_sweep": ("rpg", "swing3", 0.5, 0.45),
    "tree_seeds": ("hundred", "wooden_02", 0.4, 1.4),
    "ghost_grab": ("rpg", "shade6", 0.9, 1.2),
    "ghost_dash": ("rpg", "shade8", 0.9, 1.5),
    "ghost_darkness": ("hundred", "gong_02", 1.2, 0.55),
    "lantern_break": ("hundred", "glass_04", 0.8, 1.0),
    "possession": ("owlish", "wobbledown", 0.6, 0.7),
    "serpent_surface": ("hundred", "splash_02", 0.6, 1.0),
    "serpent_lunge": ("rpg", "bite-small3", 0.5, 0.65),
    "serpent_tail": ("hundred", "splash_01", 0.7, 0.6),
    "serpent_wave": ("owlish", "oceanwave2", 1.6, 1.3),
    "serpent_tide": ("retro", "sfx_exp_long4", 1.8, 0.55),
    # A cue of its own for every attack that is coming.
    "warn_slam": ("retro", "sfx_sounds_button3", 0.4, 0.55),
    "warn_charge": ("retro", "sfx_lowhealth_alarmloop6", 0.3, 0.8),
    "warn_meteor": ("retro", "sfx_wpn_grenadewhistle1", 0.7, 1.4),
    "warn_flop": ("owlish", "wobbleup", 0.4, 0.8),
    "warn_spit": ("creature", "spit_03", 0.4, 1.4),
    "warn_roll": ("owlish", "wobbleup2", 0.4, 0.55),
    "warn_lunge": ("owlish", "spring2", 0.45, 1.3),
    "warn_roots": ("kenney", "creak1", 0.5, 1.2),
    "warn_sweep": ("kenney", "creak3", 0.35, 0.7),
    "warn_seeds": ("retro", "sfx_sounds_interaction18", 0.4, 1.0),
    "warn_grab": ("rpg", "shade4", 0.6, 1.6),
    "warn_dash": ("retro", "sfx_sounds_button14", 0.4, 1.3),
    "warn_possess": ("owlish", "whistle2", 0.6, 0.6),
    "warn_bite": ("rpg", "mnstr1", 0.45, 1.3),
    "warn_tail": ("rpg", "mnstr5", 0.6, 0.7),
    "warn_wave": ("rpg", "giant2", 0.7, 1.0),
    "warn_maelstrom": ("retro", "sfx_movement_portal5", 0.8, 0.8),
    # Camp and menus.
    "menu_move": ("retro", "sfx_menu_move2", 0.15, 1.0),
    "menu_confirm": ("retro", "sfx_menu_select2", 0.3, 1.0),
    "upgrade": ("kenney", "handleCoins", 0.8, 1.0),
    "cant_buy": ("retro", "sfx_sounds_error10", 0.3, 0.8),
    "old_man": ("creature", "grunt_02", 0.5, 1.15),
    "core_pickup": ("retro", "sfx_sounds_powerup18", 0.9, 0.7),
    "door_open": ("hundred", "door_01", 1.5, 0.8),
}


def fetch(cache):
    """Unpacks every pack under cache, and returns where each sound file is."""
    found = {}
    for pack, name in PACKS.items():
        folder = os.path.join(cache, pack)
        if not os.path.isdir(folder):
            archive = folder + ".zip"
            if not os.path.exists(archive):
                print("downloading", pack)
                urllib.request.urlretrieve(SITE + name, archive)
            with zipfile.ZipFile(archive) as packed:
                packed.extractall(folder)
        for root, _, files in os.walk(folder):
            if "__MACOSX" in root:
                continue
            for file in files:
                stem, ext = os.path.splitext(file)
                if ext.lower() in (".wav", ".ogg", ".mp3", ".flac"):
                    found[(pack, stem)] = os.path.join(root, file)
    return found


def decode(path, speed=1.0):
    """A file as mono samples in -1..1, played faster or slower."""
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE),
         "-f", "s16le", "-"], check=True, capture_output=True).stdout
    samples = np.frombuffer(raw, dtype=np.int16).astype(float) / 32768.0
    if speed != 1.0:
        at = np.arange(0, len(samples) - 1, speed)
        samples = np.interp(at, np.arange(len(samples)), samples)
    return samples


def finish(samples, longest=None, peak=0.8):
    """Starts at the first thing heard, ends softly, at an even loudness."""
    loud = np.nonzero(np.abs(samples) > 0.01)[0]
    if len(loud):
        samples = samples[loud[0]:loud[-1] + 1]
    if longest:
        samples = samples[:int(longest * RATE)]
    samples = samples.copy()
    fade = min(int(0.03 * RATE), len(samples))
    samples[-fade:] *= np.linspace(1.0, 0.0, fade)
    return samples * peak / max(np.abs(samples).max(), 1e-6)


def save(name, samples):
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes((samples * 32767).astype(np.int16).tobytes())


def times(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def smooth(noise, width):
    return np.convolve(noise, np.ones(width) / width, mode="same")


def place(into, samples, at):
    """Mixes samples into a loop, wrapping round its end."""
    start = int(at * RATE)
    for i in range(0, len(samples), len(into)):
        part = samples[i:i + len(into)]
        index = (np.arange(len(part)) + start + i) % len(into)
        into[index] += part


def synthesized(found):
    rng = np.random.default_rng(7)
    made = {}
    # Two low thumps.
    t = times(0.45)
    beat = np.zeros_like(t)
    for at, loud in ((0.0, 1.0), (0.17, 0.7)):
        since = np.clip(t - at, 0, None)
        beat += loud * (t >= at) * np.sin(2 * np.pi * 58 * since) * np.exp(-since * 22)
    made["heartbeat"] = finish(beat, peak=0.9)
    # A rustle underfoot.
    t = times(0.14)
    rustle = rng.normal(0, 1, len(t))
    rustle -= smooth(rustle, 6)
    made["step_leaves"] = finish(rustle * np.exp(-t * 30) * (1 + np.sin(t * 400)), peak=0.5)
    # A small fire: a soft roar with sparks. Loops.
    t = times(2.0)
    fire = smooth(rng.normal(0, 1, len(t)), 30) * 1.5
    for _ in range(28):
        spark = rng.normal(0, 1, int(0.012 * RATE)) * np.linspace(1, 0, int(0.012 * RATE))
        place(fire, spark * rng.uniform(0.2, 0.9), rng.uniform(0, 2.0))
    made["burn_loop"] = fire * 0.5 / np.abs(fire).max()
    # Water going round. Loops.
    t = times(2.0)
    swirl = smooth(rng.normal(0, 1, len(t)), 14) * (0.6 + 0.4 * np.sin(2 * np.pi * 2.0 * t))
    swirl += 0.12 * np.sin(2 * np.pi * np.cumsum(180 + 60 * np.sin(2 * np.pi * t)) / RATE)
    made["serpent_maelstrom"] = swirl * 0.7 / np.abs(swirl).max()
    # A two-note drone for when time has run out. Loops.
    t = times(1.0)
    drone = np.sign(np.sin(2 * np.pi * np.where(t < 0.5, 220, 196) * t)) * 0.25
    made["instant_death"] = smooth(drone, 4)
    # Wind through the trees. Loops: every swell has a whole number of turns.
    t = times(8.0)
    wind = smooth(rng.normal(0, 1, len(t)), 40)
    wind *= 0.6 + 0.4 * np.sin(2 * np.pi * 2 * t / 8.0) * np.sin(2 * np.pi * 3 * t / 8.0)
    made["amb_wind"] = wind * 0.5 / np.abs(wind).max()
    # Water dripping in the cave, with its echo. Loops.
    cave = np.zeros(int(8.0 * RATE))
    for at, pitch in ((0.6, 900), (2.3, 1250), (3.1, 780), (4.9, 1100), (6.4, 950), (7.2, 1400)):
        t = times(0.12)
        drip = np.sin(2 * np.pi * np.cumsum(pitch + 2500 * t) / RATE) * np.exp(-t * 45)
        for echo in range(4):
            place(cave, drip * 0.5 ** echo, at + 0.23 * echo)
    made["amb_cave"] = cave * 0.6 / np.abs(cave).max()
    # Birds in the jungle and waves round the dock, from the packs' recordings.
    jungle = smooth(rng.normal(0, 0.03, int(9.0 * RATE)), 20)
    for at, bird in ((0.5, "birdchirp"), (2.4, "birdchirp3"), (4.2, "birdchirp2"),
                     (5.0, "birdchirp5"), (7.3, "birdchirp4")):
        place(jungle, finish(decode(found[("owlish", bird)]), peak=0.5), at)
    made["amb_jungle"] = jungle
    waves = np.zeros(int(9.0 * RATE))
    for at, wave_name in ((0.0, "oceanwave1"), (2.8, "oceanwave4"), (5.9, "oceanwave3")):
        swell = finish(decode(found[("owlish", wave_name)]), longest=3.4, peak=0.6)
        ramp = int(0.6 * RATE)
        swell[:ramp] *= np.linspace(0, 1, ramp)
        swell[-ramp:] *= np.linspace(1, 0, ramp)
        place(waves, swell, at)
    made["amb_waves"] = waves
    return made


def main():
    cache = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        tempfile.gettempdir(), "bossfight-sound-packs")
    os.makedirs(cache, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    found = fetch(cache)
    for name, (pack, file, longest, speed) in FROM_PACKS.items():
        save(name, finish(decode(found[(pack, file)], speed), longest))
    made = synthesized(found)
    for name, samples in made.items():
        save(name, samples)
    print(len(FROM_PACKS), "from packs,", len(made), "made")


if __name__ == "__main__":
    main()
