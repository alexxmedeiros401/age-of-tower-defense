# Kira (Bronze hero): khopesh blade aimed cleanly forward with aim mode across all five clips.
# Fixes backwards-pointing khopesh from straight-wrist pass; sweeping wide slash on Attack (HIT 11) and skyward Solar Flare.
import math
from mathutils import Vector as V

HERO = 'kira'
AXIS_R = V((0.152, -0.935, 0.320))
TW_MAX = 110
TW_RATE = 28
WRIST_MAX = 65
PSI_MAX = 30
PSI_RATE = 6

# Shoulder.R ~ (-0.295, 0.06, 1.36), Lu=0.315, Lf=0.276 (tot=0.591)
IDLE_R = V((-0.44, -0.18, 1.22))
IDLE_POLE_R = V((-0.84, 0.10, 1.04))
COMBAT_R = V((-0.44, -0.32, 1.32))
COMBAT_POLE_R = V((-0.86, 0.02, 1.16))
UP_R = V((-0.52, -0.24, 1.72))
UP_POLE_R = V((-0.92, 0.02, 1.46))

COMBAT_L = V((0.46, -0.28, 1.24))
COMBAT_POLE_L = V((0.86, 0.10, 1.08))
IDLE_L = V((0.36, -0.02, 1.00))
IDLE_POLE_L = V((0.80, 0.20, 1.06))

AIM_IDLE = V((-0.22, -0.92, 0.30))
AIM_COMBAT = V((-0.18, -0.86, 0.48))
AIM_UP = V((-0.08, -0.58, 0.81))


def idle_r(f, n=120):
    a = 2 * math.pi * f / n
    return IDLE_R + V((0, 0.008 * math.sin(a), 0.01 * math.sin(a))), IDLE_POLE_R


def combat_r(f, n=40):
    a = 2 * math.pi * f / n
    return COMBAT_R + V((0, 0, 0.01 * math.sin(a))), COMBAT_POLE_R


def combat_l(f, n=40):
    a = 2 * math.pi * f / n
    return COMBAT_L + V((0, 0, 0.008 * math.sin(a))), COMBAT_POLE_L


CLIPS = {
    'Idle': {
        'R': idle_r,
        'hand_R': [(0, AIM_IDLE, None), (120, AIM_IDLE, None)],
        'loop': True,
    },
    'Combat': {
        'R': combat_r,
        'hand_R': [(0, AIM_COMBAT, None), (40, AIM_COMBAT, None)],
        'L': combat_l,
        'hand_L': 'straight',
        'loop': True,
    },
    'Attack': {   # khopesh spin slash (HIT 11): crisp coil back -> explosive wide forward arc -> smooth recover
        'R': [(0, COMBAT_R, COMBAT_POLE_R),
              (3, V((-0.58, -0.08, 1.38)), V((-0.92, 0.14, 1.24))),
              (6, V((-0.64, -0.02, 1.36)), V((-0.94, 0.18, 1.22))),
              (9, V((-0.48, -0.48, 1.32)), V((-0.88, -0.12, 1.22))),
              (11, V((-0.22, -0.48, 1.28)), V((-0.78, -0.22, 1.18))),
              (14, V((-0.08, -0.42, 1.24)), V((-0.70, -0.28, 1.16))),
              (17, V((-0.30, -0.44, 1.32)), V((-0.82, -0.14, 1.18))),
              (21, COMBAT_R, COMBAT_POLE_R)],
        'hand_R': [(0, AIM_COMBAT, None),
                   (4, V((-0.78, -0.50, 0.36)), None),
                   (6, V((-0.88, -0.35, 0.32)), None),
                   (9, V((-0.42, -0.90, 0.08)), None),
                   (11, V((0.15, -0.98, -0.04)), None),
                   (14, V((0.68, -0.72, -0.14)), None),
                   (18, V((0.05, -0.92, 0.38)), None),
                   (21, AIM_COMBAT, None)],
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (6, V((0.56, -0.10, 1.26)), V((0.92, 0.18, 1.10))),
              (11, V((0.54, -0.24, 1.22)), V((0.92, 0.10, 1.08))),
              (16, V((0.50, -0.26, 1.24)), V((0.90, 0.10, 1.08))),
              (21, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Ability': {   # Solar Flare (FLARE 18): khopesh raised straight skyward beside her right head
        'R': [(0, COMBAT_R, COMBAT_POLE_R),
              (8, V((-0.48, -0.24, 1.30)), V((-0.86, 0.04, 1.16))),
              (13, V((-0.54, -0.18, 1.56)), V((-0.90, 0.06, 1.32))),
              (18, UP_R, UP_POLE_R),
              (36, UP_R, UP_POLE_R),
              (44, V((-0.52, -0.20, 1.56)), V((-0.88, 0.04, 1.32))),
              (54, COMBAT_R, COMBAT_POLE_R)],
        'hand_R': [(0, AIM_COMBAT, None),
                   (8, V((-0.15, -0.85, 0.50)), None),
                   (14, V((0.0, -0.35, 0.94)), None),
                   (18, AIM_UP, None),
                   (36, AIM_UP, None),
                   (46, V((-0.10, -0.60, 0.79)), None),
                   (54, AIM_COMBAT, None)],
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (9, V((0.36, -0.24, 1.16)), V((0.80, 0.04, 1.10))),
              (18, V((0.62, -0.10, 1.44)), V((0.96, 0.10, 1.32))),
              (36, V((0.62, -0.10, 1.44)), V((0.96, 0.10, 1.32))),
              (46, V((0.54, 0.04, 1.34)), V((0.92, 0.20, 1.24))),
              (54, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Cheer': {   # khopesh raised skyward beside her right head, left fist pumps
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (3, V((-0.54, -0.16, 1.52)), V((-0.90, 0.04, 1.26))),
              (6, UP_R, UP_POLE_R),
              (14, UP_R + V((0, 0, -0.06)), UP_POLE_R),
              (22, UP_R, UP_POLE_R),
              (33, UP_R, UP_POLE_R),
              (37, V((-0.54, -0.16, 1.52)), V((-0.90, 0.04, 1.26))),
              (40, IDLE_R, IDLE_POLE_R)],
        'hand_R': [(0, AIM_IDLE, None), (6, AIM_UP, None), (33, AIM_UP, None), (40, AIM_IDLE, None)],
        'L': [(0, IDLE_L, IDLE_POLE_L),
              (6, V((0.56, -0.10, 1.82)), V((0.92, 0.10, 1.52))),
              (14, V((0.54, -0.12, 1.46)), V((0.90, 0.12, 1.30))),
              (24, V((0.56, -0.10, 1.82)), V((0.92, 0.10, 1.52))),
              (32, V((0.52, -0.10, 1.46)), V((0.90, 0.12, 1.30))),
              (40, IDLE_L, IDLE_POLE_L)],
        'hand_L': 'straight',
    },
}
