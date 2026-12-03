# Glitch (Digital hero): removes keep_roll's 118 deg upper-arm twist and 107 deg forearm twist in Attack and Cheer,
# smoothing the Attack dual-blade cross-slash fling (HIT 5 preserved) with PSI_MAX=30, TW_MAX=75, and straight wrists.
from mathutils import Vector as V

HERO = 'glitch'
TW_MAX = 75
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.325, 0.070, 1.410), L (+0.325, 0.070, 1.410), Lu=0.340, Lf=0.298 (tot=0.638), no *_half
PR = V((-0.94, 0.14, 1.26))
PRH = V((-1.00, 0.14, 1.66))
PL = V((0.94, 0.14, 1.26))
PLH = V((1.00, 0.14, 1.66))


def path(keys, pole, hi):
    return [(f, V(w), hi if w[2] > 1.58 else pole) for f, w in keys]


CLIPS = {
    'Attack': {   # dual forearm-blade fling & cross slash (HIT 5)
        'R': path([(0, (-0.32, -0.30, 1.29)), (2, (-0.60, -0.10, 1.58)), (4, (-0.44, -0.32, 1.54)),
                   (5, (-0.22, -0.46, 1.38)), (8, (-0.10, -0.42, 1.20)), (11, (-0.38, -0.42, 1.44)),
                   (14, (-0.34, -0.36, 1.35)), (16, (-0.32, -0.30, 1.29))], PR, PRH),
        'L': path([(0, (0.41, -0.40, 1.31)), (2, (0.62, -0.10, 1.58)), (4, (0.44, -0.34, 1.54)),
                   (5, (0.22, -0.46, 1.34)), (8, (0.12, -0.42, 1.16)), (11, (0.44, -0.48, 1.18)),
                   (14, (0.42, -0.44, 1.26)), (16, (0.41, -0.40, 1.31))], PL, PLH),
        'hand_R': 'straight', 'hand_L': 'straight',
    },
    'Cheer': {   # dual-blade Victory V
        'R': path([(0, (-0.34, -0.30, 1.29)), (4, (-0.64, -0.17, 1.66)), (8, (-0.65, 0.05, 1.96)),
                   (16, (-0.65, 0.05, 1.96)), (28, (-0.62, 0.05, 1.98)), (40, (-0.65, 0.05, 1.96)),
                   (44, (-0.64, -0.17, 1.66)), (48, (-0.34, -0.30, 1.29))], PR, PRH),
        'L': path([(0, (0.38, -0.40, 1.32)), (4, (0.60, -0.22, 1.70)), (8, (0.65, 0.05, 1.96)),
                   (16, (0.65, 0.05, 1.96)), (28, (0.62, 0.05, 1.98)), (40, (0.65, 0.05, 1.96)),
                   (44, (0.60, -0.22, 1.70)), (48, (0.38, -0.40, 1.32))], PL, PLH),
        'hand_R': 'straight', 'hand_L': 'straight',
    },
}
