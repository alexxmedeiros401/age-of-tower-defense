# Sir Aldric (Medieval hero): longsword (R) and heater shield (L) re-authored with smooth non-collapsed arm arcs,
# forearm twist sharing (tw_max=80), and clamped wrist swing (wrist_max=48) preserving the artist-authored blade
# and heater-shield orientations. Eliminates Attack/Cheer/Idle's 85-139 deg wrist folds and 152-162 deg wrist
# twists, widens Attack's recovery (el < 115 deg), and fixes Cheer.L's 158 deg collapsed shield elbow.
import math
from mathutils import Vector as V

HERO = 'aldric'
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.340, 0.070, 1.380), L (+0.340, 0.070, 1.380), Lu=0.336, Lf=0.289 (tot=0.625), forearm_twist present
GUARD_R = V((-0.60, -0.02, 1.58))
GUARD_POLE_R = V((-1.00, 0.12, 1.36))
HIGH_R = V((-0.58, -0.02, 1.96))
HIGH_POLE_R = V((-1.00, 0.16, 1.70))
POINT_R = V((-0.34, -0.50, 1.55))
POINT_POLE_R = V((-0.94, -0.14, 1.40))
IDLE_R = V((-0.38, -0.06, 0.88))
IDLE_POLE_R = V((-0.84, 0.22, 1.04))

SHIELD_COMBAT = V((0.30, -0.24, 1.18))
SHIELD_POLE = V((0.82, 0.08, 1.12))
SHIELD_HIGH = V((0.52, -0.16, 1.62))
SHIELD_HIGH_POLE = V((0.94, 0.08, 1.40))
SHIELD_IDLE = V((0.40, 0.04, 0.90))
SHIELD_IDLE_POLE = V((0.86, 0.24, 1.06))


def guard_r(f, n=40):
    return GUARD_R + V((0, 0, 0.010 * math.sin(2 * math.pi * f / n))), GUARD_POLE_R


def combat_l(f, n=40):
    return SHIELD_COMBAT + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), SHIELD_POLE


def idle_l(f, n=120):
    return SHIELD_IDLE + V((0, 0.015 * math.sin(2 * math.pi * f / n), 0)), SHIELD_IDLE_POLE


CLIPS = {
    'Combat': {
        'R': guard_r,
        'L': combat_l,
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
    'Attack': {   # cleave CUT at frame 7: high guard -> diagonal cleave across front -> smooth recovery
        'R': [(0, GUARD_R, GUARD_POLE_R),
              (3, V((-0.62, 0.04, 1.66)), GUARD_POLE_R),
              (6, V((-0.44, -0.40, 1.44)), POINT_POLE_R),
              (9, V((-0.14, -0.48, 1.18)), V((-0.82, -0.18, 1.18))),
              (12, V((-0.08, -0.44, 1.14)), V((-0.80, -0.16, 1.14))),
              (15, V((-0.48, -0.32, 1.32)), V((-0.92, -0.06, 1.24))),
              (18, V((-0.58, -0.14, 1.48)), GUARD_POLE_R),
              (21, GUARD_R, GUARD_POLE_R)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (4, V((0.34, -0.16, 1.18)), SHIELD_POLE),
              (10, V((0.30, -0.26, 1.18)), SHIELD_POLE),
              (21, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
    },
    'Ability': {   # Holy Lance: GATHER 16 (sword raised to sky), STRIKE 30 (pointed forward)
        'R': [(0, GUARD_R, GUARD_POLE_R),
              (4, V((-0.60, -0.02, 1.74)), HIGH_POLE_R),
              (10, HIGH_R, HIGH_POLE_R),
              (24, HIGH_R, HIGH_POLE_R),
              (27, V((-0.50, -0.18, 1.84)), HIGH_POLE_R),
              (30, POINT_R, POINT_POLE_R),
              (39, POINT_R, POINT_POLE_R),
              (43, V((-0.44, -0.32, 1.56)), POINT_POLE_R),
              (47, V((-0.56, -0.12, 1.58)), GUARD_POLE_R),
              (50, GUARD_R, GUARD_POLE_R)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (12, V((0.34, -0.12, 1.08)), SHIELD_POLE),
              (30, V((0.32, -0.14, 1.08)), SHIELD_POLE),
              (42, V((0.32, -0.18, 1.14)), SHIELD_POLE),
              (50, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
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
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (6, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (14, SHIELD_HIGH + V((0, 0, -0.04)), SHIELD_HIGH_POLE),
              (24, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (33, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (40, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
    },
    'Idle': {   # relaxed stance with brief longsword check at 72-84
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (60, IDLE_R, IDLE_POLE_R),
              (66, V((-0.34, -0.28, 1.18)), V((-0.84, 0.06, 1.12))),
              (72, V((-0.29, -0.46, 1.44)), POINT_POLE_R),
              (84, V((-0.27, -0.47, 1.45)), POINT_POLE_R),
              (90, V((-0.34, -0.26, 1.16)), V((-0.84, 0.06, 1.12))),
              (96, IDLE_R, IDLE_POLE_R),
              (120, IDLE_R, IDLE_POLE_R)],
        'L': idle_l,
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
}
