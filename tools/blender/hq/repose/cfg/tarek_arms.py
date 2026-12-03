# Tarek (Bronze hero): clean re-authored arm motion for the Tripo body.
# Fixes:
#  - Replaces 'world' hand mode (which copied the old rig's 144-163 deg backwards-folded wrists,
#    zeroed forearm twist, and inherited 150-168 deg single-frame wrist flips in Ability/Attack)
#    with straight wrists + explicit smooth forearm twist (twist_R in [+45, +82] deg) so
#    forearm_half.R shares half the twist, wrist bend is 0 deg, and zero wrist flips can occur.
#  - Uses elbow-out/down poles so the forearm carries the perpendicular hammer cleanly upright
#    in Idle/Combat/Cheer/Ability, and moves Attack recovery, Ability lifts/rebounds, and Cheer
#    transitions along wide shoulder-clearing arcs (distance >= 0.33 m) so the elbow never
#    collapses to 148 deg or snaps 77-106 deg in one frame.
#  - Starts Ability cleanly from Combat's cocked pose (no blend_R yank at frame 0-3) and smooths
#    the left arm's brow wipe in Idle and roar lift in Ability.
import math
from mathutils import Vector as V

HERO = 'tarek'
TW_MAX = 85
PSI_MAX = 30
PSI_RATE = 6

# Key right-hand poses (chest-relative rest armature space; shoulder.R ~ (-0.355, 0.07, 1.36))
IDLE = V((-0.44, -0.22, 1.24))
IDLE_POLE = V((-0.88, 0.06, 0.96))
IDLE_TW = 45.0

COCK = V((-0.62, -0.02, 1.56))
COCK_POLE = V((-0.92, -0.15, 1.05))
COCK_TW = 80.0

HIGH = V((-0.58, -0.10, 1.82))
HIGH_POLE = V((-0.95, -0.10, 1.30))
HIGH_TW = 80.0

ROAR = V((-0.56, -0.10, 1.86))
ROAR_POLE = V((-0.95, -0.10, 1.35))
ROAR_TW = 80.0

# Anvil strike poses: forearm aims forward-down so the hammer head strikes the anvil bar cleanly
STRIKE12 = V((-0.38, -0.46, 1.06))
STRIKE3 = V((-0.38, -0.44, 1.14))
STRIKE_POLE = V((-0.88, 0.04, 1.32))
STRIKE_TW = 82.0

L_REST = V((0.40, -0.04, 0.98))
L_POLE = V((0.92, 0.24, 1.02))


def combat_r(f, n=40):
    return COCK + V((0, 0, 0.012 * math.sin(2 * math.pi * f / n))), COCK_POLE


def idle_r(f, n=120):
    return IDLE + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), IDLE_POLE


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': 'straight',
        'twist_R': lambda f: COCK_TW,
        'loop': True,
    },
    'Attack': {  # release at frame 2 (game.gd RELEASE), fresh hammer at frame 11
        'R': [
            (0, COCK, COCK_POLE),
            (2, V((-0.54, -0.32, 1.76)), V((-0.96, -0.05, 1.38))),
            (5, V((-0.46, -0.44, 1.30)), V((-0.92, -0.06, 1.24))),
            (8, V((-0.44, -0.34, 1.02)), V((-0.90, 0.06, 1.10))),
            (11, V((-0.54, -0.14, 0.94)), V((-0.92, 0.22, 1.04))),
            (14, V((-0.64, -0.08, 1.16)), V((-0.96, 0.14, 1.04))),
            (18, V((-0.66, -0.04, 1.40)), V((-0.96, 0.00, 1.05))),
            (22, COCK, COCK_POLE),
        ],
        'hand_R': 'straight',
        'twist_R': [
            (0, COCK_TW),
            (2, 68.0),
            (5, 52.0),
            (8, 48.0),
            (11, 55.0),
            (14, 66.0),
            (18, 75.0),
            (22, COCK_TW),
        ],
    },
    'Ability': {  # Forge Fury: strikes at 12, 22, 36; roar 52-57; return to Combat cocked at 66
        'R': [
            (0, COCK, COCK_POLE),
            (4, V((-0.62, -0.06, 1.70)), V((-0.95, -0.12, 1.20))),
            (8, HIGH, HIGH_POLE),
            (10, V((-0.52, -0.32, 1.48)), V((-0.92, -0.02, 1.32))),
            (12, STRIKE12, STRIKE_POLE),
            (15, V((-0.58, -0.22, 1.46)), V((-0.94, -0.04, 1.24))),
            (18, V((-0.60, -0.12, 1.70)), HIGH_POLE),
            (20, V((-0.52, -0.32, 1.42)), V((-0.92, -0.02, 1.32))),
            (22, STRIKE12, STRIKE_POLE),
            (24, STRIKE12, STRIKE_POLE),
            (26, V((-0.54, -0.28, 1.42)), V((-0.93, -0.03, 1.28))),
            (28, HIGH, HIGH_POLE),
            (32, HIGH + V((0, 0, 0.03)), HIGH_POLE),
            (34, V((-0.52, -0.32, 1.52)), V((-0.92, -0.02, 1.32))),
            (36, STRIKE3, STRIKE_POLE),
            (42, STRIKE3, STRIKE_POLE),
            (45, V((-0.56, -0.24, 1.44)), V((-0.94, -0.04, 1.26))),
            (48, V((-0.60, -0.12, 1.68)), HIGH_POLE),
            (52, ROAR, ROAR_POLE),
            (57, ROAR, ROAR_POLE),
            (62, V((-0.62, -0.06, 1.70)), V((-0.94, -0.12, 1.20))),
            (66, COCK, COCK_POLE),
        ],
        'hand_R': 'straight',
        'twist_R': [
            (0, COCK_TW),
            (8, HIGH_TW),
            (12, STRIKE_TW),
            (18, HIGH_TW),
            (22, STRIKE_TW),
            (24, STRIKE_TW),
            (28, HIGH_TW),
            (32, HIGH_TW),
            (36, STRIKE_TW),
            (42, STRIKE_TW),
            (52, ROAR_TW),
            (57, ROAR_TW),
            (66, COCK_TW),
        ],
        'L': [
            (0, V((0.49, -0.20, 1.41)), V((0.92, 0.10, 1.18))),
            (8, V((0.36, -0.30, 0.88)), V((0.86, 0.12, 1.00))),
            (24, V((0.36, -0.30, 0.88)), V((0.86, 0.12, 1.00))),
            (42, V((0.36, -0.32, 0.90)), V((0.86, 0.12, 1.00))),
            (47, V((0.52, -0.22, 1.24)), V((0.96, 0.12, 1.12))),
            (52, V((0.54, -0.10, 1.72)), V((0.98, 0.16, 1.42))),
            (57, V((0.54, -0.10, 1.72)), V((0.98, 0.16, 1.42))),
            (62, V((0.52, -0.16, 1.56)), V((0.95, 0.14, 1.28))),
            (66, V((0.49, -0.20, 1.41)), V((0.92, 0.10, 1.18))),
        ],
        'hand_L': 'straight',
    },
    'Cheer': {  # hammer thrust up beside his head twice, starting/ending in Idle
        'R': [
            (0, IDLE, IDLE_POLE),
            (3, V((-0.60, -0.18, 1.54)), V((-0.95, -0.06, 1.14))),
            (6, ROAR, ROAR_POLE),
            (12, HIGH - V((0, 0, 0.06)), HIGH_POLE),
            (18, ROAR, ROAR_POLE),
            (24, ROAR, ROAR_POLE),
            (30, HIGH - V((0, 0, 0.06)), HIGH_POLE),
            (34, V((-0.60, -0.12, 1.74)), HIGH_POLE),
            (37, V((-0.60, -0.18, 1.54)), V((-0.95, -0.06, 1.14))),
            (40, IDLE, IDLE_POLE),
        ],
        'hand_R': 'straight',
        'twist_R': [
            (0, IDLE_TW),
            (3, 65.0),
            (6, ROAR_TW),
            (34, HIGH_TW),
            (37, 65.0),
            (40, IDLE_TW),
        ],
    },
    'Idle': {
        'R': idle_r,
        'hand_R': 'straight',
        'twist_R': lambda f: IDLE_TW,
        'loop': True,
        'L': [
            (0, L_REST, L_POLE),
            (66, L_REST, L_POLE),
            (71, V((0.48, -0.22, 1.46)), V((0.92, -0.02, 1.22))),
            (76, V((0.36, -0.34, 1.74)), V((0.86, -0.16, 1.48))),
            (82, V((0.28, -0.38, 1.76)), V((0.84, -0.22, 1.50))),
            (88, V((0.36, -0.34, 1.72)), V((0.86, -0.16, 1.48))),
            (93, V((0.48, -0.20, 1.42)), V((0.92, -0.02, 1.22))),
            (98, L_REST, L_POLE),
            (120, L_REST, L_POLE),
        ],
        'hand_L': 'straight',
    },
}
