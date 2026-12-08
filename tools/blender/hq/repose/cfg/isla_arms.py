# Isla (Gunpowder hero): adds snappy pistol firing recoil + muzzle kick in Attack (SHOT 1),
# keeps cutlass draw clear of her torso in Ability (SIGNAL 31), and preserves all prop grips.
import math
from mathutils import Vector as V

HERO = 'isla'
HOLD_PROPS = ['cutlass', 'pistol_L', 'pistol_R']
HOLD = 0.16
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

P_LOW = V((-0.82, 0.20, 1.12))
P_HIGH = V((-1.00, 0.15, 1.70))
PL_LOW = V((0.84, 0.16, 1.12))
PL_HIGH = V((0.94, 0.14, 1.44))
UP = (-0.52, 0.00, 1.92)
COMBAT_R = V((-0.63, -0.40, 1.35))
COMBAT_L = V((0.38, -0.24, 1.22))


def path(keys):
    return [(f, V(w), P_HIGH if w[2] > 1.6 else P_LOW) for f, w in keys]


def combat_l(f, n=40):
    return COMBAT_L + V((0, 0, 0.006 * math.sin(2 * math.pi * f / n))), PL_LOW


def recoil_rot(f):
    # Snappy upward muzzle kick right after SHOT 1 (f=2..5), settling cleanly by f=13
    if f <= 1 or f >= 14:
        return ((1, 0, 0), 0.0)
    if f <= 4:
        t = (f - 1) / 3.0
        return ((1, 0, 0), -26.0 * math.sin(t * math.pi * 0.5))
    t = (f - 4) / 10.0
    t = 1.0 - t
    return ((1, 0, 0), -26.0 * (t * t))


CLIPS = {
    'Combat': {
        'L': combat_l,
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
        'loop': True,
    },
    'Attack': {   # SHOT 1: crisp right-pistol kickback + muzzle flip, off-hand brace kick, smooth re-aim
        'R': [(0, COMBAT_R, P_LOW),
              (1, COMBAT_R + V((0.0, -0.02, 0.0)), P_LOW),
              (3, COMBAT_R + V((0.04, 0.10, 0.08)), P_LOW),
              (6, COMBAT_R + V((0.03, 0.08, 0.06)), P_LOW),
              (11, COMBAT_R + V((0.01, 0.02, 0.01)), P_LOW),
              (15, COMBAT_R, P_LOW),
              (19, COMBAT_R, P_LOW)],
        'L': [(0, COMBAT_L, PL_LOW),
              (3, COMBAT_L + V((0.03, 0.04, -0.02)), PL_LOW),
              (8, COMBAT_L + V((0.02, 0.02, -0.01)), PL_LOW),
              (14, COMBAT_L, PL_LOW),
              (19, COMBAT_L, PL_LOW)],
        'hand_R': 'world', 'hand_L': 'world',
        'world_rot_R': recoil_rot,
        'tw_max': 80, 'wrist_max': 54, 'hand_smooth': 1.5,
    },
    'Ability': {   # Broadside: SIGNAL 31 (cutlass swept out & down to point clearly at robots, clear of coat)
        'R': path([(0, (-0.63, -0.40, 1.35)), (3, (-0.30, -0.48, 1.32)), (6, (-0.16, -0.36, 1.10)),
                   (9, (-0.06, -0.32, 1.06)), (12, (-0.06, -0.34, 1.08)), (15, (-0.38, -0.46, 1.32)),
                   (18, (-0.54, -0.36, 1.58)), (21, (-0.58, -0.14, 1.82)), (24, UP), (27, (-0.52, 0.00, 1.94)),
                   (30, (-0.46, -0.42, 1.76)), (33, (-0.30, -0.56, 1.48)), (36, (-0.28, -0.58, 1.46)),
                   (39, (-0.28, -0.58, 1.46)), (42, (-0.10, -0.50, 1.38)), (45, (-0.08, -0.46, 1.34)),
                   (48, (-0.06, -0.36, 1.20)), (51, (-0.06, -0.32, 1.08)), (54, (-0.14, -0.36, 1.08)),
                   (57, (-0.24, -0.50, 1.32)), (60, (-0.58, -0.43, 1.35)), (64, (-0.63, -0.40, 1.35))]),
        'L': [(0, COMBAT_L, PL_LOW), (6, V((0.36, -0.24, 1.20)), PL_LOW), (12, V((0.32, -0.24, 1.22)), PL_LOW),
              (18, COMBAT_L, PL_LOW), (36, COMBAT_L, PL_LOW), (48, V((0.32, -0.24, 1.22)), PL_LOW),
              (54, COMBAT_L, PL_LOW), (64, COMBAT_L, PL_LOW)],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
        'hand_slerp_R': [(0, 4)],
    },
    'Cheer': {
        'R': path([(0, (-0.63, -0.40, 1.35)), (3, (-0.24, -0.44, 1.30)), (6, (-0.08, -0.34, 1.06)),
                   (9, (-0.06, -0.32, 1.08)), (12, (-0.28, -0.44, 1.28)), (15, (-0.48, -0.40, 1.55)),
                   (18, UP), (33, UP), (36, (-0.44, -0.36, 1.66)), (39, (-0.16, -0.46, 1.30)),
                   (42, (-0.06, -0.32, 1.08)), (45, (-0.12, -0.36, 1.08)), (48, (-0.28, -0.50, 1.33)),
                   (50, (-0.63, -0.40, 1.35))]),
        'L': [(0, COMBAT_L, PL_LOW), (10, V((0.32, -0.24, 1.22)), PL_LOW), (15, V((0.40, -0.18, 1.28)), PL_LOW),
              (20, V((0.46, -0.10, 1.62)), PL_HIGH), (33, V((0.46, -0.10, 1.56)), PL_HIGH),
              (38, V((0.38, -0.18, 1.30)), PL_LOW), (42, V((0.32, -0.24, 1.22)), PL_LOW),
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
