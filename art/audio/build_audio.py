"""Makes every sound effect and all music of Wardpaint from numbers. No recordings, no sample packs.

Usage: python art/audio/build_audio.py assets/audio [name ...]
Needs: pip install numpy scipy soundfile

Sound effects go to <out>/sfx/<name>.wav (16-bit, 44.1 kHz; mono for positioned sounds, stereo for
the player's gun and the wind), music to <out>/music/<name>.ogg (Vorbis, quality 0.5). Every sound has
its own fixed seed taken from its name, so a rebuild gives the same files. Levels: each effect is scaled
to the peak it should reach at volume 1.0 (the shotgun -1 dBFS, wind-ups -3, footsteps -14, UI about -12);
music is scaled to -16 LUFS by the estimate in levels.py.
"""

import os
import sys
import zlib

import numpy as np
import soundfile

import alpha
import arsenal
import bludicka
import bubak
import mora
import music
import player
import striga
import ui
import vodnik
import wards
import weapons
import wolf
import world
from levels import to_loudness
from synth import RATE, finish

MUSIC_LUFS = -16.0

# name: (maker, peak dBFS, seamless loop)
EFFECTS = {
    "shotgun_fire": (weapons.shotgun_fire, -1.0, False),
    "shotgun_tail_yard": (weapons.shotgun_tail_yard, -9.0, False),
    "shotgun_tail_house": (weapons.shotgun_tail_house, -10.0, False),
    "shotgun_reload": (weapons.shotgun_reload, -12.0, False),
    "shotgun_empty": (weapons.shotgun_empty, -14.0, False),
    "axe_swing_1": (weapons.axe_swing(950), -10.0, False),
    "axe_swing_2": (weapons.axe_swing(1400), -10.0, False),
    "axe_hit_straw": (weapons.axe_hit_straw, -4.0, False),
    "axe_hit_fur": (weapons.axe_hit_fur, -4.0, False),
    "axe_hit_wood": (weapons.axe_hit_wood, -4.0, False),
    "axe_hit_snow": (weapons.axe_hit_snow, -6.0, False),
    "weapon_raise": (weapons.weapon_raise, -14.0, False),
    "step_wood_1": (player.step_wood, -11.0, False),
    "step_wood_2": (player.step_wood, -11.0, False),
    "jump": (player.jump, -15.0, False),
    "land_soft": (player.land_soft, -14.0, False),
    "land_hard": (player.land_hard, -10.0, False),
    "slide": (player.slide, -13.0, False),
    "player_hurt_1": (player.player_hurt(118, player.UH), -7.0, False),
    "player_hurt_2": (player.player_hurt(104, player.AH), -7.0, False),
    "player_death": (player.player_death, -6.0, False),
    "pickup_shells": (player.pickup_shells, -7.0, False),
    "pickup_limewash": (player.pickup_limewash, -7.0, False),
    "pickup_health": (player.pickup_health, -7.0, False),
    "pickup_armour": (player.pickup_armour, -7.0, False),
    "pickup_weapon": (player.pickup_weapon, -5.0, False),
    "pickup_key": (player.pickup_key, -8.0, False),
    "ward_brush": (wards.ward_brush, -11.0, False),
    "ward_live": (wards.ward_live, -7.0, False),
    "ward_burn": (wards.ward_burn, -9.0, True),
    "ward_warm": (wards.ward_warm, -16.0, False),
    "ward_fade": (wards.ward_fade, -11.0, False),
    "ward_invalid": (wards.ward_invalid, -13.0, False),
    "creature_ignite": (wards.creature_ignite, -6.0, False),
    "ward_hum": (wards.ward_hum, -12.0, True),
    "ward_bind": (wards.ward_bind, -8.0, False),
    "ward_bell": (wards.ward_bell, -6.0, False),
    "ward_erase": (wards.ward_erase, -9.0, False),
    "ward_wash": (wards.ward_wash, -8.0, False),
    "ward_smear": (wards.ward_smear, -9.0, False),
    "pickup_ward": (wards.pickup_ward, -6.0, False),
    "revolver_fire": (arsenal.revolver_fire, -2.0, False),
    "revolver_tail_yard": (arsenal.revolver_tail_yard, -12.0, False),
    "revolver_tail_house": (arsenal.revolver_tail_house, -13.0, False),
    "revolver_turn": (arsenal.revolver_turn, -14.0, False),
    "revolver_empty": (arsenal.revolver_empty, -14.0, False),
    "nail_fire": (arsenal.nail_fire, -6.0, False),
    "crank_spin": (arsenal.crank_spin, -12.0, True),
    "crank_empty": (arsenal.crank_empty, -14.0, False),
    "sling_throw": (arsenal.sling_throw, -8.0, False),
    "sling_load": (arsenal.sling_load, -14.0, False),
    "sling_empty": (arsenal.sling_empty, -15.0, False),
    "pot_bounce": (arsenal.pot_bounce, -8.0, False),
    "pot_burst": (arsenal.pot_burst, -3.0, False),
    "rifle_fire": (arsenal.rifle_fire, -0.5, False),
    "rifle_tail_yard": (arsenal.rifle_tail_yard, -7.0, False),
    "rifle_tail_house": (arsenal.rifle_tail_house, -8.0, False),
    "rifle_bolt": (arsenal.rifle_bolt, -11.0, False),
    "rifle_empty": (arsenal.rifle_empty, -14.0, False),
    "pickup_bullets": (arsenal.pickup_bullets, -7.0, False),
    "pickup_nails": (arsenal.pickup_nails, -7.0, False),
    "pickup_pots": (arsenal.pickup_pots, -7.0, False),
    "bubak_idle_1": (bubak.bubak_idle(0), -13.0, False),
    "bubak_idle_2": (bubak.bubak_idle(1), -13.0, False),
    "bubak_alert": (bubak.bubak_alert, -6.0, False),
    "bubak_windup": (bubak.bubak_windup, -3.0, False),
    "bubak_attack": (bubak.bubak_attack, -7.0, False),
    "bubak_hit_1": (bubak.bubak_hit(0), -6.0, False),
    "bubak_hit_2": (bubak.bubak_hit(1), -6.0, False),
    "bubak_death": (bubak.bubak_death, -7.0, False),
    "bubak_step_1": (bubak.bubak_step, -17.0, False),
    "bubak_step_2": (bubak.bubak_step, -17.0, False),
    "wolf_howl": (wolf.wolf_howl, -13.0, False),
    "wolf_growl": (wolf.wolf_growl, -10.0, True),
    "wolf_alert": (wolf.wolf_alert, -6.0, False),
    "wolf_windup": (wolf.wolf_windup, -3.0, False),
    "wolf_attack": (wolf.wolf_attack, -5.0, False),
    "wolf_hit_1": (wolf.wolf_hit(0), -6.0, False),
    "wolf_hit_2": (wolf.wolf_hit(1), -6.0, False),
    "wolf_death": (wolf.wolf_death, -5.0, False),
    "wolf_step_1": (wolf.wolf_step, -18.0, False),
    "wolf_step_2": (wolf.wolf_step, -18.0, False),
    "bludicka_idle_1": (bludicka.bludicka_idle(0), -14.0, False),
    "bludicka_idle_2": (bludicka.bludicka_idle(1), -14.0, False),
    "bludicka_alert": (bludicka.bludicka_alert, -6.0, False),
    "bludicka_windup": (bludicka.bludicka_windup, -3.0, False),
    "bludicka_attack": (bludicka.bludicka_attack, -6.0, False),
    "bludicka_hit_1": (bludicka.bludicka_hit(0), -6.0, False),
    "bludicka_hit_2": (bludicka.bludicka_hit(1), -6.0, False),
    "bludicka_death": (bludicka.bludicka_death, -6.0, False),
    "spark_burst": (bludicka.spark_burst, -8.0, False),
    "impact_light_1": (bludicka.impact_light(0), -4.0, False),
    "impact_light_2": (bludicka.impact_light(1), -4.0, False),
    "axe_hit_light": (bludicka.axe_hit_light, -4.0, False),
    "alpha_idle_1": (alpha.alpha_idle(0), -13.0, False),
    "alpha_idle_2": (alpha.alpha_idle(1), -13.0, False),
    "alpha_alert": (alpha.alpha_alert, -5.0, False),
    "alpha_windup": (alpha.alpha_windup, -3.0, False),
    "alpha_attack": (alpha.alpha_attack, -5.0, False),
    "alpha_hit_1": (alpha.alpha_hit(0), -6.0, False),
    "alpha_hit_2": (alpha.alpha_hit(1), -6.0, False),
    "alpha_death": (alpha.alpha_death, -5.0, False),
    "alpha_howl": (alpha.alpha_howl, -9.0, False),
    "mora_idle_1": (mora.mora_idle(0), -14.0, False),
    "mora_idle_2": (mora.mora_idle(1), -14.0, False),
    "mora_alert": (mora.mora_alert, -6.0, False),
    "mora_emerge": (mora.mora_emerge, -8.0, False),
    "mora_windup": (mora.mora_windup, -3.0, False),
    "mora_attack": (mora.mora_attack, -6.0, False),
    "mora_pin": (mora.mora_pin, -5.0, False),
    "mora_hit_1": (mora.mora_hit(0), -6.0, False),
    "mora_hit_2": (mora.mora_hit(1), -6.0, False),
    "mora_death": (mora.mora_death, -6.0, False),
    "vodnik_idle_1": (vodnik.vodnik_idle(0), -12.0, False),
    "vodnik_idle_2": (vodnik.vodnik_idle(1), -12.0, False),
    "vodnik_alert": (vodnik.vodnik_alert, -5.0, False),
    "vodnik_windup": (vodnik.vodnik_windup, -3.0, False),
    "vodnik_attack": (vodnik.vodnik_attack, -4.0, False),
    "vodnik_hook_windup": (vodnik.vodnik_hook_windup, -5.0, False),
    "vodnik_hook": (vodnik.vodnik_hook, -5.0, False),
    "vodnik_hit_1": (vodnik.vodnik_hit(0), -6.0, False),
    "vodnik_hit_2": (vodnik.vodnik_hit(1), -6.0, False),
    "vodnik_death": (vodnik.vodnik_death, -4.0, False),
    "vodnik_pot": (vodnik.vodnik_pot, -4.0, False),
    "vodnik_douse": (vodnik.vodnik_douse, -6.0, False),
    "water_splash": (vodnik.water_splash, -5.0, False),
    "wind": (world.wind, -13.0, True),
    "lantern": (world.lantern, -22.0, True),
    "fire": (world.fire, -15.0, True),
    "door_creak": (world.door_creak, -10.0, False),
    "gate_open": (world.gate_open, -9.0, False),
    "door_locked": (world.door_locked, -9.0, False),
    "checkpoint": (world.checkpoint, -6.0, False),
    "secret_found": (world.secret_found, -7.0, False),
    "level_exit": (world.level_exit, -6.0, False),
    "ice_creak": (world.ice_creak, -9.0, False),
    "dog_bark_far": (world.dog_bark_far, -18.0, False),
    "results_tick": (ui.results_tick, -15.0, False),
    "results_stamp": (ui.results_stamp, -10.0, False),
    "ui_hover": (ui.ui_hover, -16.0, False),
    "striga_idle_1": (striga.striga_idle(0), -14.0, False),
    "striga_idle_2": (striga.striga_idle(1), -14.0, False),
    "striga_alert": (striga.striga_alert, -6.0, False),
    "striga_windup": (striga.striga_windup, -3.0, False),
    "striga_attack": (striga.striga_attack, -6.0, False),
    "striga_hit_1": (striga.striga_hit(0), -6.0, False),
    "striga_hit_2": (striga.striga_hit(1), -6.0, False),
    "striga_death": (striga.striga_death, -6.0, False),
    "striga_leap": (striga.striga_leap, -8.0, False),
    "curse_burst": (striga.curse_burst, -5.0, False),
    "impact_ash_1": (striga.impact_ash(0), -4.0, False),
    "impact_ash_2": (striga.impact_ash(1), -4.0, False),
    "axe_hit_ash": (striga.axe_hit_ash, -4.0, False),
    "ui_click": (ui.ui_click, -12.0, False),
    "ui_confirm": (ui.ui_confirm, -11.0, False),
    "ui_back": (ui.ui_back, -13.0, False),
    "ui_error": (ui.ui_error, -12.0, False),
}
for number in range(1, 5):
    EFFECTS[f"step_snow_{number}"] = (player.step_snow, -14.0, False)
IMPACTS = {"straw": (weapons.impact_straw, -4.0), "fur": (weapons.impact_fur, -4.0),
           "wood": (weapons.impact_wood, -6.0), "snow": (weapons.impact_snow, -8.0),
           "hair": (mora.impact_hair, -5.0), "water": (vodnik.impact_water, -5.0)}
for number in range(1, 3):
    for material, (maker, peak) in IMPACTS.items():
        EFFECTS[f"impact_{material}_{number}"] = (maker, peak, False)

MUSIC = {
    "music_explore": music.music_explore,
    "music_tension": music.music_tension,
    "music_fight": music.music_fight,
    "music_menu": music.music_menu,
    "stinger_results": music.stinger_results,
    "stinger_death": music.stinger_death,
}


def seed(name):
    return zlib.crc32(name.encode("utf-8"))


def write_wav(path, signal, rng):
    """16-bit with triangular dither so quiet tails fade into noise, not steps."""
    dither = (rng.uniform(-0.5, 0.5, signal.shape) + rng.uniform(-0.5, 0.5, signal.shape)) / 32768
    soundfile.write(path, np.clip(signal + dither, -1, 32767 / 32768), RATE, subtype="PCM_16")


def write_ogg(path, signal):
    """In small blocks: the Vorbis encoder overflows its stack on one long write."""
    with soundfile.SoundFile(path, "w", RATE, signal.shape[1], format="OGG", subtype="VORBIS", compression_level=0.5) as out:
        for start in range(0, len(signal), 8192):
            out.write(signal[start : start + 8192])


def build(out, name):
    rng = np.random.default_rng(seed(name))
    if name in MUSIC:
        signal, reduction = to_loudness(MUSIC[name](rng), MUSIC_LUFS, name.startswith("music_"))
        write_ogg(os.path.join(out, "music", name + ".ogg"), signal)
        print(f"{name}: limiter took at most {abs(reduction):.1f} dB off the loudest peaks")
        return signal
    maker, peak, loop = EFFECTS[name]
    signal = finish(maker(rng), peak, loop)
    write_wav(os.path.join(out, "sfx", name + ".wav"), signal, rng)
    return signal


def main():
    out, names = sys.argv[1], sys.argv[2:] or list(EFFECTS) + list(MUSIC)
    unknown = [name for name in names if name not in EFFECTS and name not in MUSIC]
    if unknown:
        sys.exit("unknown: " + ", ".join(unknown))
    for folder in ("sfx", "music"):
        os.makedirs(os.path.join(out, folder), exist_ok=True)
    for name in names:
        signal = build(out, name)
        print(f"{name}: {len(signal) / RATE:.2f} s")


if __name__ == "__main__":
    main()
