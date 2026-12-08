# Nova (Digital hero): preserves exact LASER_TIPS.nova aim on f=0..1 while adding a crisp laser pistol recoil kick
# and muzzle flip in Attack (f=2..12) plus left balance-arm reaction.
import math
from mathutils import Vector as V

HERO = 'nova'
HOLD_PROPS = ['laser']
HOLD = 0.16
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

AIM_R = (-0.74, -0.24, 1.36)
PR = V((-0.94, 0.14, 1.24))
PRH = V((-1.00, 0.14, 1.66))
PL = V((0.88, 0.16, 1.20))
PLH = V((0.96, 0.14, 1.68))


def path(keys, pole, hi):
    return [(f, V(w), hi if w[2] > 1.58 else pole) for f, w in keys]


def combat_r(f, n=40):
    return V(AIM_R) + V((0, 0, 0.005 * math.sin(2 * math.pi * f / n))), PR


def atk_rot(f):
    if f <= 1 or f >= 14:
        return ((1, 0, 0), 0.0)
    if f <= 4:
        return ((1, 0, 0), -22.0 * math.sin(((f - 1) / 3.0) * math.pi * 0.5))
    t = 1.0 - (f - 4) / 10.0
    return ((1, 0, 0), -22.0 * (t * t))


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
    'Attack': {   # Keeps exact LASER_TIPS.nova alignment at f=0..1, then snappy kickback & muzzle flip
        'R': path([(0, AIM_R), (1, AIM_R),
                   (3, (-0.66, -0.14, 1.44)), (6, (-0.68, -0.16, 1.42)),
                   (10, (-0.72, -0.21, 1.38)), (14, AIM_R), (18, AIM_R)], PR, PRH),
        'L': path([(0, (0.02, -0.31, 1.14)), (3, (0.10, -0.26, 1.18)),
                   (9, (0.05, -0.29, 1.16)), (18, (0.02, -0.31, 1.14))], PL, PLH),
        'hand_R': 'world', 'hand_L': 'world',
        'world_rot_R': atk_rot,
        'tw_max': 80, 'wrist_max': 54, 'hand_smooth': 1.2,
    },
    'Ability': {
        'R': path([(0, AIM_R), (7, (-0.42, -0.13, 1.00)), (14, (0.11, -0.21, 1.33)),
                   (21, (0.11, -0.21, 1.31)), (28, (0.10, -0.22, 1.30)), (35, (-0.33, 0.05, 1.01)),
                   (42, (-0.35, 0.07, 0.97)), (49, (-0.35, 0.07, 0.97)), (56, (-0.41, -0.03, 0.99)),
                   (63, (-0.68, -0.30, 1.35)), (70, AIM_R)], PR, PRH),
        'L': path([(0, (0.02, -0.31, 1.14)), (7, (0.03, -0.30, 1.17)), (14, (0.07, -0.28, 1.23)),
                   (28, (0.07, -0.28, 1.23)), (35, (0.44, -0.20, 1.80)), (42, (0.45, -0.06, 1.95)),
                   (49, (0.45, -0.06, 1.95)), (56, (0.40, -0.24, 1.74)), (63, (0.02, -0.31, 1.14)),
                   (70, (0.02, -0.31, 1.14))], PL, PLH),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
    'Cheer': {
        'R': path([(0, (-0.75, -0.21, 1.36)), (4, (-0.50, -0.18, 1.32)), (8, (-0.54, -0.06, 1.68)),
                   (12, (-0.56, 0.01, 1.87)), (16, (-0.56, 0.00, 1.90)), (24, (-0.56, 0.02, 1.87)),
                   (32, (-0.56, 0.02, 1.87)), (36, (-0.55, -0.08, 1.60)), (40, (-0.50, -0.18, 1.32)),
                   (44, (-0.70, -0.21, 1.35)), (48, (-0.75, -0.21, 1.36))], PR, PRH),
        'L': path([(0, (0.02, -0.31, 1.14)), (4, (0.35, -0.33, 1.37)), (8, (0.50, -0.17, 1.76)),
                   (16, (0.51, -0.17, 1.90)), (24, (0.51, -0.16, 1.80)), (32, (0.51, -0.16, 1.80)),
                   (40, (0.41, -0.34, 1.41)), (44, (0.06, -0.31, 1.15)), (48, (0.02, -0.31, 1.14))], PL, PLH),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
}
