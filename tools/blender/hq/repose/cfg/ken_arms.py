# Dr. Ken Ito (Modern hero): crisp forward EMP gauntlet shock-strike on Attack (HIT 9-11) clear of knees,
# and clear out-in-front EMP grenade arming (21-30) + high overhand lob (43) on Ability.
import math
from mathutils import Vector as V

HERO = 'ken'
HOLD_PROPS = ['grenade']
HOLD = 0.22
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.325, 0.070, 1.410), L (+0.325, 0.070, 1.410), Lu=0.340, Lf=0.298 (tot=0.638)
GUARD_R = (-0.42, -0.26, 1.32)
PR = V((-0.92, 0.14, 1.22))
PRH = V((-1.00, 0.16, 1.64))
PL = V((0.88, 0.14, 1.22))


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
    'Attack': {   # EMP gauntlet shock-punch/slam (HIT 9-11): crisp high windup -> strong forward punch-slam out front
        'R': path([(0, GUARD_R), (3, (-0.54, -0.06, 1.66)), (6, (-0.50, -0.08, 1.72)),
                   (8, (-0.36, -0.44, 1.44)), (10, (-0.22, -0.58, 1.28)), (12, (-0.22, -0.56, 1.26)),
                   (15, (-0.30, -0.42, 1.28)), (18, (-0.38, -0.32, 1.30)), (22, GUARD_R)], PR, PRH),
        'L': path([(0, (0.14, -0.34, 1.28)), (6, (0.28, -0.26, 1.36)),
                   (10, (0.36, -0.22, 1.26)), (16, (0.24, -0.30, 1.28)), (22, (0.14, -0.34, 1.28))], PL, PL),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 50, 'hand_smooth': 2.0,
    },
    'Ability': {   # Arm EMP grenade clearly in front of chest (21-30) -> wide clean cock & lob (37-46)
        'R': path([(0, GUARD_R), (6, (-0.42, -0.26, 1.32)), (9, (-0.42, -0.26, 1.36)),
                   (12, (-0.32, -0.24, 1.22)), (15, (-0.24, -0.28, 1.22)), (18, (-0.16, -0.34, 1.26)),
                   (21, (-0.04, -0.42, 1.32)), (24, (0.04, -0.44, 1.34)), (30, (0.04, -0.44, 1.34)),
                   (33, (-0.24, -0.40, 1.30)), (37, (-0.56, -0.04, 1.56)), (40, (-0.60, 0.04, 1.62)),
                   (43, (-0.50, -0.24, 1.78)), (46, (-0.38, -0.44, 1.46)), (49, (-0.28, -0.38, 1.28)),
                   (54, (-0.30, -0.32, 1.26)), (60, (-0.38, -0.28, 1.30)), (66, GUARD_R)], PR, PRH),
        'L': path([(0, (0.14, -0.34, 1.28)), (12, (0.14, -0.34, 1.28)), (18, (0.14, -0.38, 1.28)),
                   (24, (0.12, -0.46, 1.26)), (30, (0.12, -0.46, 1.26)), (36, (0.20, -0.44, 1.34)),
                   (42, (0.24, -0.40, 1.44)), (48, (0.22, -0.34, 1.40)), (54, (0.18, -0.34, 1.36)),
                   (60, (0.16, -0.34, 1.32)), (66, (0.14, -0.34, 1.28))], PL, PL),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
        'hand_slerp_R': [(31, 41)],
    },
    'Cheer': {
        'R': path([(0, GUARD_R), (4, (-0.50, -0.12, 1.64)), (8, (-0.52, -0.02, 1.93)),
                   (12, (-0.53, -0.02, 1.98)), (20, (-0.52, -0.02, 1.93)), (28, (-0.53, -0.02, 1.98)),
                   (40, (-0.52, -0.02, 1.93)), (44, (-0.50, -0.12, 1.64)), (48, GUARD_R)], PR, PRH),
        'L': path([(0, (0.14, -0.34, 1.28)), (4, (0.26, -0.14, 1.12)), (8, (0.36, -0.02, 1.04)),
                   (40, (0.36, -0.02, 1.04)), (44, (0.26, -0.14, 1.12)), (48, (0.14, -0.34, 1.28))], PL, PL),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
}
