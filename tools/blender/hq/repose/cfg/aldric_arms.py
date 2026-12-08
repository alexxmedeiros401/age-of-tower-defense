# Sir Aldric (Medieval hero): longsword aimed cleanly with aim mode so Attack cleaves straight forward-diagonal
# clear of his heater shield instead of cutting sideways into his shield arm, and Ability STRIKE points dead-ahead.
import math
from mathutils import Vector as V

HERO = 'aldric'
AXIS_R = V((0.019, -0.997, 0.076))
TW_MAX = 110
TW_RATE = 28
WRIST_MAX = 65
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.340, 0.070, 1.380), L (+0.340, 0.070, 1.380), Lu=0.336, Lf=0.289 (tot=0.625)
GUARD_R = V((-0.56, -0.06, 1.56))
GUARD_POLE_R = V((-0.98, 0.10, 1.34))
HIGH_R = V((-0.58, -0.02, 1.96))
HIGH_POLE_R = V((-1.00, 0.14, 1.68))
POINT_R = V((-0.34, -0.54, 1.52))
POINT_POLE_R = V((-0.94, -0.14, 1.40))
IDLE_R = V((-0.40, -0.06, 0.94))
IDLE_POLE_R = V((-0.84, 0.22, 1.06))

SHIELD_COMBAT = V((0.32, -0.24, 1.18))
SHIELD_POLE = V((0.82, 0.08, 1.12))
SHIELD_HIGH = V((0.52, -0.16, 1.62))
SHIELD_HIGH_POLE = V((0.94, 0.08, 1.40))
SHIELD_IDLE = V((0.40, 0.04, 0.90))
SHIELD_IDLE_POLE = V((0.86, 0.24, 1.06))

AIM_GUARD = V((-0.12, -0.68, 0.72))
AIM_WINDUP = V((-0.18, -0.24, 0.95))
AIM_CUT_MID = V((0.0, -0.98, 0.18))
AIM_CUT_END = V((0.28, -0.90, -0.34))
AIM_UP = V((0.0, -0.08, 0.99))
AIM_POINT = V((0.0, -0.99, 0.08))
AIM_IDLE = V((0.0, -0.55, -0.83))


def guard_r(f, n=40):
    return GUARD_R + V((0, 0, 0.010 * math.sin(2 * math.pi * f / n))), GUARD_POLE_R


def combat_l(f, n=40):
    return SHIELD_COMBAT + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), SHIELD_POLE


def idle_l(f, n=120):
    return SHIELD_IDLE + V((0, 0.015 * math.sin(2 * math.pi * f / n), 0)), SHIELD_IDLE_POLE


CLIPS = {
    'Combat': {
        'R': guard_r,
        'hand_R': [(0, AIM_GUARD, None), (40, AIM_GUARD, None)],
        'L': combat_l,
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
        'loop': True,
    },
    'Attack': {   # knightly forward-diagonal cleave (CUT 7): high windup -> sweeping forward slash well clear of shield -> recover
        'R': [(0, GUARD_R, GUARD_POLE_R),
              (3, V((-0.62, 0.06, 1.72)), V((-1.00, 0.16, 1.44))),
              (6, V((-0.38, -0.54, 1.44)), POINT_POLE_R),
              (8, V((-0.16, -0.58, 1.24)), V((-0.84, -0.22, 1.24))),
              (11, V((-0.10, -0.52, 1.16)), V((-0.82, -0.20, 1.18))),
              (15, V((-0.46, -0.34, 1.34)), V((-0.92, -0.06, 1.26))),
              (18, V((-0.56, -0.14, 1.48)), GUARD_POLE_R),
              (21, GUARD_R, GUARD_POLE_R)],
        'hand_R': [(0, AIM_GUARD, None),
                   (3, AIM_WINDUP, None),
                   (6, AIM_CUT_MID, None),
                   (8, AIM_CUT_END, None),
                   (12, AIM_CUT_END, None),
                   (17, AIM_GUARD, None),
                   (21, AIM_GUARD, None)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (3, V((0.30, -0.30, 1.20)), SHIELD_POLE),
              (8, V((0.40, -0.16, 1.14)), SHIELD_POLE),
              (14, V((0.36, -0.20, 1.16)), SHIELD_POLE),
              (21, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
    },
    'Ability': {   # Holy Lance: GATHER 16 (sword straight skyward), STRIKE 30 (pointed dead forward)
        'R': [(0, GUARD_R, GUARD_POLE_R),
              (4, V((-0.60, -0.02, 1.74)), HIGH_POLE_R),
              (10, HIGH_R, HIGH_POLE_R),
              (24, HIGH_R, HIGH_POLE_R),
              (27, V((-0.50, -0.20, 1.84)), HIGH_POLE_R),
              (30, POINT_R, POINT_POLE_R),
              (39, POINT_R, POINT_POLE_R),
              (43, V((-0.44, -0.34, 1.56)), POINT_POLE_R),
              (47, V((-0.56, -0.12, 1.58)), GUARD_POLE_R),
              (50, GUARD_R, GUARD_POLE_R)],
        'hand_R': [(0, AIM_GUARD, None),
                   (10, AIM_UP, None),
                   (24, AIM_UP, None),
                   (30, AIM_POINT, None),
                   (39, AIM_POINT, None),
                   (47, AIM_GUARD, None),
                   (50, AIM_GUARD, None)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (12, V((0.34, -0.12, 1.08)), SHIELD_POLE),
              (30, V((0.34, -0.16, 1.10)), SHIELD_POLE),
              (42, V((0.32, -0.18, 1.14)), SHIELD_POLE),
              (50, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
    },
    'Cheer': {
        'R': [(0, GUARD_R, GUARD_POLE_R),
              (3, V((-0.59, -0.02, 1.78)), HIGH_POLE_R),
              (6, HIGH_R, HIGH_POLE_R),
              (14, HIGH_R + V((0, 0, -0.04)), HIGH_POLE_R),
              (24, HIGH_R, HIGH_POLE_R),
              (33, HIGH_R + V((0, 0, -0.03)), HIGH_POLE_R),
              (36, V((-0.59, -0.02, 1.78)), HIGH_POLE_R),
              (40, GUARD_R, GUARD_POLE_R)],
        'hand_R': [(0, AIM_GUARD, None), (6, AIM_UP, None), (33, AIM_UP, None), (40, AIM_GUARD, None)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (6, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (14, SHIELD_HIGH + V((0, 0, -0.04)), SHIELD_HIGH_POLE),
              (24, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (33, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (40, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 2.0,
    },
    'Idle': {
        'R': lambda f: (IDLE_R + V((0, 0.01 * math.sin(2 * math.pi * f / 120), 0)), IDLE_POLE_R),
        'hand_R': [(0, AIM_IDLE, None), (120, AIM_IDLE, None)],
        'L': idle_l,
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
        'loop': True,
    },
}
