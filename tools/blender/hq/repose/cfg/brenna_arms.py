# Brenna (Iron hero): overhand spear (R) aimed cleanly forward with aim mode + round shield (L).
# Fixes backwards-pointing spear from straight-wrist pass while preserving smooth twist and zero elbow collapses.
import math
from mathutils import Vector as V

HERO = 'brenna'
AXIS_R = V((-0.018, -0.996, 0.082))
TW_MAX = 110
TW_RATE = 28
WRIST_MAX = 65
PSI_MAX = 30
PSI_RATE = 6

# Shoulder.R ~ (-0.295, 0.06, 1.36), Lu=0.315, Lf=0.276 (tot=0.591)
COMBAT_R = V((-0.52, -0.04, 1.54))
COMBAT_POLE_R = V((-0.90, 0.08, 1.18))
THRUST_R = V((-0.30, -0.49, 1.42))
THRUST_POLE_R = V((-0.86, -0.10, 1.36))
BEAT_R = V((-0.26, -0.48, 1.24))
BEAT_POLE_R = V((-0.84, -0.06, 1.24))
RAISE_R = V((-0.54, -0.12, 1.66))
RAISE_POLE_R = V((-0.92, 0.04, 1.32))
HIGH_R = V((-0.54, -0.10, 1.82))
HIGH_POLE_R = V((-0.92, 0.06, 1.44))
IDLE_R = V((-0.44, -0.16, 1.16))
IDLE_POLE_R = V((-0.84, 0.16, 1.10))

SHIELD_COMBAT = V((0.36, -0.28, 1.16))
SHIELD_POLE = V((0.78, 0.06, 1.10))
SHIELD_HIGH = V((0.50, -0.14, 1.58))
SHIELD_HIGH_POLE = V((0.90, 0.08, 1.36))
SHIELD_IDLE = V((0.38, -0.18, 1.04))
SHIELD_IDLE_POLE = V((0.80, 0.24, 1.06))

AIM_FWD = V((0.04, -0.98, -0.16))
AIM_THRUST = V((0.0, -0.99, -0.12))
AIM_UP = V((0.0, -0.15, 0.99))
AIM_CLASH = V((0.42, -0.82, -0.38))


def combat_r(f, n=40):
    return COMBAT_R + V((0, 0, 0.012 * math.sin(2 * math.pi * f / n))), COMBAT_POLE_R


def combat_l(f, n=40):
    return SHIELD_COMBAT + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), SHIELD_POLE


def idle_l(f, n=120):
    return SHIELD_IDLE + V((0, 0.01 * math.sin(2 * math.pi * f / n), 0)), SHIELD_IDLE_POLE


CLIPS = {
    'Idle': {
        'R': lambda f: (IDLE_R + V((0, 0.008 * math.sin(2 * math.pi * f / 120), 0)), IDLE_POLE_R),
        'hand_R': [(0, V((0.05, -0.25, 0.97)), None), (120, V((0.05, -0.25, 0.97)), None)],
        'L': idle_l,
        'hand_L': 'straight',
        'twist_L': lambda f: 15.0,
        'loop': True,
    },
    'Combat': {
        'R': combat_r,
        'hand_R': [(0, AIM_FWD, None), (40, AIM_FWD, None)],
        'L': combat_l,
        'hand_L': 'straight',
        'twist_L': lambda f: 15.0,
        'loop': True,
    },
    'Attack': {   # overhand spear thrust at frame 6 (THRUST = 6): anticipation -> crisp forward lunge -> recover
        'R': [(0, COMBAT_R, COMBAT_POLE_R),
              (2, V((-0.58, 0.14, 1.56)), V((-0.92, 0.12, 1.24))),
              (4, V((-0.44, -0.26, 1.50)), V((-0.90, -0.04, 1.32))),
              (6, THRUST_R, THRUST_POLE_R),
              (9, THRUST_R + V((0.02, -0.02, -0.02)), THRUST_POLE_R),
              (13, V((-0.38, -0.36, 1.48)), V((-0.88, -0.04, 1.30))),
              (17, V((-0.48, -0.16, 1.52)), COMBAT_POLE_R),
              (21, COMBAT_R, COMBAT_POLE_R)],
        'hand_R': [(0, AIM_FWD, None),
                   (2, V((0.06, -0.98, -0.10)), None),
                   (6, AIM_THRUST, None),
                   (9, AIM_THRUST, None),
                   (15, AIM_FWD, None),
                   (21, AIM_FWD, None)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (2, V((0.32, -0.34, 1.18)), SHIELD_POLE),
              (6, V((0.44, -0.16, 1.14)), SHIELD_POLE),
              (12, V((0.40, -0.22, 1.15)), SHIELD_POLE),
              (21, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'straight',
        'twist_L': lambda f: 15.0,
    },
    'Ability': {   # War Cry: CLASH 11 & 19 on shield, ROAR 26-39 with spear & shield raised skyward
        'R': [(0, COMBAT_R, COMBAT_POLE_R),
              (4, V((-0.52, -0.10, 1.58)), RAISE_POLE_R),
              (7, RAISE_R, RAISE_POLE_R),
              (11, BEAT_R, BEAT_POLE_R),
              (15, RAISE_R, RAISE_POLE_R),
              (19, BEAT_R, BEAT_POLE_R),
              (23, V((-0.50, -0.22, 1.62)), RAISE_POLE_R),
              (26, HIGH_R, HIGH_POLE_R),
              (39, HIGH_R, HIGH_POLE_R),
              (44, V((-0.54, -0.08, 1.66)), RAISE_POLE_R),
              (48, COMBAT_R, COMBAT_POLE_R)],
        'hand_R': [(0, AIM_FWD, None),
                   (7, V((0.20, -0.86, 0.46)), None),
                   (11, AIM_CLASH, None),
                   (15, V((0.20, -0.86, 0.46)), None),
                   (19, AIM_CLASH, None),
                   (26, AIM_UP, None),
                   (39, AIM_UP, None),
                   (48, AIM_FWD, None)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (11, V((0.30, -0.36, 1.18)), SHIELD_POLE),
              (19, V((0.30, -0.36, 1.18)), SHIELD_POLE),
              (26, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (39, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (44, V((0.44, -0.20, 1.36)), SHIELD_POLE),
              (48, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'straight',
        'twist_L': [(0, 15.0), (26, 25.0), (39, 25.0), (48, 15.0)],
    },
    'Cheer': {   # spear & shield hoisted cleanly skyward
        'R': [(0, COMBAT_R, COMBAT_POLE_R),
              (3, V((-0.56, -0.08, 1.70)), HIGH_POLE_R),
              (6, HIGH_R, HIGH_POLE_R),
              (14, HIGH_R + V((0, 0, -0.06)), HIGH_POLE_R),
              (22, HIGH_R, HIGH_POLE_R),
              (33, HIGH_R, HIGH_POLE_R),
              (37, V((-0.56, -0.08, 1.70)), HIGH_POLE_R),
              (40, COMBAT_R, COMBAT_POLE_R)],
        'hand_R': [(0, AIM_FWD, None), (6, AIM_UP, None), (33, AIM_UP, None), (40, AIM_FWD, None)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (6, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (14, SHIELD_HIGH + V((0, 0, -0.05)), SHIELD_HIGH_POLE),
              (24, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (33, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (40, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'straight',
        'twist_L': [(0, 15.0), (6, 25.0), (33, 25.0), (40, 15.0)],
    },
}
