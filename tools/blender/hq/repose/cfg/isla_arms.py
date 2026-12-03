# Isla (Gunpowder hero): cutlass (R), pistol_R (R), and pistol_L (L) with smooth non-collapsed arcs,
# forearm twist sharing (tw_max=80), and clamped wrist swing (wrist_max=48). Eliminates Ability/Cheer.R's
# 126-134 deg wrist folds and 81-96 deg hand snaps, Combat/Attack/Ability.L's 100 deg wrist bends / 180 deg
# wrist twists, and Cheer.L's 147 deg collapsed elbow and 84-90 deg snaps.
import math
from mathutils import Vector as V

HERO = 'isla'
HOLD_PROPS = ['cutlass', 'pistol_L', 'pistol_R']
HOLD = 0.16
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.295, 0.060, 1.360), L (+0.295, 0.060, 1.360), Lu=0.315, Lf=0.276 (tot=0.591)
P_LOW = V((-0.80, 0.20, 1.10))
P_HIGH = V((-1.00, 0.15, 1.70))
PL_LOW = V((0.82, 0.16, 1.10))
PL_HIGH = V((0.92, 0.14, 1.44))
UP = (-0.52, 0.00, 1.92)
COMBAT_L = V((0.38, -0.22, 1.20))


def path(keys):
    return [(f, V(w), P_HIGH if w[2] > 1.6 else P_LOW) for f, w in keys]


def combat_l(f, n=40):
    return COMBAT_L + V((0, 0, 0.006 * math.sin(2 * math.pi * f / n))), PL_LOW


CLIPS = {
    'Combat': {
        'L': combat_l,
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
        'loop': True,
    },
    'Attack': {
        'L': [(0, COMBAT_L, PL_LOW), (10, COMBAT_L + V((0, 0, -0.01)), PL_LOW), (19, COMBAT_L, PL_LOW)],
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
    },
    'Ability': {   # Broadside: SIGNAL 31 (cutlass swept down to point at robots)
        'R': path([(0, (-0.63, -0.40, 1.35)), (3, (-0.22, -0.44, 1.32)), (6, (-0.06, -0.26, 1.06)),
                   (9, (0.12, -0.20, 1.04)), (12, (0.12, -0.22, 1.06)), (15, (-0.36, -0.42, 1.30)),
                   (18, (-0.52, -0.34, 1.58)), (21, (-0.58, -0.12, 1.82)), (24, UP), (27, (-0.52, 0.02, 1.94)),
                   (30, (-0.46, -0.40, 1.76)), (33, (-0.30, -0.54, 1.47)), (36, (-0.28, -0.55, 1.45)),
                   (39, (-0.28, -0.55, 1.46)), (42, (-0.04, -0.47, 1.38)), (45, (0.00, -0.42, 1.34)),
                   (48, (0.02, -0.30, 1.20)), (51, (0.12, -0.22, 1.05)), (54, (-0.04, -0.27, 1.06)),
                   (57, (-0.18, -0.48, 1.32)), (60, (-0.58, -0.43, 1.35)), (64, (-0.63, -0.40, 1.35))]),
        'L': [(0, COMBAT_L, PL_LOW), (6, V((0.36, -0.22, 1.20)), PL_LOW), (12, V((0.28, -0.22, 1.22)), PL_LOW),
              (18, COMBAT_L, PL_LOW), (36, COMBAT_L, PL_LOW), (48, V((0.28, -0.22, 1.22)), PL_LOW),
              (54, COMBAT_L, PL_LOW), (64, COMBAT_L, PL_LOW)],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
        'hand_slerp_R': [(0, 4)],
    },
    'Cheer': {
        'R': path([(0, (-0.63, -0.40, 1.35)), (3, (-0.16, -0.38, 1.30)), (6, (0.04, -0.24, 1.02)),
                   (9, (0.12, -0.22, 1.06)), (12, (-0.24, -0.40, 1.28)), (15, (-0.45, -0.38, 1.55)),
                   (18, UP), (33, UP), (36, (-0.42, -0.34, 1.66)), (39, (-0.08, -0.42, 1.30)),
                   (42, (0.12, -0.22, 1.06)), (45, (-0.04, -0.27, 1.06)), (48, (-0.24, -0.48, 1.33)),
                   (50, (-0.63, -0.40, 1.35))]),
        'L': [(0, COMBAT_L, PL_LOW), (10, V((0.28, -0.22, 1.22)), PL_LOW), (15, V((0.40, -0.18, 1.28)), PL_LOW),
              (20, V((0.46, -0.10, 1.62)), PL_HIGH), (33, V((0.46, -0.10, 1.56)), PL_HIGH),
              (38, V((0.38, -0.18, 1.30)), PL_LOW), (42, V((0.28, -0.22, 1.22)), PL_LOW),
              (46, COMBAT_L, PL_LOW), (50, COMBAT_L, PL_LOW)],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
        'hand_slerp_R': [(0, 4), (46, 50)],
    },
    'Idle': {
        'R': lambda f: (V((-0.28, -0.30, 1.14)) + V((0, 0.015 * math.sin(2 * math.pi * f / 120), 0)), P_LOW),
        'hand_R': 'world', 'tw_max_R': 80, 'wrist_max_R': 48, 'hand_smooth_R': 1.5,
        'loop': True,
    },
}
