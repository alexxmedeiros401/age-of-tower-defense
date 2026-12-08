# Mara (Stone hero): Earth Shaman staff aimed cleanly upright/forward with aim mode.
# Keeps staff completely clear of chest on Ability Earthquake slam and adds resonant staff-thump + earth-cast on Attack.
import math
from mathutils import Vector as V

HERO = 'mara'
AXIS_R = V((0.155, -0.957, 0.246))
TW_MAX = 110
TW_RATE = 28
WRIST_MAX = 65
PSI_MAX = 30
PSI_RATE = 6

IDLE_R = V((-0.46, -0.16, 1.18))
IDLE_POLE_R = V((-0.84, 0.22, 1.10))
HOLD_R = V((-0.46, -0.18, 1.18))
HOLD_POLE_R = V((-0.84, 0.20, 1.10))
HIGH_R = V((-0.56, -0.10, 1.68))
HIGH_POLE_R = V((-0.94, 0.14, 1.44))
SLAM_R = V((-0.52, -0.32, 1.12))
SLAM_POLE_R = V((-0.90, 0.10, 1.16))

COMBAT_L = V((0.46, -0.38, 1.16))
COMBAT_POLE_L = V((0.84, -0.02, 1.16))

AIM_UP = V((0.0, -0.18, 0.98))
AIM_CAST = V((-0.08, -0.70, 0.71))
AIM_SLAM = V((-0.05, -0.52, 0.85))


def idle_r(f, n=120):
    a = 2 * math.pi * f / n
    return IDLE_R + V((0, 0.02 * math.sin(a), 0.005 * math.sin(2 * a))), IDLE_POLE_R


def combat_r(f, n=40):
    a = 2 * math.pi * f / n
    return HOLD_R + V((0.01 * math.sin(a), 0, 0.012 * math.sin(a))), HOLD_POLE_R


CLIPS = {
    'Idle': {
        'R': idle_r,
        'hand_R': [(0, AIM_UP, None), (120, AIM_UP, None)],
        'loop': True,
    },
    'Combat': {
        'R': combat_r,
        'hand_R': [(0, AIM_UP, None), (40, AIM_UP, None)],
        'loop': True,
    },
    'Attack': {   # Earth-shaman staff thump + left-hand spell surge (RELEASE 10)
        'R': [(0, HOLD_R, HOLD_POLE_R),
              (4, V((-0.50, -0.16, 1.40)), V((-0.88, 0.18, 1.24))),
              (8, V((-0.48, -0.24, 1.22)), V((-0.86, 0.14, 1.14))),
              (10, V((-0.46, -0.32, 1.06)), SLAM_POLE_R),
              (15, V((-0.46, -0.30, 1.08)), SLAM_POLE_R),
              (22, V((-0.46, -0.22, 1.16)), HOLD_POLE_R),
              (30, HOLD_R, HOLD_POLE_R)],
        'hand_R': [(0, AIM_UP, None), (4, AIM_UP, None), (10, AIM_CAST, None),
                   (15, AIM_CAST, None), (24, AIM_UP, None), (30, AIM_UP, None)],
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (5, V((0.42, -0.26, 1.00)), V((0.82, 0.10, 1.08))),
              (9, V((0.56, -0.44, 1.36)), V((0.90, -0.06, 1.26))),
              (12, V((0.66, -0.42, 1.56)), V((0.96, -0.06, 1.40))),
              (17, V((0.64, -0.40, 1.52)), V((0.94, -0.04, 1.38))),
              (24, V((0.54, -0.38, 1.30)), V((0.88, -0.02, 1.22))),
              (30, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Ability': {   # Earthquake: staff raised cleanly upright beside right head, slammed straight down clear of torso
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (6, V((-0.52, -0.12, 1.42)), V((-0.88, 0.18, 1.28))),
              (12, HIGH_R, HIGH_POLE_R),
              (18, HIGH_R, HIGH_POLE_R),
              (24, SLAM_R, SLAM_POLE_R),
              (38, SLAM_R + V((0, 0.02, -0.02)), SLAM_POLE_R),
              (48, V((-0.48, -0.18, 1.16)), IDLE_POLE_R),
              (54, IDLE_R, IDLE_POLE_R)],
        'hand_R': [(0, AIM_UP, None), (12, AIM_UP, None), (18, AIM_UP, None),
                   (24, AIM_SLAM, None), (38, AIM_SLAM, None), (54, AIM_UP, None)],
        'L': [(0, V((0.41, -0.09, 0.90)), V((0.82, 0.28, 1.10))),
              (6, V((0.52, -0.10, 1.32)), V((0.88, 0.20, 1.22))),
              (12, V((0.52, -0.12, 1.74)), V((0.92, 0.10, 1.56))),
              (18, V((0.52, -0.12, 1.76)), V((0.92, 0.10, 1.56))),
              (24, V((0.42, -0.36, 0.98)), V((0.80, 0.04, 1.10))),
              (38, V((0.40, -0.34, 0.96)), V((0.80, 0.04, 1.10))),
              (48, V((0.41, -0.18, 0.89)), V((0.82, 0.20, 1.10))),
              (54, V((0.41, -0.09, 0.90)), V((0.82, 0.28, 1.10)))],
        'hand_L': 'straight',
    },
    'Cheer': {   # staff thrust upright beside head, left fist pumps
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (6, HIGH_R, HIGH_POLE_R),
              (33, HIGH_R, HIGH_POLE_R),
              (40, IDLE_R, IDLE_POLE_R)],
        'hand_R': [(0, AIM_UP, None), (6, AIM_UP, None), (33, AIM_UP, None), (40, AIM_UP, None)],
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
