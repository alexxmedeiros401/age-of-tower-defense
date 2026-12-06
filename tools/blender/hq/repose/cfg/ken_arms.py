# Dr. Ken Ito (Modern hero): widens the collapsed 0.04-0.15 m right-gauntlet poses (el=139-164 deg) across
# Combat, Attack, Ability, and Cheer to natural guard distances (d >= 0.32 m), shares twist into forearms
# (tw_max=80), and clamps wrist bends (wrist_max=48). Preserves EMP ground pound (HIT 9-11) and grenade grip.
import math
from mathutils import Vector as V

HERO = 'ken'
HOLD_PROPS = ['grenade']
HOLD = 0.22
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.325, 0.070, 1.410), L (+0.325, 0.070, 1.410), Lu=0.340, Lf=0.298 (tot=0.638)
GUARD_R = (-0.42, -0.24, 1.30)
PR = V((-0.90, 0.14, 1.20))
PRH = V((-1.00, 0.16, 1.64))
PL = V((0.88, 0.14, 1.20))


def path(keys, pole=PR, hi=PRH):
    return [(f, V(w), hi if w[2] > 1.56 else pole) for f, w in keys]


def combat_r(f, n=40):
    return V(GUARD_R) + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), PR


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
    'Attack': {   # EMP ground pound: wind-up 2-6 widened off shoulder -> HIT 9-11 forward slam -> recover
        'R': path([(0, GUARD_R), (3, (-0.48, -0.14, 1.62)), (6, (-0.44, -0.14, 1.66)),
                   (8, (-0.32, -0.34, 1.34)), (10, (-0.22, -0.52, 1.18)), (12, (-0.22, -0.50, 1.17)),
                   (15, (-0.28, -0.36, 1.22)), (18, (-0.38, -0.26, 1.26)), (22, GUARD_R)], PR, PRH),
        'hand_R': 'world', 'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
    'Ability': {   # Arm EMP grenade at tablet (21-30) -> cock & lob (37-46) -> recover
        'R': path([(0, GUARD_R), (6, (-0.42, -0.24, 1.30)), (9, (-0.42, -0.24, 1.36)),
                   (12, (-0.30, -0.20, 1.18)), (15, (-0.20, -0.20, 1.14)), (18, (-0.12, -0.24, 1.18)),
                   (21, (0.00, -0.30, 1.26)), (24, (0.08, -0.31, 1.30)), (30, (0.08, -0.31, 1.30)),
                   (33, (-0.20, -0.36, 1.24)), (37, (-0.54, -0.06, 1.52)), (40, (-0.58, 0.02, 1.58)),
                   (43, (-0.50, -0.18, 1.74)), (46, (-0.40, -0.32, 1.46)), (49, (-0.26, -0.32, 1.24)),
                   (54, (-0.26, -0.30, 1.20)), (60, (-0.36, -0.26, 1.26)), (66, GUARD_R)], PR, PRH),
        'L': path([(0, (0.10, -0.30, 1.28)), (12, (0.10, -0.30, 1.28)), (18, (0.10, -0.33, 1.28)),
                   (24, (0.10, -0.44, 1.10)), (30, (0.10, -0.44, 1.10)), (36, (0.18, -0.43, 1.31)),
                   (42, (0.20, -0.40, 1.42)), (48, (0.20, -0.32, 1.39)), (54, (0.18, -0.32, 1.36)),
                   (60, (0.13, -0.33, 1.33)), (66, (0.10, -0.34, 1.31))], PL, PL),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
        'hand_slerp_R': [(31, 41)],
    },
    'Cheer': {
        'R': path([(0, GUARD_R), (4, (-0.50, -0.12, 1.64)), (8, (-0.52, -0.02, 1.93)),
                   (12, (-0.53, -0.02, 1.98)), (20, (-0.52, -0.02, 1.93)), (28, (-0.53, -0.02, 1.98)),
                   (40, (-0.52, -0.02, 1.93)), (44, (-0.50, -0.12, 1.64)), (48, GUARD_R)], PR, PRH),
        'L': path([(0, (0.10, -0.35, 1.28)), (4, (0.26, -0.14, 1.10)), (8, (0.36, -0.02, 1.02)),
                   (40, (0.36, -0.02, 1.02)), (44, (0.26, -0.14, 1.10)), (48, (0.10, -0.35, 1.28))], PL, PL),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
}
