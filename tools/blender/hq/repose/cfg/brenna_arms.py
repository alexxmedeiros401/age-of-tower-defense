# Brenna (Iron hero): overhand spear (R) and round shield (L) re-authored with straight wrists + smooth twist.
# Eliminates 'world' mode's 109-176 deg right-wrist twist/bend and the 151-153 deg left-elbow collapses and
# 94-114 deg left-wrist bends/snaps in Ability, Cheer, and Idle.
import math
from mathutils import Vector as V

HERO = 'brenna'
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulder.R ~ (-0.295, 0.06, 1.36), Lu=0.315, Lf=0.276 (tot=0.591)
COMBAT_R = V((-0.56, 0.02, 1.54))
COMBAT_POLE_R = V((-0.88, -0.08, 1.12))
THRUST_R = V((-0.40, -0.46, 1.44))
THRUST_POLE_R = V((-0.88, -0.04, 1.38))
BEAT_R = V((-0.36, -0.42, 1.20))
BEAT_POLE_R = V((-0.84, -0.04, 1.24))
RAISE_R = V((-0.52, -0.14, 1.66))
RAISE_POLE_R = V((-0.90, -0.06, 1.30))
HIGH_R = V((-0.54, -0.12, 1.80))
HIGH_POLE_R = V((-0.90, -0.08, 1.42))

# Left arm (round shield)
SHIELD_COMBAT = V((0.36, -0.26, 1.14))
SHIELD_POLE = V((0.78, 0.06, 1.08))
SHIELD_HIGH = V((0.50, -0.14, 1.58))
SHIELD_HIGH_POLE = V((0.90, 0.08, 1.36))
SHIELD_IDLE = V((0.38, -0.18, 1.04))
SHIELD_IDLE_POLE = V((0.80, 0.24, 1.06))


def combat_r(f, n=40):
    return COMBAT_R + V((0, 0, 0.012 * math.sin(2 * math.pi * f / n))), COMBAT_POLE_R


def combat_l(f, n=40):
    return SHIELD_COMBAT + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), SHIELD_POLE


def idle_l(f, n=120):
    return SHIELD_IDLE + V((0, 0.01 * math.sin(2 * math.pi * f / n), 0)), SHIELD_IDLE_POLE


CLIPS = {
    'Idle': {
        'L': idle_l,
        'hand_L': 'straight',
        'twist_L': lambda f: 15.0,
        'loop': True,
    },
    'Combat': {
        'R': combat_r,
        'hand_R': 'straight',
        'twist_R': lambda f: -72.0,
        'L': combat_l,
        'hand_L': 'straight',
        'twist_L': lambda f: 15.0,
        'loop': True,
    },
    'Attack': {   # overhand spear thrust at frame 6 (ATTACK_FRAME 7)
        'R': [(0, COMBAT_R, COMBAT_POLE_R),
              (2, V((-0.58, 0.08, 1.56)), V((-0.90, -0.04, 1.16))),
              (4, V((-0.50, -0.22, 1.50)), V((-0.90, -0.06, 1.28))),
              (6, THRUST_R, THRUST_POLE_R),
              (9, THRUST_R + V((0, -0.02, -0.01)), THRUST_POLE_R),
              (13, V((-0.46, -0.34, 1.48)), V((-0.88, -0.06, 1.30))),
              (17, V((-0.52, -0.14, 1.52)), COMBAT_POLE_R),
              (21, COMBAT_R, COMBAT_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, -72.0), (2, -72.0), (6, -62.0), (9, -62.0), (21, -72.0)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (6, V((0.40, -0.18, 1.12)), SHIELD_POLE),
              (12, V((0.38, -0.22, 1.13)), SHIELD_POLE),
              (21, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'straight',
        'twist_L': lambda f: 15.0,
    },
    'Ability': {   # War Cry: CLASH 11 & 19 on shield, ROAR 26-39 with spear & shield raised
        'R': [(0, COMBAT_R, COMBAT_POLE_R),
              (4, V((-0.52, -0.10, 1.58)), RAISE_POLE_R),
              (7, RAISE_R, RAISE_POLE_R),
              (11, BEAT_R, BEAT_POLE_R),
              (15, RAISE_R, RAISE_POLE_R),
              (19, BEAT_R, BEAT_POLE_R),
              (23, V((-0.50, -0.24, 1.56)), RAISE_POLE_R),
              (26, HIGH_R, HIGH_POLE_R),
              (39, HIGH_R, HIGH_POLE_R),
              (44, V((-0.54, -0.06, 1.66)), RAISE_POLE_R),
              (48, COMBAT_R, COMBAT_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, -72.0), (7, -55.0), (11, -35.0), (15, -55.0), (19, -35.0),
                    (26, -65.0), (39, -65.0), (48, -72.0)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (11, V((0.34, -0.32, 1.18)), SHIELD_POLE),
              (19, V((0.34, -0.32, 1.18)), SHIELD_POLE),
              (26, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (39, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (44, V((0.44, -0.20, 1.36)), SHIELD_POLE),
              (48, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'straight',
        'twist_L': [(0, 15.0), (26, 25.0), (39, 25.0), (48, 15.0)],
    },
    'Cheer': {   # spear & shield hoisted up from Combat pose
        'R': [(0, COMBAT_R, COMBAT_POLE_R),
              (3, V((-0.56, -0.08, 1.70)), HIGH_POLE_R),
              (6, HIGH_R, HIGH_POLE_R),
              (14, HIGH_R + V((0, 0, -0.06)), HIGH_POLE_R),
              (22, HIGH_R, HIGH_POLE_R),
              (33, HIGH_R, HIGH_POLE_R),
              (37, V((-0.56, -0.08, 1.70)), HIGH_POLE_R),
              (40, COMBAT_R, COMBAT_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, -72.0), (6, -65.0), (33, -65.0), (40, -72.0)],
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
