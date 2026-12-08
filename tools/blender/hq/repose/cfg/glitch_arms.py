# Glitch (Digital hero): sleek twin forearm-blade forward X-slash on Attack (HIT 5) with blades pointing forward
# into the slash arc instead of poking sideways, and crisp Victory V on Cheer.
import math
from mathutils import Vector as V

HERO = 'glitch'
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.325, 0.070, 1.410), L (+0.325, 0.070, 1.410), Lu=0.340, Lf=0.298 (tot=0.638)
# Blades ride forearm.R and forearm.L! Putting elbows slightly behind/out and wrists forward aims both blades FORWARD!
PR = V((-0.90, 0.24, 1.32))
PRH = V((-1.00, 0.16, 1.66))
PL = V((0.90, 0.24, 1.32))
PLH = V((1.00, 0.16, 1.66))

COMBAT_R = (-0.36, -0.44, 1.32)
COMBAT_L = (0.36, -0.44, 1.32)


def path(keys, pole, hi):
    return [(f, V(w), hi if w[2] > 1.58 else pole) for f, w in keys]


CLIPS = {
    'Combat': {   # Dual blades poised forward-ready
        'R': lambda f: (V(COMBAT_R) + V((0, 0, 0.01 * math.sin(2 * math.pi * f / 40))), PR),
        'L': lambda f: (V(COMBAT_L) + V((0, 0, -0.01 * math.sin(2 * math.pi * f / 40))), PL),
        'hand_R': 'straight', 'hand_L': 'straight',
        'twist_R': lambda f: -22.0, 'twist_L': lambda f: 22.0,
        'loop': True,
    },
    'Attack': {   # Twin-blade forward X-slash (HIT 5): wide coil -> explosive crossing forward X-cut -> reverse sweep -> guard
        'R': path([(0, COMBAT_R),
                   (2, (-0.64, -0.18, 1.58)),
                   (4, (-0.34, -0.54, 1.48)),
                   (5, (-0.06, -0.58, 1.36)),
                   (7, (0.04, -0.54, 1.24)),
                   (10, (-0.48, -0.50, 1.36)),
                   (13, (-0.42, -0.48, 1.34)),
                   (16, COMBAT_R)], PR, PRH),
        'L': path([(0, COMBAT_L),
                   (2, (0.64, -0.18, 1.58)),
                   (4, (0.34, -0.54, 1.44)),
                   (5, (0.08, -0.58, 1.28)),
                   (7, (-0.02, -0.54, 1.20)),
                   (10, (0.48, -0.50, 1.34)),
                   (13, (0.42, -0.48, 1.34)),
                   (16, COMBAT_L)], PL, PLH),
        'hand_R': 'straight', 'hand_L': 'straight',
        'twist_R': [(0, -22.0), (2, -35.0), (5, -10.0), (10, -32.0), (16, -22.0)],
        'twist_L': [(0, 22.0), (2, 35.0), (5, 10.0), (10, 32.0), (16, 22.0)],
    },
    'Cheer': {   # dual-blade Victory V
        'R': path([(0, COMBAT_R), (4, (-0.64, -0.18, 1.66)), (8, (-0.65, 0.02, 1.96)),
                   (16, (-0.65, 0.02, 1.96)), (28, (-0.62, 0.02, 1.98)), (40, (-0.65, 0.02, 1.96)),
                   (44, (-0.64, -0.18, 1.66)), (48, COMBAT_R)], PR, PRH),
        'L': path([(0, COMBAT_L), (4, (0.64, -0.18, 1.66)), (8, (0.65, 0.02, 1.96)),
                   (16, (0.65, 0.02, 1.96)), (28, (0.62, 0.02, 1.98)), (40, (0.65, 0.02, 1.96)),
                   (44, (0.64, -0.18, 1.66)), (48, COMBAT_L)], PL, PLH),
        'hand_R': 'straight', 'hand_L': 'straight',
        'twist_R': lambda f: -20.0, 'twist_L': lambda f: 20.0,
    },
}
