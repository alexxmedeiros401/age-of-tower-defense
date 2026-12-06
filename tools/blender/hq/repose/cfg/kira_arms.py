# Kira (Bronze hero): khopesh arm and left balance arm re-authored with straight wrists + smooth forearm twist
# across all five clips. Eliminates Attack.R's 164 deg wrist bend and 163 deg forearm snap, Cheer's 101-106 deg
# snaps, Idle's 92 deg wrist pinch, and the 141-154 deg left-elbow collapses in Combat/Attack/Ability/Cheer.
import math
from mathutils import Vector as V

HERO = 'kira'
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulder.R ~ (-0.295, 0.06, 1.36), Lu=0.315, Lf=0.276 (tot=0.591)
IDLE_R = V((-0.44, -0.18, 1.24))
IDLE_POLE_R = V((-0.82, 0.06, 1.00))
COMBAT_R = V((-0.42, -0.34, 1.34))
COMBAT_POLE_R = V((-0.84, -0.04, 1.16))
UP_R = V((-0.54, -0.08, 1.80))
UP_POLE_R = V((-0.90, 0.10, 1.52))

COMBAT_L = V((0.46, -0.26, 1.24))
COMBAT_POLE_L = V((0.86, 0.10, 1.06))
IDLE_L = V((0.36, -0.02, 1.00))
IDLE_POLE_L = V((0.80, 0.20, 1.06))


def idle_r(f, n=120):
    a = 2 * math.pi * f / n
    return IDLE_R + V((0, 0.006 * math.sin(a), 0.01 * math.sin(a))), IDLE_POLE_R


def combat_r(f, n=40):
    a = 2 * math.pi * f / n
    return COMBAT_R + V((0, 0, 0.01 * math.sin(a))), COMBAT_POLE_R


def combat_l(f, n=40):
    a = 2 * math.pi * f / n
    return COMBAT_L + V((0, 0, 0.008 * math.sin(a))), COMBAT_POLE_L


CLIPS = {
    'Idle': {
        'R': idle_r,
        'hand_R': 'straight',
        'twist_R': lambda f: 50.0,
        'loop': True,
    },
    'Combat': {
        'R': combat_r,
        'hand_R': 'straight',
        'twist_R': lambda f: 58.0,
        'L': combat_l,
        'hand_L': 'straight',
        'loop': True,
    },
    'Attack': {   # khopesh spin slash (ATTACK_FRAME 11): smooth wide arc outside torso, zero forearm whip
        'R': [(0, COMBAT_R, COMBAT_POLE_R),
              (3, V((-0.56, -0.16, 1.32)), V((-0.90, 0.10, 1.20))),
              (6, V((-0.62, -0.18, 1.28)), V((-0.94, 0.06, 1.20))),
              (9, V((-0.48, -0.44, 1.28)), V((-0.88, -0.12, 1.20))),
              (12, V((-0.24, -0.50, 1.32)), V((-0.78, -0.22, 1.20))),
              (16, V((-0.34, -0.42, 1.34)), V((-0.82, -0.14, 1.18))),
              (21, COMBAT_R, COMBAT_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, 58.0), (3, 62.0), (6, 64.0), (9, 64.0), (12, 62.0), (21, 58.0)],
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (5, V((0.56, -0.12, 1.24)), V((0.92, 0.18, 1.08))),
              (12, V((0.56, -0.14, 1.24)), V((0.92, 0.16, 1.08))),
              (21, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Ability': {   # Solar Flare: khopesh raised high beside her right head, left arm out for balance
        'R': [(0, COMBAT_R, COMBAT_POLE_R),
              (8, V((-0.46, -0.26, 1.28)), V((-0.84, 0.02, 1.14))),
              (12, V((-0.52, -0.20, 1.48)), V((-0.88, 0.06, 1.28))),
              (18, UP_R, UP_POLE_R),
              (36, UP_R, UP_POLE_R),
              (44, V((-0.52, -0.20, 1.56)), V((-0.88, 0.02, 1.32))),
              (54, COMBAT_R, COMBAT_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, 58.0), (12, 65.0), (18, 72.0), (36, 72.0), (54, 58.0)],
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (9, V((0.36, -0.24, 1.16)), V((0.80, 0.04, 1.10))),
              (18, V((0.62, -0.10, 1.44)), V((0.96, 0.10, 1.32))),
              (36, V((0.62, -0.10, 1.44)), V((0.96, 0.10, 1.32))),
              (46, V((0.54, 0.04, 1.34)), V((0.92, 0.20, 1.24))),
              (54, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Cheer': {   # khopesh raised beside her right head, left fist pumps out cleanly
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (3, V((-0.54, -0.16, 1.52)), V((-0.90, 0.04, 1.26))),
              (6, UP_R, UP_POLE_R),
              (14, UP_R + V((0, 0, -0.06)), UP_POLE_R),
              (22, UP_R, UP_POLE_R),
              (33, UP_R, UP_POLE_R),
              (37, V((-0.54, -0.16, 1.52)), V((-0.90, 0.04, 1.26))),
              (40, IDLE_R, IDLE_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, 50.0), (6, 72.0), (33, 72.0), (40, 50.0)],
        'L': [(0, IDLE_L, IDLE_POLE_L),
              (6, V((0.56, -0.10, 1.82)), V((0.92, 0.10, 1.52))),
              (14, V((0.54, -0.12, 1.46)), V((0.90, 0.12, 1.30))),
              (24, V((0.56, -0.10, 1.82)), V((0.92, 0.10, 1.52))),
              (32, V((0.52, -0.10, 1.46)), V((0.90, 0.12, 1.30))),
              (40, IDLE_L, IDLE_POLE_L)],
        'hand_L': 'straight',
    },
}
