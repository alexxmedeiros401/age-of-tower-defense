# Kael (Iron hero): javelin aimed cleanly forward with aim mode; wide shoulder-clearing arcs keep forearm clear of face/cloak.
import math
from mathutils import Vector as V

HERO = 'kael'
AXIS_R = V((0.0, -0.985, 0.174))
TW_MAX = 110
TW_RATE = 28
WRIST_MAX = 65
PSI_MAX = 30
PSI_RATE = 6

# Shoulder.R ~ (-0.34, 0.07, 1.38), Lu=0.336, Lf=0.289 (tot=0.625)
POISE_R = V((-0.62, -0.02, 1.58))
POISE_POLE_R = V((-0.98, 0.04, 1.20))
CASE_R = V((-0.68, 0.22, 1.64))
CASE_POLE_R = V((-1.02, 0.16, 1.46))
HIGH_R = V((-0.58, -0.10, 1.88))
HIGH_POLE_R = V((-0.98, -0.04, 1.44))
IDLE_R = V((-0.50, -0.10, 1.04))
IDLE_POLE_R = V((-0.88, 0.22, 1.08))

COMBAT_L = V((0.58, -0.26, 1.42))
COMBAT_POLE_L = V((0.96, 0.06, 1.24))
IDLE_L = V((0.40, -0.04, 1.00))
IDLE_POLE_L = V((0.84, 0.22, 1.06))

AIM_FWD = V((0.0, -0.97, 0.22))
AIM_LAUNCH = V((0.0, -0.99, 0.14))
AIM_SKY = V((0.0, -0.66, 0.75))
AIM_UP = V((0.0, -0.14, 0.99))


def combat_r(f, n=40):
    return POISE_R + V((0, 0, 0.010 * math.sin(2 * math.pi * f / n))), POISE_POLE_R


def combat_l(f, n=40):
    return COMBAT_L + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), COMBAT_POLE_L


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': [(0, AIM_FWD, None), (40, AIM_FWD, None)],
        'L': combat_l,
        'hand_L': 'straight',
        'loop': True,
    },
    'Attack': {   # RELEASE 3 (javelin scale -> 0), FRESH 14 (at quiver)
        'R': [(0, POISE_R, POISE_POLE_R),
              (3, V((-0.52, -0.46, 1.72)), V((-0.96, -0.06, 1.40))),
              (6, V((-0.52, -0.44, 1.32)), V((-0.94, -0.02, 1.24))),
              (9, V((-0.60, -0.22, 1.26)), V((-0.96, 0.08, 1.22))),
              (12, V((-0.68, 0.04, 1.48)), V((-1.02, 0.14, 1.38))),
              (15, CASE_R + V((0, -0.03, -0.04)), CASE_POLE_R),
              (18, CASE_R, CASE_POLE_R),
              (21, V((-0.66, 0.10, 1.62)), V((-1.00, 0.06, 1.32))),
              (24, POISE_R, POISE_POLE_R)],
        'hand_R': [(0, AIM_FWD, None),
                   (3, AIM_LAUNCH, None),
                   (7, V((0.0, -0.82, -0.57)), None),
                   (14, AIM_UP, None),
                   (18, AIM_SKY, None),
                   (24, AIM_FWD, None)],
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (4, V((0.44, -0.26, 1.24)), V((0.88, 0.08, 1.16))),
              (9, V((0.46, -0.16, 1.16)), V((0.88, 0.16, 1.12))),
              (16, V((0.50, -0.24, 1.32)), V((0.92, 0.08, 1.20))),
              (24, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Ability': {   # Javelin Storm: wide skyward hurl at frame 15 (clears cheek/cloak completely!), fresh at 42-48
        'R': [(0, POISE_R, POISE_POLE_R),
              (6, V((-0.62, -0.06, 1.56)), POISE_POLE_R),
              (11, V((-0.64, 0.04, 1.62)), V((-1.00, 0.04, 1.32))),
              (15, HIGH_R, HIGH_POLE_R),
              (19, V((-0.58, -0.34, 1.66)), HIGH_POLE_R),
              (24, V((-0.56, -0.36, 1.32)), V((-0.94, 0.00, 1.24))),
              (30, V((-0.56, -0.34, 1.22)), V((-0.92, 0.02, 1.20))),
              (36, V((-0.62, -0.16, 1.30)), V((-0.96, 0.06, 1.24))),
              (39, V((-0.68, 0.06, 1.50)), V((-1.02, 0.14, 1.38))),
              (42, CASE_R + V((0, -0.04, -0.04)), CASE_POLE_R),
              (45, CASE_R, CASE_POLE_R),
              (48, CASE_R + V((-0.02, -0.04, 0.00)), CASE_POLE_R),
              (51, V((-0.66, 0.10, 1.62)), V((-1.00, 0.06, 1.32))),
              (54, POISE_R, POISE_POLE_R)],
        'hand_R': [(0, AIM_FWD, None),
                   (11, AIM_SKY, None),
                   (15, AIM_SKY, None),
                   (24, AIM_FWD, None),
                   (42, AIM_UP, None),
                   (48, AIM_SKY, None),
                   (54, AIM_FWD, None)],
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (9, V((0.58, -0.14, 1.66)), V((0.96, 0.10, 1.40))),
              (18, V((0.52, -0.22, 1.34)), V((0.92, 0.10, 1.22))),
              (27, V((0.56, -0.16, 1.74)), V((0.96, 0.08, 1.46))),
              (36, V((0.60, -0.24, 1.42)), COMBAT_POLE_L),
              (45, V((0.48, -0.24, 1.34)), V((0.90, 0.08, 1.20))),
              (54, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Cheer': {
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (3, V((-0.60, -0.12, 1.46)), V((-0.94, 0.06, 1.20))),
              (6, HIGH_R, HIGH_POLE_R),
              (14, HIGH_R + V((0, 0, -0.06)), HIGH_POLE_R),
              (22, HIGH_R, HIGH_POLE_R),
              (32, HIGH_R, HIGH_POLE_R),
              (36, V((-0.60, -0.12, 1.46)), V((-0.94, 0.06, 1.20))),
              (40, IDLE_R, IDLE_POLE_R)],
        'hand_R': [(0, AIM_UP, None), (6, AIM_UP, None), (32, AIM_UP, None), (40, AIM_UP, None)],
        'L': [(0, IDLE_L, IDLE_POLE_L),
              (6, V((0.58, -0.10, 1.84)), V((0.96, 0.10, 1.54))),
              (14, V((0.54, -0.12, 1.50)), V((0.92, 0.12, 1.32))),
              (24, V((0.58, -0.10, 1.84)), V((0.96, 0.10, 1.54))),
              (32, V((0.54, -0.12, 1.50)), V((0.92, 0.12, 1.32))),
              (40, IDLE_L, IDLE_POLE_L)],
        'hand_L': 'straight',
    },
    'Idle': {
        'R': lambda f: (IDLE_R + V((0, 0.01 * math.sin(2 * math.pi * f / 120), 0)), IDLE_POLE_R),
        'hand_R': [(0, AIM_UP, None), (120, AIM_UP, None)],
        'loop': True,
    },
}
