# Nova (Digital hero): eliminates the 86 deg upper-arm twists across Combat, Attack, Ability, and Cheer by
# capping shoulder roll (PSI_MAX=30), sharing forearm twist (tw_max=80), and clamping wrist bends (wrist_max=48)
# while preserving her exact one-handed laser aim (LASER_TIPS.nova) and skyward signal.
import math
from mathutils import Vector as V

HERO = 'nova'
HOLD_PROPS = ['laser']
HOLD = 0.16
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.295, 0.060, 1.360), L (+0.295, 0.060, 1.360), Lu=0.315, Lf=0.276 (tot=0.591)
AIM_R = (-0.74, -0.24, 1.36)
PR = V((-0.94, 0.14, 1.24))
PRH = V((-1.00, 0.14, 1.66))
PL = V((0.88, 0.16, 1.20))
PLH = V((0.96, 0.14, 1.68))


def path(keys, pole, hi):
    return [(f, V(w), hi if w[2] > 1.58 else pole) for f, w in keys]


def combat_r(f, n=40):
    return V(AIM_R) + V((0, 0, 0.005 * math.sin(2 * math.pi * f / n))), PR


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
    'Attack': {
        'R': path([(0, (-0.74, -0.24, 1.36)), (2, (-0.73, -0.22, 1.35)), (5, (-0.72, -0.20, 1.35)),
                   (9, (-0.73, -0.22, 1.35)), (12, (-0.74, -0.23, 1.36)), (18, (-0.74, -0.24, 1.36))], PR, PRH),
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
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
