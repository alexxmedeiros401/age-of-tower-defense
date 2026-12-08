# Ada (Industrial hero): adds snappy two-handed launcher firing recoil + muzzle kick on Attack (SHOT 1),
# keeps Ability spanner raise clean & tight beside her head, and preserves smooth Cheer lift.
import math
from mathutils import Vector as V

HERO = 'ada'
HOLD_PROPS = ['wrench', 'launcher']
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

PR = V((-0.90, 0.20, 1.15))
PRH = V((-1.00, 0.15, 1.70))
PL = V((0.90, 0.18, 1.15))
PLH = V((1.00, 0.15, 1.70))


def path(keys, pole, hi):
    return [(f, V(w), hi if w[2] > 1.62 else pole) for f, w in keys]


def both(keys, side):
    out = []
    for f, r, l, d in keys:
        w = V(r if side == 'R' else l) + V(d)
        hi = w.z > 1.62
        out.append((f, w, (PRH if hi else PR) if side == 'R' else (PLH if hi else PL)))
    return out


def recoil_env(f):
    # SHOT 1: crisp kickback peak at f=3..4, smooth settle by f=14
    if f <= 1 or f >= 15:
        return 0.0
    if f <= 4:
        return math.sin(((f - 1) / 3.0) * math.pi * 0.5)
    t = 1.0 - (f - 4) / 11.0
    return t * t


def atk_off(f):
    k = recoil_env(f)
    return V((0.0, 0.11 * k, 0.05 * k))


def atk_rot(f):
    return ((1, 0, 0), -18.0 * recoil_env(f))


UP = (0.0, 0.0, 0.0)
CH = [(0, (-0.10, -0.28, 1.11), (0.31, -0.38, 1.00), UP),
      (3, (-0.16, -0.43, 1.29), (0.21, -0.43, 1.34), (0, -0.06, -0.03)),
      (6, (-0.26, -0.42, 1.48), (0.18, -0.42, 1.54), (-0.10, -0.04, -0.04)),
      (9, (-0.34, -0.18, 1.74), (0.12, -0.20, 1.74), (0, 0, 0)),
      (12, (-0.36, 0.08, 1.86), (0.10, 0.00, 1.85), UP),
      (21, (-0.36, 0.08, 1.86), (0.10, 0.00, 1.85), UP),
      (33, (-0.36, 0.08, 1.86), (0.10, 0.00, 1.85), UP),
      (36, (-0.34, -0.22, 1.66), (0.12, -0.22, 1.68), UP),
      (39, (-0.22, -0.46, 1.34), (0.18, -0.44, 1.44), (0, -0.04, -0.02)),
      (42, (-0.16, -0.36, 1.21), (0.33, -0.37, 1.30), UP),
      (45, (-0.10, -0.28, 1.11), (0.31, -0.38, 1.00), UP),
      (48, (-0.10, -0.28, 1.11), (0.31, -0.38, 1.00), UP)]

CLIPS = {
    'Attack': {   # SHOT 1: crisp two-handed launcher kickback & muzzle pitch
        'R': {'offset': atk_off, 'full': 0.04},
        'L': {'offset': atk_off, 'full': 0.04},
        'hand_R': 'world', 'hand_L': 'world',
        'world_rot_R': atk_rot, 'world_rot_L': atk_rot,
        'tw_max': 80, 'wrist_max': 54, 'hand_smooth': 1.0,
    },
    'Ability': {   # Overdrive: SIGNAL 36-46 (spanner raised high beside head)
        'R': path([(0, (-0.10, -0.28, 1.11)), (3, (-0.11, -0.36, 1.02)), (6, (-0.10, -0.35, 1.08)),
                   (9, (-0.28, -0.02, 0.95)), (12, (-0.43, 0.06, 0.89)), (15, (-0.41, 0.08, 0.99)),
                   (18, (-0.34, -0.10, 1.12)), (21, (-0.26, -0.42, 1.26)), (24, (-0.27, -0.43, 1.29)),
                   (27, (-0.27, -0.43, 1.29)), (30, (-0.26, -0.42, 1.26)), (33, (-0.46, -0.20, 1.72)),
                   (36, (-0.52, -0.04, 1.88)), (45, (-0.52, -0.04, 1.88)), (48, (-0.40, -0.32, 1.50)),
                   (51, (-0.33, -0.04, 1.10)), (54, (-0.42, 0.05, 0.94)), (57, (-0.32, 0.00, 0.93)),
                   (60, (-0.13, -0.38, 1.03)), (63, (-0.16, -0.34, 1.02)), (66, (-0.10, -0.28, 1.11)),
                   (68, (-0.10, -0.28, 1.11))], PR, PRH),
        'L': path([(0, (0.31, -0.38, 1.00)), (6, (0.38, -0.32, 1.20)), (12, (0.44, -0.12, 1.18)),
                   (18, (0.42, -0.16, 1.18)), (30, (0.42, -0.16, 1.18)), (36, (0.40, -0.18, 1.18)),
                   (48, (0.42, -0.16, 1.18)), (54, (0.44, -0.12, 1.18)), (60, (0.18, -0.46, 1.32)),
                   (66, (0.31, -0.38, 1.00)), (68, (0.31, -0.38, 1.00))], PL, PLH),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
    'Cheer': {
        'R': both(CH, 'R'),
        'L': both(CH, 'L'),
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
}
