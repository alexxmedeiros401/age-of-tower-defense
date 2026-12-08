# Maya (Modern hero): adds crisp two-handed sniper rifle firing recoil + muzzle kick on Attack
# while preserving steady Combat aim, Ability smoke grenade toss, Cheer, and Idle.
import math
from mathutils import Vector as V

HERO = 'maya'
HOLD_PROPS = ['rifle']
HOLD = 0.16
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

PR = V((-0.86, 0.16, 1.16))
PRH = V((-0.96, 0.14, 1.56))
PL = V((0.86, 0.16, 1.16))
PLH = V((0.96, 0.14, 1.66))


def path(keys, pole, hi):
    return [(f, V(w), hi if w[2] > 1.58 else pole) for f, w in keys]


def recoil_env(f):
    if f <= 1 or f >= 14:
        return 0.0
    if f <= 4:
        return math.sin(((f - 1) / 3.0) * math.pi * 0.5)
    t = 1.0 - (f - 4) / 10.0
    return t * t


def atk_off(f):
    k = recoil_env(f)
    return V((0.0, 0.09 * k, 0.04 * k))


def atk_rot(f):
    return ((1, 0, 0), -16.0 * recoil_env(f))


CLIPS = {
    'Attack': {   # Snappy sniper rifle recoil kickback + muzzle lift + clean re-aim
        'R': {'offset': atk_off, 'full': 0.03},
        'L': {'offset': atk_off, 'full': 0.03},
        'hand_R': 'world', 'hand_L': 'world',
        'world_rot_R': atk_rot, 'world_rot_L': atk_rot,
        'tw_max': 80, 'wrist_max': 52, 'hand_smooth': 1.0,
    },
    'Ability': {
        'L': path([(0, (0.12, -0.48, 1.26)), (7, (0.38, -0.18, 1.16)), (14, (0.46, -0.14, 1.24)),
                   (21, (0.34, -0.34, 1.66)), (28, (0.38, -0.24, 1.40)), (35, (0.46, -0.06, 1.54)),
                   (42, (0.50, -0.14, 1.70)), (49, (0.50, -0.32, 1.80)), (56, (0.50, -0.32, 1.80)),
                   (63, (0.18, -0.40, 1.28)), (70, (0.12, -0.48, 1.26))], PL, PLH),
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 2.0,
        'hand_slerp_L': [(58, 68)],
    },
    'Cheer': {
        'R': path([(0, (-0.23, -0.29, 1.25)), (4, (-0.40, -0.18, 1.12)), (8, (-0.52, -0.14, 1.38)),
                   (12, (-0.56, -0.08, 1.54)), (16, (-0.56, -0.09, 1.57)), (24, (-0.56, -0.08, 1.54)),
                   (32, (-0.56, -0.08, 1.54)), (36, (-0.52, -0.14, 1.34)), (40, (-0.40, -0.18, 1.12)),
                   (44, (-0.18, -0.29, 1.24)), (48, (-0.23, -0.29, 1.25))], PR, PRH),
        'L': path([(0, (0.13, -0.48, 1.26)), (4, (0.36, -0.40, 1.28)), (8, (0.58, -0.18, 1.78)),
                   (12, (0.53, -0.10, 1.88)), (16, (0.46, -0.15, 1.90)), (20, (0.46, -0.15, 1.90)),
                   (24, (0.53, -0.10, 1.88)), (32, (0.53, -0.10, 1.88)), (36, (0.56, -0.14, 1.80)),
                   (40, (0.46, -0.38, 1.34)), (44, (0.26, -0.46, 1.29)), (48, (0.13, -0.48, 1.26))], PL, PLH),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
    'Idle': {
        'L': path([(0, (0.23, -0.48, 1.22)), (60, (0.23, -0.48, 1.22)), (66, (0.36, -0.32, 1.38)),
                   (72, (0.44, -0.12, 1.56)), (84, (0.44, -0.04, 1.62)), (96, (0.44, -0.12, 1.56)),
                   (102, (0.36, -0.32, 1.38)), (108, (0.24, -0.47, 1.22)), (120, (0.23, -0.48, 1.22))], PL, PLH),
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 2.0,
        'loop': True,
    },
}
