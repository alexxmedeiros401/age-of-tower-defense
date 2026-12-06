# Kael (Iron hero): javelin arm (R) and left balance arm (L) re-authored with straight wrists + smooth forearm twist
# and wide shoulder-clearing arcs (d >= 0.34 m). Eliminates all 140-152 deg elbow collapses into his cloak and all
# 95-156 deg single-frame wrist/forearm snaps across Combat, Attack, Ability, Cheer, and Idle.
import math
from mathutils import Vector as V

HERO = 'kael'
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulder.R ~ (-0.34, 0.07, 1.38), Lu=0.336, Lf=0.289 (tot=0.625)
POISE_R = V((-0.62, -0.02, 1.58))
POISE_POLE_R = V((-0.96, -0.10, 1.14))
CASE_R = V((-0.66, 0.22, 1.64))
CASE_POLE_R = V((-1.00, 0.14, 1.46))
HIGH_R = V((-0.56, -0.08, 1.86))
HIGH_POLE_R = V((-0.94, -0.08, 1.40))
IDLE_R = V((-0.50, -0.10, 1.02))
IDLE_POLE_R = V((-0.86, 0.22, 1.06))
SIGHT_R = V((-0.60, 0.00, 1.56))
SIGHT_POLE_R = V((-0.96, -0.06, 1.14))

COMBAT_L = V((0.60, -0.22, 1.42))
COMBAT_POLE_L = V((0.96, 0.06, 1.24))
IDLE_L = V((0.40, -0.04, 1.00))
IDLE_POLE_L = V((0.84, 0.22, 1.06))


def combat_r(f, n=40):
    return POISE_R + V((0, 0, 0.010 * math.sin(2 * math.pi * f / n))), POISE_POLE_R


def combat_l(f, n=40):
    return COMBAT_L + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), COMBAT_POLE_L


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': 'straight',
        'twist_R': lambda f: -55.0,
        'L': combat_l,
        'hand_L': 'straight',
        'loop': True,
    },
    'Attack': {   # RELEASE 3 (javelin scale -> 0), FRESH 14 (javelin scale -> 1 at quiver)
        'R': [(0, POISE_R, POISE_POLE_R),
              (3, V((-0.58, -0.26, 1.72)), V((-0.96, -0.06, 1.36))),
              (6, V((-0.58, -0.32, 1.36)), V((-0.94, -0.02, 1.24))),
              (9, V((-0.62, -0.18, 1.26)), V((-0.96, 0.06, 1.22))),
              (12, V((-0.68, 0.04, 1.46)), V((-1.00, 0.12, 1.36))),
              (15, CASE_R + V((0, -0.03, -0.04)), CASE_POLE_R),
              (18, CASE_R, CASE_POLE_R),
              (21, V((-0.66, 0.10, 1.62)), V((-0.98, 0.04, 1.30))),
              (24, POISE_R, POISE_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, -55.0), (3, -55.0), (6, -45.0), (9, -40.0), (12, -45.0),
                    (15, -45.0), (18, -45.0), (21, -50.0), (24, -55.0)],
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (4, V((0.40, -0.28, 1.24)), V((0.86, 0.06, 1.16))),
              (9, V((0.42, -0.18, 1.16)), V((0.86, 0.14, 1.12))),
              (16, V((0.44, -0.24, 1.32)), V((0.88, 0.08, 1.20))),
              (24, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Ability': {   # Javelin Storm: skyward hurl at frame 15 (scale -> 0), fresh javelin at 42-48 (scale -> 1)
        'R': [(0, POISE_R, POISE_POLE_R),
              (6, V((-0.58, -0.14, 1.48)), POISE_POLE_R),
              (11, V((-0.56, -0.22, 1.48)), V((-0.94, -0.08, 1.22))),
              (15, HIGH_R, HIGH_POLE_R),
              (19, V((-0.60, -0.20, 1.66)), HIGH_POLE_R),
              (24, V((-0.56, -0.34, 1.32)), V((-0.92, -0.02, 1.22))),
              (30, V((-0.54, -0.34, 1.20)), V((-0.90, -0.02, 1.18))),
              (36, V((-0.60, -0.18, 1.28)), V((-0.96, 0.04, 1.24))),
              (39, V((-0.68, 0.04, 1.48)), V((-1.00, 0.12, 1.36))),
              (42, CASE_R + V((0, -0.04, -0.04)), CASE_POLE_R),
              (45, CASE_R, CASE_POLE_R),
              (48, CASE_R + V((-0.02, -0.04, 0.00)), CASE_POLE_R),
              (51, V((-0.66, 0.10, 1.62)), V((-0.98, 0.04, 1.30))),
              (54, POISE_R, POISE_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, -55.0), (11, -55.0), (15, -60.0), (24, -45.0), (36, -40.0),
                    (42, -45.0), (48, -45.0), (54, -55.0)],
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (9, V((0.54, -0.10, 1.66)), V((0.92, 0.10, 1.40))),
              (18, V((0.46, -0.18, 1.32)), V((0.88, 0.10, 1.20))),
              (27, V((0.52, -0.14, 1.74)), V((0.92, 0.08, 1.46))),
              (36, V((0.60, -0.24, 1.42)), COMBAT_POLE_L),
              (45, V((0.44, -0.24, 1.34)), V((0.88, 0.08, 1.20))),
              (54, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Cheer': {
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (3, V((-0.60, -0.12, 1.44)), V((-0.94, 0.06, 1.18))),
              (6, HIGH_R, HIGH_POLE_R),
              (14, HIGH_R + V((0, 0, -0.06)), HIGH_POLE_R),
              (22, HIGH_R, HIGH_POLE_R),
              (32, HIGH_R, HIGH_POLE_R),
              (36, V((-0.60, -0.12, 1.48)), V((-0.94, 0.06, 1.20))),
              (40, IDLE_R, IDLE_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, -25.0), (3, -50.0), (6, -68.0), (32, -68.0), (36, -50.0), (40, -25.0)],
        'L': [(0, IDLE_L, IDLE_POLE_L),
              (6, V((0.54, -0.12, 1.76)), V((0.92, 0.10, 1.46))),
              (14, V((0.52, -0.12, 1.44)), V((0.90, 0.14, 1.28))),
              (24, V((0.54, -0.12, 1.76)), V((0.92, 0.10, 1.46))),
              (32, V((0.50, -0.10, 1.44)), V((0.90, 0.14, 1.28))),
              (40, IDLE_L, IDLE_POLE_L)],
        'hand_L': 'straight',
    },
    'Idle': {   # hefts javelin and sights along it (60-99) out beside his shoulder (no 146 deg cloak collapse)
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (60, IDLE_R, IDLE_POLE_R),
              (64, V((-0.58, -0.06, 1.28)), V((-0.92, 0.10, 1.10))),
              (69, SIGHT_R, SIGHT_POLE_R),
              (90, SIGHT_R, SIGHT_POLE_R),
              (95, V((-0.58, -0.06, 1.28)), V((-0.92, 0.10, 1.10))),
              (99, IDLE_R, IDLE_POLE_R),
              (120, IDLE_R, IDLE_POLE_R)],
        'hand_R': 'straight',
        'twist_R': [(0, -25.0), (60, -25.0), (69, -70.0), (90, -70.0), (99, -25.0), (120, -25.0)],
        'loop': True,
    },
}
