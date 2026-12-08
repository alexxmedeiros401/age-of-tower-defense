# Tarek (Bronze hero): forge hammer aimed cleanly forward/down on Forge Fury strikes and overhand hurl on Attack.
# Fixes hammer striking into his belly on Ability and improves throw release & follow-through.
import math
from mathutils import Vector as V

HERO = 'tarek'
AXIS_R = V((0.045, -0.990, 0.132))
TW_MAX = 110
TW_RATE = 28
WRIST_MAX = 65
PSI_MAX = 30
PSI_RATE = 6

IDLE = V((-0.46, -0.22, 1.24))
IDLE_POLE = V((-0.88, 0.08, 1.00))

COCK = V((-0.62, -0.02, 1.58))
COCK_POLE = V((-0.94, -0.10, 1.10))

HIGH = V((-0.58, -0.10, 1.84))
HIGH_POLE = V((-0.96, -0.06, 1.34))

ROAR = V((-0.56, -0.10, 1.88))
ROAR_POLE = V((-0.96, -0.08, 1.38))

# Anvil strike poses: pushed cleanly forward so hammer strikes OUT IN FRONT of him, never his torso
STRIKE12 = V((-0.34, -0.49, 1.16))
STRIKE3 = V((-0.32, -0.49, 1.20))
STRIKE_POLE = V((-0.90, -0.04, 1.36))

L_REST = V((0.40, -0.04, 0.98))
L_POLE = V((0.92, 0.24, 1.02))

AIM_IDLE = V((0.0, -0.45, 0.89))
AIM_COCK = V((0.0, -0.35, 0.94))
AIM_THROW = V((0.0, -0.96, 0.28))
AIM_STRIKE = V((0.0, -0.84, -0.54))
AIM_UP = V((0.0, -0.15, 0.99))


def combat_r(f, n=40):
    return COCK + V((0, 0, 0.012 * math.sin(2 * math.pi * f / n))), COCK_POLE


def idle_r(f, n=120):
    return IDLE + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), IDLE_POLE


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': [(0, AIM_COCK, None), (40, AIM_COCK, None)],
        'loop': True,
    },
    'Attack': {  # RELEASE 2, FRESH 11
        'R': [
            (0, COCK, COCK_POLE),
            (2, V((-0.48, -0.44, 1.72)), V((-0.96, -0.08, 1.40))),
            (5, V((-0.42, -0.54, 1.24)), V((-0.92, -0.08, 1.24))),
            (8, V((-0.44, -0.36, 1.02)), V((-0.90, 0.06, 1.10))),
            (11, V((-0.54, -0.14, 0.96)), V((-0.92, 0.22, 1.04))),
            (14, V((-0.64, -0.08, 1.18)), V((-0.96, 0.14, 1.06))),
            (18, V((-0.64, -0.04, 1.42)), V((-0.96, 0.02, 1.08))),
            (22, COCK, COCK_POLE),
        ],
        'hand_R': [
            (0, AIM_COCK, None),
            (2, AIM_THROW, None),
            (5, V((0.0, -0.80, -0.60)), None),
            (11, AIM_IDLE, None),
            (18, AIM_COCK, None),
            (22, AIM_COCK, None),
        ],
    },
    'Ability': {  # Forge Fury: strikes at 12, 22, 36; roar 52-57
        'R': [
            (0, COCK, COCK_POLE),
            (4, V((-0.62, -0.06, 1.72)), V((-0.95, -0.10, 1.22))),
            (8, HIGH, HIGH_POLE),
            (10, V((-0.48, -0.40, 1.48)), V((-0.92, -0.04, 1.34))),
            (12, STRIKE12, STRIKE_POLE),
            (15, V((-0.54, -0.26, 1.48)), V((-0.94, -0.04, 1.26))),
            (18, V((-0.58, -0.12, 1.74)), HIGH_POLE),
            (20, V((-0.48, -0.40, 1.44)), V((-0.92, -0.04, 1.34))),
            (22, STRIKE12, STRIKE_POLE),
            (24, STRIKE12, STRIKE_POLE),
            (26, V((-0.52, -0.30, 1.44)), V((-0.93, -0.04, 1.28))),
            (28, HIGH, HIGH_POLE),
            (32, HIGH + V((0, 0, 0.03)), HIGH_POLE),
            (34, V((-0.48, -0.40, 1.50)), V((-0.92, -0.04, 1.34))),
            (36, STRIKE3, STRIKE_POLE),
            (42, STRIKE3, STRIKE_POLE),
            (45, V((-0.54, -0.26, 1.46)), V((-0.94, -0.04, 1.26))),
            (48, V((-0.58, -0.12, 1.70)), HIGH_POLE),
            (52, ROAR, ROAR_POLE),
            (57, ROAR, ROAR_POLE),
            (62, V((-0.62, -0.06, 1.70)), V((-0.94, -0.10, 1.20))),
            (66, COCK, COCK_POLE),
        ],
        'hand_R': [
            (0, AIM_COCK, None),
            (8, AIM_UP, None),
            (12, AIM_STRIKE, None),
            (18, AIM_UP, None),
            (22, AIM_STRIKE, None),
            (24, AIM_STRIKE, None),
            (28, AIM_UP, None),
            (32, AIM_UP, None),
            (36, AIM_STRIKE, None),
            (42, AIM_STRIKE, None),
            (52, AIM_UP, None),
            (57, AIM_UP, None),
            (66, AIM_COCK, None),
        ],
        'L': [
            (0, V((0.40, -0.22, 1.18)), V((0.88, 0.14, 1.12))),
            (12, V((0.44, -0.18, 1.14)), V((0.88, 0.18, 1.10))),
            (22, V((0.44, -0.18, 1.14)), V((0.88, 0.18, 1.10))),
            (36, V((0.44, -0.18, 1.14)), V((0.88, 0.18, 1.10))),
            (46, V((0.50, -0.14, 1.46)), V((0.94, 0.12, 1.28))),
            (52, V((0.54, -0.08, 1.82)), V((0.96, 0.08, 1.46))),
            (57, V((0.54, -0.08, 1.82)), V((0.96, 0.08, 1.46))),
            (62, V((0.46, -0.16, 1.46)), V((0.92, 0.14, 1.26))),
            (66, V((0.40, -0.22, 1.18)), V((0.88, 0.14, 1.12))),
        ],
        'hand_L': 'straight',
    },
    'Cheer': {
        'R': [
            (0, IDLE, IDLE_POLE),
            (4, V((-0.56, -0.14, 1.56)), V((-0.94, 0.04, 1.24))),
            (8, HIGH, HIGH_POLE),
            (16, HIGH + V((0, 0, -0.06)), HIGH_POLE),
            (24, HIGH, HIGH_POLE),
            (32, HIGH, HIGH_POLE),
            (36, V((-0.56, -0.14, 1.56)), V((-0.94, 0.04, 1.24))),
            (40, IDLE, IDLE_POLE),
        ],
        'hand_R': [(0, AIM_IDLE, None), (8, AIM_UP, None), (32, AIM_UP, None), (40, AIM_IDLE, None)],
        'L': [
            (0, L_REST, L_POLE),
            (4, V((0.48, -0.12, 1.42)), V((0.94, 0.16, 1.24))),
            (8, V((0.54, -0.08, 1.82)), V((0.96, 0.10, 1.48))),
            (16, V((0.52, -0.10, 1.52)), V((0.94, 0.14, 1.32))),
            (24, V((0.54, -0.08, 1.82)), V((0.96, 0.10, 1.48))),
            (32, V((0.52, -0.10, 1.52)), V((0.94, 0.14, 1.32))),
            (36, V((0.46, -0.08, 1.24)), V((0.92, 0.20, 1.14))),
            (40, L_REST, L_POLE),
        ],
        'hand_L': 'straight',
    },
    'Idle': {
        'R': idle_r,
        'hand_R': [(0, AIM_IDLE, None), (120, AIM_IDLE, None)],
        'L': [
            (0, L_REST, L_POLE),
            (42, L_REST, L_POLE),
            (50, V((0.46, -0.18, 1.32)), V((0.94, 0.16, 1.18))),
            (58, V((0.48, -0.24, 1.56)), V((0.94, 0.12, 1.34))),
            (66, V((0.50, -0.22, 1.58)), V((0.94, 0.12, 1.36))),
            (74, V((0.46, -0.18, 1.32)), V((0.94, 0.16, 1.18))),
            (84, L_REST, L_POLE),
            (120, L_REST, L_POLE),
        ],
        'hand_L': 'straight',
        'loop': True,
    },
}
