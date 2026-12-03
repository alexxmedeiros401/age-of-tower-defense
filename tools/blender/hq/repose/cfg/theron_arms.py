# Theron (Classical hero): sun-staff (R) and gesture arm (L) re-authored with smooth non-collapsed arm arcs,
# forearm twist sharing (tw_max=80), and clamped wrist swing (wrist_max=48) preserving exact sun-staff aims
# (vertical in Idle/Combat/VISION/Cheer, levelled forward on FLARE, clean strike on Attack) while eliminating
# 90-135 deg wrist bends, 150-154 deg wrist twists, and Attack.L's 112 deg left-hand flip.
import math
from mathutils import Vector as V

HERO = 'theron'
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.310, 0.060, 1.390), L (+0.310, 0.060, 1.390), Lu=0.323, Lf=0.284 (tot=0.608)
STANCE_R = V((-0.55, -0.16, 1.07))
STANCE_POLE_R = V((-0.95, 0.15, 1.15))
IDLE_R = V((-0.56, 0.09, 1.05))
IDLE_POLE_R = V((-0.95, 0.25, 1.15))
HIGH_R = V((-0.56, -0.04, 1.88))
HIGH_POLE_R = V((-1.00, 0.15, 1.65))
FLARE_R = V((-0.34, -0.46, 1.44))
FLARE_POLE_R = V((-0.90, 0.15, 1.52))

COMBAT_L = V((0.50, -0.20, 1.36))
COMBAT_POLE_L = V((0.88, 0.14, 1.24))


def combat_r(f, n=40):
    return STANCE_R + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), STANCE_POLE_R


def idle_r(f, n=120):
    return IDLE_R + V((0, 0.01 * math.sin(2 * math.pi * f / n), 0)), IDLE_POLE_R


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
    'Attack': {   # lift 0-6, HIT 9, hold, settle; smooth straight-wrist left-hand pulse gesture
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (3, V((-0.58, -0.12, 1.15)), STANCE_POLE_R),
              (6, V((-0.60, -0.09, 1.24)), STANCE_POLE_R),
              (9, V((-0.58, -0.31, 1.22)), STANCE_POLE_R),
              (12, V((-0.58, -0.32, 1.18)), STANCE_POLE_R),
              (18, V((-0.58, -0.32, 1.15)), STANCE_POLE_R),
              (24, V((-0.56, -0.25, 1.12)), STANCE_POLE_R),
              (32, STANCE_R, STANCE_POLE_R)],
        'hand_R': 'world', 'tw_max_R': 80, 'wrist_max_R': 48, 'hand_smooth_R': 1.5,
        'L': [(0, COMBAT_L, COMBAT_POLE_L),
              (6, V((0.40, -0.16, 1.18)), V((0.84, 0.18, 1.12))),
              (12, V((0.46, -0.32, 1.44)), V((0.88, 0.04, 1.32))),
              (18, V((0.48, -0.36, 1.48)), V((0.88, 0.02, 1.34))),
              (26, V((0.49, -0.26, 1.40)), COMBAT_POLE_L),
              (32, COMBAT_L, COMBAT_POLE_L)],
        'hand_L': 'straight',
    },
    'Ability': {   # Prophecy: staff raised high beside head (VISION 20), levelled forward (FLARE 34), settle
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (6, V((-0.56, -0.11, 1.33)), STANCE_POLE_R),
              (10, V((-0.52, -0.09, 1.62)), HIGH_POLE_R),
              (15, HIGH_R, HIGH_POLE_R),
              (27, HIGH_R, HIGH_POLE_R),
              (30, V((-0.50, -0.14, 1.80)), HIGH_POLE_R),
              (34, FLARE_R, FLARE_POLE_R),
              (44, FLARE_R + V((0, 0.01, -0.03)), FLARE_POLE_R),
              (50, V((-0.44, -0.26, 1.24)), STANCE_POLE_R),
              (58, STANCE_R, STANCE_POLE_R)],
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
    'Cheer': {   # two thumps of the staff, then lifted high beside his head (widened f=20 so d >= 0.34 m)
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (4, STANCE_R + V((0, 0, 0.08)), STANCE_POLE_R),
              (8, STANCE_R, STANCE_POLE_R),
              (14, STANCE_R, STANCE_POLE_R),
              (18, V((-0.56, -0.12, 1.32)), STANCE_POLE_R),
              (21, V((-0.56, -0.08, 1.62)), HIGH_POLE_R),
              (25, HIGH_R, HIGH_POLE_R),
              (33, HIGH_R, HIGH_POLE_R),
              (36, V((-0.56, -0.08, 1.62)), HIGH_POLE_R),
              (40, STANCE_R, STANCE_POLE_R)],
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
    'Idle': {
        'R': idle_r,
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
}
