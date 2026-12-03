# Mara (Stone hero): staff held upright out at her right side with straight wrists + smooth forearm twist
# (eliminates the 62-110 deg twist flips from aim mode in Ability/Cheer) and smooth straight-wrist left-arm
# motions across Ability, Cheer, and Attack.
import math
from mathutils import Vector as V

HERO = 'mara'
TW_MAX = 85
PSI_MAX = 30
PSI_RATE = 6

IDLE_R = V((-0.46, -0.15, 1.18))
IDLE_POLE_R = V((-0.80, 0.24, 1.10))
HOLD_R = V((-0.46, -0.16, 1.18))
HOLD_POLE_R = V((-0.80, 0.22, 1.10))
HIGH_R = V((-0.56, -0.08, 1.68))
HIGH_POLE_R = V((-0.92, 0.18, 1.46))
SLAM_R = V((-0.46, -0.22, 1.14))
SLAM_POLE_R = V((-0.80, 0.16, 1.10))

COMBAT_L = V((0.48, -0.40, 1.14))
COMBAT_POLE_L = V((0.84, -0.04, 1.16))


def idle_r(f, n=120):
    a = 2 * math.pi * f / n
    return IDLE_R + V((0, 0.02 * math.sin(a), 0.005 * math.sin(2 * a))), IDLE_POLE_R


def combat_r(f, n=40):
    a = 2 * math.pi * f / n
    return HOLD_R + V((0.01 * math.sin(a), 0, 0.012 * math.sin(a))), HOLD_POLE_R


CLIPS = {
    'Idle': {
        'R': idle_r,
        'hand_R': 'straight',
        'twist_R': lambda f: 42.0,
        'loop': True,
    },
    'Combat': {
        'R': combat_r,
        'hand_R': 'straight',
        'twist_R': lambda f: 38.0,
        'loop': True,
    },
    'Attack': {   # left-hand spell fling (ATTACK_FRAME 10) while right hand steadies the upright staff
        'R': [(0, HOLD_R, HOLD_POLE_R),
              (6, V((-0.46, -0.18, 1.14)), HOLD_POLE_R),
              (12, V((-0.47, -0.14, 1.24)), HOLD_POLE_R),
              (20, V((-0.46, -0.15, 1.21)), HOLD_POLE_R),
              (30, HOLD_R, HOLD_POLE_R)],
        'hand_R': 'straight',
        'twist_R': lambda f: 38.0,
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (5, V((0.44, -0.32, 1.00)), V((0.82, 0.06, 1.08))),
              (8, V((0.58, -0.36, 1.32)), V((0.90, -0.04, 1.24))),
              (11, V((0.70, -0.30, 1.56)), V((0.96, -0.02, 1.40))),
              (16, V((0.70, -0.30, 1.56)), V((0.96, -0.02, 1.40))),
              (23, V((0.58, -0.36, 1.34)), V((0.88, -0.02, 1.24))),
              (30, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Ability': {   # Earthquake: staff raised high at her right side, then slammed down
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (6, V((-0.52, -0.12, 1.42)), V((-0.88, 0.20, 1.28))),
              (12, HIGH_R, HIGH_POLE_R),
              (18, HIGH_R, HIGH_POLE_R),
              (24, SLAM_R, SLAM_POLE_R),
              (38, SLAM_R + V((0, 0.02, -0.02)), SLAM_POLE_R),
              (48, V((-0.46, -0.16, 1.18)), IDLE_POLE_R),
              (54, IDLE_R, IDLE_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, 42.0), (6, 82.0), (12, 105.0), (18, 105.0), (24, 38.0), (38, 38.0), (54, 42.0)],
        'L': [(0, V((0.41, -0.09, 0.90)), V((0.82, 0.28, 1.10))),
              (6, V((0.52, -0.10, 1.32)), V((0.88, 0.20, 1.22))),
              (12, V((0.58, -0.12, 1.82)), V((0.92, 0.10, 1.56))),
              (18, V((0.58, -0.12, 1.84)), V((0.92, 0.10, 1.56))),
              (24, V((0.40, -0.34, 0.96)), V((0.78, 0.04, 1.10))),
              (38, V((0.39, -0.31, 0.93)), V((0.78, 0.04, 1.10))),
              (48, V((0.41, -0.18, 0.89)), V((0.82, 0.20, 1.10))),
              (54, V((0.41, -0.09, 0.90)), V((0.82, 0.28, 1.10)))],
        'hand_L': 'straight',
    },
    'Cheer': {   # staff thrust up beside her head, left fist pumps out to the side
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (6, HIGH_R, HIGH_POLE_R),
              (33, HIGH_R, HIGH_POLE_R),
              (40, IDLE_R, IDLE_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, 42.0), (6, 105.0), (33, 105.0), (40, 42.0)],
        'L': [(0, V((0.40, -0.12, 0.93)), V((0.82, 0.25, 1.10))),
              (6, V((0.58, -0.08, 1.84)), V((0.92, 0.10, 1.56))),
              (12, V((0.56, -0.12, 1.48)), V((0.92, 0.12, 1.32))),
              (21, V((0.56, -0.12, 1.48)), V((0.92, 0.12, 1.32))),
              (27, V((0.58, -0.08, 1.86)), V((0.92, 0.10, 1.56))),
              (33, V((0.54, -0.12, 1.44)), V((0.90, 0.12, 1.30))),
              (40, V((0.40, -0.12, 0.93)), V((0.82, 0.25, 1.10)))],
        'hand_L': 'straight',
    },
}
