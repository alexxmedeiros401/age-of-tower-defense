# Unit Zero (Data Center hero): adds heavy pneumatic arm-cannon firing recoil + barrel kick on Attack (SHOT 3, REC 4)
# while preserving clean Combat, Ability, Cheer, and Idle mech animations.
import math
from mathutils import Vector as V

HERO = 'zero'
TW_MAX = 70
PSI_MAX = 25
PSI_RATE = 6


def cannon_env(f):
    # SHOT 3, REC 4: snappy heavy kickback peaking at f=6, hydraulic pneumatic settle by f=24
    if f <= 2 or f >= 26:
        return 0.0
    if f <= 6:
        return math.sin(((f - 2) / 4.0) * math.pi * 0.5)
    t = 1.0 - (f - 6) / 20.0
    return t * t


def r_off(f):
    k = cannon_env(f)
    return V((0.0, 0.22 * k, 0.10 * k))


def l_off(f):
    k = cannon_env(f)
    return V((0.03 * k, 0.08 * k, 0.03 * k))


def r_rot(f):
    return ((1, 0, 0), -26.0 * cannon_env(f))


CLIPS = {
    'Attack': {
        'R': {'offset': r_off, 'full': 0.04},
        'L': {'offset': l_off, 'full': 0.02},
        'hand_R': 'world', 'hand_L': 'world',
        'world_rot_R': r_rot,
        'tw_max': 70, 'wrist_max': 48, 'hand_smooth': 1.0,
    },
}
