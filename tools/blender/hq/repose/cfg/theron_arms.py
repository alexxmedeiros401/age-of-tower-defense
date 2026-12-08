# Theron (Classical hero): sun-staff aimed cleanly with aim mode so Attack projects a forward sun-beam cast (HIT 9)
# and Ability FLARE (34) aims straight forward clear of his neck/body instead of cutting horizontally across his chest.
import math
from mathutils import Vector as V

HERO = 'theron'
AXIS_R = V((0.109, -0.974, -0.197))
TW_MAX = 110
TW_RATE = 28
WRIST_MAX = 65
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.310, 0.060, 1.390), L (+0.310, 0.060, 1.390), Lu=0.323, Lf=0.284 (tot=0.608)
STANCE_R = V((-0.54, -0.16, 1.12))
STANCE_POLE_R = V((-0.94, 0.16, 1.16))
IDLE_R = V((-0.56, 0.04, 1.08))
IDLE_POLE_R = V((-0.95, 0.24, 1.15))
HIGH_R = V((-0.56, -0.06, 1.88))
HIGH_POLE_R = V((-1.00, 0.14, 1.64))
FLARE_R = V((-0.52, -0.44, 1.48))
FLARE_POLE_R = V((-0.96, 0.00, 1.38))

COMBAT_L = V((0.48, -0.22, 1.36))
COMBAT_POLE_L = V((0.88, 0.14, 1.24))

AIM_UP = V((0.0, -0.10, 0.99))
AIM_CAST = V((-0.20, -0.76, 0.62))
AIM_FLARE = V((-0.16, -0.94, 0.30))


def combat_r(f, n=40):
    return STANCE_R + V((0, 0, 0.010 * math.sin(2 * math.pi * f / n))), STANCE_POLE_R


def idle_r(f, n=120):
    return IDLE_R + V((0, 0.01 * math.sin(2 * math.pi * f / n), 0)), IDLE_POLE_R


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': [(0, AIM_UP, None), (40, AIM_UP, None)],
        'loop': True,
    },
    'Attack': {   # lift 0-5, forward sun-beam cast HIT 9, hold, settle
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (4, V((-0.58, -0.10, 1.38)), V((-0.96, 0.14, 1.28))),
              (9, V((-0.52, -0.44, 1.38)), V((-0.96, 0.00, 1.30))),
              (14, V((-0.52, -0.46, 1.36)), V((-0.96, 0.00, 1.28))),
              (22, V((-0.52, -0.30, 1.22)), STANCE_POLE_R),
              (32, STANCE_R, STANCE_POLE_R)],
        'hand_R': [(0, AIM_UP, None),
                   (4, V((0.0, -0.25, 0.97)), None),
                   (9, AIM_CAST, None),
                   (14, AIM_CAST, None),
                   (24, AIM_UP, None),
                   (32, AIM_UP, None)],
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (5, V((0.40, -0.16, 1.18)), V((0.84, 0.18, 1.12))),
              (10, V((0.46, -0.40, 1.46)), V((0.88, -0.02, 1.34))),
              (16, V((0.48, -0.42, 1.48)), V((0.88, -0.02, 1.34))),
              (25, V((0.49, -0.28, 1.40)), COMBAT_POLE_L),
              (32, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Ability': {   # Prophecy: staff raised skyward (VISION 20), then aimed straight FORWARD (FLARE 34) clear of torso
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (6, V((-0.56, -0.11, 1.36)), STANCE_POLE_R),
              (10, V((-0.54, -0.08, 1.64)), HIGH_POLE_R),
              (15, HIGH_R, HIGH_POLE_R),
              (27, HIGH_R, HIGH_POLE_R),
              (30, V((-0.50, -0.22, 1.72)), HIGH_POLE_R),
              (34, FLARE_R, FLARE_POLE_R),
              (44, FLARE_R + V((0, 0.01, -0.03)), FLARE_POLE_R),
              (50, V((-0.48, -0.32, 1.28)), STANCE_POLE_R),
              (58, STANCE_R, STANCE_POLE_R)],
        'hand_R': [(0, AIM_UP, None),
                   (15, AIM_UP, None),
                   (27, AIM_UP, None),
                   (34, AIM_FLARE, None),
                   (44, AIM_FLARE, None),
                   (52, AIM_UP, None),
                   (58, AIM_UP, None)],
    },
    'Cheer': {
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (4, STANCE_R + V((0, 0, 0.12)), STANCE_POLE_R),
              (8, STANCE_R, STANCE_POLE_R),
              (14, STANCE_R, STANCE_POLE_R),
              (18, V((-0.56, -0.12, 1.34)), STANCE_POLE_R),
              (21, V((-0.56, -0.08, 1.64)), HIGH_POLE_R),
              (25, HIGH_R, HIGH_POLE_R),
              (33, HIGH_R, HIGH_POLE_R),
              (36, V((-0.56, -0.08, 1.64)), HIGH_POLE_R),
              (40, STANCE_R, STANCE_POLE_R)],
        'hand_R': [(0, AIM_UP, None), (40, AIM_UP, None)],
    },
    'Idle': {
        'R': idle_r,
        'hand_R': [(0, AIM_UP, None), (120, AIM_UP, None)],
        'loop': True,
    },
}
