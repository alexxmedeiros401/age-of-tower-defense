# Commander Vega (Data Center hero): preserves LASER_TIPS.vega plasma pistol aim at SHOT=2 while adding
# a weighty plasma-pistol recoil kick + muzzle flip in Attack, and lifts the Ability killswitch clearly into view.
import math
from mathutils import Vector as V

HERO = 'vega'
HOLD_PROPS = ['pistol', 'switch']
HOLD = 0.16
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

AIM_R = (-0.81, -0.29, 1.43)
PR = V((-0.96, 0.14, 1.26))
PRH = V((-1.02, 0.14, 1.66))
PL = V((0.92, 0.16, 1.20))
PLH = V((0.98, 0.14, 1.70))


def path(keys, pole, hi):
    return [(f, V(w), hi if w[2] > 1.60 else pole) for f, w in keys]


def combat_r(f, n=40):
    return V(AIM_R) + V((0, 0, 0.005 * math.sin(2 * math.pi * f / n))), PR


def atk_rot(f):
    # SHOT=2: heavy plasma muzzle flip peaking at f=5, settling smoothly by f=14
    if f <= 2 or f >= 15:
        return ((1, 0, 0), 0.0)
    if f <= 5:
        return ((1, 0, 0), -26.0 * math.sin(((f - 2) / 3.0) * math.pi * 0.5))
    t = 1.0 - (f - 5) / 10.0
    return ((1, 0, 0), -26.0 * (t * t))


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
    'Attack': {   # Exact LASER_TIPS.vega aim at f=0..2, weighty plasma kickback & muzzle lift at f=3..8
        'R': path([(0, AIM_R), (2, AIM_R),
                   (4, (-0.70, -0.18, 1.52)), (7, (-0.72, -0.20, 1.50)),
                   (11, (-0.78, -0.26, 1.45)), (15, AIM_R), (18, AIM_R)], PR, PRH),
        'L': path([(0, (0.39, -0.05, 1.03)), (4, (0.43, -0.09, 1.07)),
                   (10, (0.41, -0.07, 1.05)), (18, (0.39, -0.05, 1.03))], PL, PLH),
        'hand_R': 'world', 'hand_L': 'world',
        'world_rot_R': atk_rot,
        'tw_max': 80, 'wrist_max': 54, 'hand_smooth': 1.2,
    },
    'Ability': {   # Killswitch raised cleanly forward-high (24-32) and pressed clearly at chest height (36-44)
        'R': path([(0, AIM_R), (6, (-0.46, -0.12, 1.05)), (12, (-0.44, -0.05, 0.97)),
                   (36, (-0.44, -0.06, 1.01)), (54, (-0.44, -0.05, 0.97)),
                   (60, (-0.54, -0.16, 1.18)), (66, AIM_R), (68, AIM_R)], PR, PRH),
        'L': path([(0, (0.39, -0.05, 1.03)), (6, (0.39, -0.05, 1.03)), (12, (0.40, 0.04, 0.88)),
                   (18, (0.48, -0.24, 1.50)), (24, (0.38, -0.28, 1.94)), (30, (0.38, -0.28, 1.92)),
                   (33, (0.34, -0.40, 1.56)), (36, (0.24, -0.46, 1.32)), (42, (0.24, -0.46, 1.32)),
                   (48, (0.32, -0.36, 1.14)), (54, (0.40, 0.04, 0.90)), (60, (0.42, 0.00, 1.05)),
                   (66, (0.39, -0.05, 1.03)), (68, (0.39, -0.05, 1.03))], PL, PLH),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
    'Cheer': {
        'R': path([(0, (-0.81, -0.28, 1.42)), (4, (-0.57, -0.28, 1.39)), (8, (-0.56, -0.14, 1.37)),
                   (16, (-0.56, -0.14, 1.39)), (32, (-0.56, -0.14, 1.37)), (36, (-0.57, -0.16, 1.37)),
                   (40, (-0.66, -0.23, 1.37)), (44, (-0.79, -0.28, 1.42)), (48, (-0.81, -0.28, 1.42))], PR, PRH),
        'L': path([(0, (0.39, -0.05, 1.03)), (4, (0.44, -0.31, 1.41)), (8, (0.42, -0.14, 2.02)),
                   (12, (0.40, -0.24, 1.94)), (16, (0.42, -0.14, 2.04)), (24, (0.40, -0.24, 1.94)),
                   (32, (0.40, -0.24, 1.94)), (36, (0.40, -0.24, 1.90)), (40, (0.44, -0.34, 1.48)),
                   (44, (0.39, -0.05, 1.04)), (48, (0.39, -0.05, 1.03))], PL, PLH),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
}
