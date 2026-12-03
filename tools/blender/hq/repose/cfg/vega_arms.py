# Commander Vega (Data Center hero): eliminates the 86-110 deg upper-arm twists across Combat, Attack, Ability,
# and Cheer (PSI_MAX=30, no *_half bones), shares twist into forearms (tw_max=80), clamps wrist bends (wrist_max=48),
# and smooths Ability.L's killswitch drop while preserving plasma pistol aim (LASER_TIPS.vega) and switch grip.
import math
from mathutils import Vector as V

HERO = 'vega'
HOLD_PROPS = ['pistol', 'switch']
HOLD = 0.16
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.325, 0.070, 1.410), L (+0.325, 0.070, 1.410), Lu=0.340, Lf=0.298 (tot=0.638), no *_half
AIM_R = (-0.81, -0.29, 1.43)
PR = V((-0.96, 0.14, 1.26))
PRH = V((-1.02, 0.14, 1.66))
PL = V((0.92, 0.16, 1.20))
PLH = V((0.98, 0.14, 1.70))


def path(keys, pole, hi):
    return [(f, V(w), hi if w[2] > 1.60 else pole) for f, w in keys]


def combat_r(f, n=40):
    return V(AIM_R) + V((0, 0, 0.005 * math.sin(2 * math.pi * f / n))), PR


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
    'Attack': {
        'R': path([(0, (-0.81, -0.29, 1.43)), (3, (-0.77, -0.26, 1.42)), (6, (-0.75, -0.23, 1.42)),
                   (10, (-0.78, -0.26, 1.42)), (14, (-0.80, -0.29, 1.43)), (18, (-0.81, -0.29, 1.43))], PR, PRH),
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
    },
    'Ability': {   # Killswitch raised high (L 24-32) and slammed down (36-42)
        'R': path([(0, AIM_R), (6, (-0.46, -0.12, 1.05)), (12, (-0.44, -0.05, 0.97)),
                   (36, (-0.44, -0.06, 1.01)), (54, (-0.44, -0.05, 0.97)),
                   (60, (-0.54, -0.16, 1.18)), (66, AIM_R), (68, AIM_R)], PR, PRH),
        'L': path([(0, (0.39, -0.05, 1.03)), (6, (0.39, -0.05, 1.03)), (12, (0.40, 0.08, 0.83)),
                   (18, (0.50, -0.18, 1.48)), (24, (0.40, -0.06, 2.02)), (30, (0.40, -0.02, 1.98)),
                   (33, (0.36, -0.30, 1.50)), (36, (0.18, -0.44, 1.02)), (42, (0.18, -0.44, 1.02)),
                   (48, (0.30, -0.36, 0.95)), (54, (0.41, 0.06, 0.84)), (60, (0.43, 0.01, 1.05)),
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
