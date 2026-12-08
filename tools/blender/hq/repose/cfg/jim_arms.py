# Big Jim (Industrial hero): weighty two-handed sledgehammer swing (Attack HIT 7, Ability SLAM 25)
# with aim mode on maul (R) and synchronized two-hand shaft grip on L so hands never slip off the handle.
import math
from mathutils import Vector as V

HERO = 'jim'
AXIS_R = V((0.057, -0.967, 0.249))
TW_MAX = 110
TW_RATE = 28
WRIST_MAX = 65
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.355, 0.070, 1.360), L (+0.355, 0.070, 1.360), Lu=0.342, Lf=0.289 (tot=0.631)
PR = V((-0.92, 0.10, 1.18))
PL = V((0.92, 0.10, 1.18))
PRH = V((-1.00, 0.10, 1.72))
PLH = V((1.00, 0.10, 1.72))

# Shaft grip offset from hand.R along maul axis (~0.24 m up the handle toward the head)
GRIP_LEN = 0.24


def two_hand_clip(r_keys, aim_keys):
    """Build synchronized (R_path, L_path, hand_R_aim) so left hand stays locked GRIP_LEN up the maul handle."""
    def interp_v(keys, f):
        if f <= keys[0][0]:
            return V(keys[0][1])
        if f >= keys[-1][0]:
            return V(keys[-1][1])
        for i in range(len(keys) - 1):
            f0, v0 = keys[i]
            f1, v1 = keys[i + 1]
            if f0 <= f <= f1:
                t = (f - f0) / max(f1 - f0, 1e-6)
                return V(v0).lerp(V(v1), t)
        return V(keys[-1][1])

    r_out, l_out = [], []
    for f, wr in r_keys:
        wr = V(wr)
        d = interp_v(aim_keys, f).normalized()
        wl = wr + d * GRIP_LEN
        r_out.append((f, wr, PRH if wr.z > 1.58 else PR))
        l_out.append((f, wl, PLH if wl.z > 1.58 else PL))
    aim_out = [(f, V(d).normalized(), None) for f, d in aim_keys]
    return r_out, l_out, aim_out


# Attack (HIT 7): ready low-front -> centered overhead windup -> heavy forward-downward slam -> weighty lift back
ATK_R, ATK_L, ATK_AIM = two_hand_clip(
    [(0, (-0.08, -0.36, 1.14)), (2, (-0.12, -0.26, 1.40)), (4, (-0.08, -0.16, 1.56)),
     (6, (-0.10, -0.40, 1.42)), (7, (-0.10, -0.46, 1.10)), (10, (-0.10, -0.45, 1.08)),
     (13, (-0.10, -0.40, 1.12)), (16, (-0.08, -0.36, 1.14))],
    [(0, (0.22, -0.45, 0.87)), (2, (0.24, -0.18, 0.95)), (4, (0.28, 0.22, 0.93)),
     (6, (0.14, -0.82, 0.56)), (7, (0.12, -0.88, -0.46)), (10, (0.12, -0.88, -0.46)),
     (13, (0.18, -0.68, 0.71)), (16, (0.22, -0.45, 0.87))]
)

# Ability (SLAM 25): big railway spike-driving overhead windup -> massive ground slam -> heavy hold -> lift
AB_R, AB_L, AB_AIM = two_hand_clip(
    [(0, (-0.08, -0.36, 1.14)), (6, (-0.10, -0.38, 1.10)), (12, (-0.12, -0.30, 1.38)),
     (18, (-0.08, -0.14, 1.58)), (22, (-0.06, -0.20, 1.60)), (25, (-0.08, -0.46, 1.06)),
     (36, (-0.08, -0.46, 1.06)), (44, (-0.10, -0.42, 1.16)), (54, (-0.10, -0.38, 1.12)),
     (66, (-0.08, -0.36, 1.14))],
    [(0, (0.22, -0.45, 0.87)), (6, (0.22, -0.45, 0.87)), (12, (0.22, -0.24, 0.95)),
     (18, (0.26, 0.25, 0.93)), (22, (0.24, 0.10, 0.96)), (25, (0.12, -0.88, -0.46)),
     (36, (0.12, -0.88, -0.46)), (46, (0.18, -0.66, 0.73)), (66, (0.22, -0.45, 0.87))]
)

# Combat loop matching Attack/Ability f=0 cleanly
COMBAT_R, COMBAT_L, COMBAT_AIM = two_hand_clip(
    [(0, (-0.08, -0.36, 1.14)), (20, (-0.08, -0.36, 1.16)), (40, (-0.08, -0.36, 1.14))],
    [(0, (0.22, -0.45, 0.87)), (40, (0.22, -0.45, 0.87))]
)

# Cheer: hoist maul overhead horizontally with both hands
CH_R = [(f, V(w), PRH if w[2] > 1.58 else PR) for f, w in [
    (0, (-0.12, -0.38, 1.14)), (4, (-0.26, -0.42, 1.44)), (8, (-0.28, -0.14, 1.84)),
    (12, (-0.30, -0.06, 1.96)), (20, (-0.30, -0.06, 1.88)), (28, (-0.30, -0.06, 1.96)),
    (36, (-0.30, -0.06, 1.88)), (40, (-0.28, -0.14, 1.84)), (44, (-0.26, -0.42, 1.44)),
    (48, (-0.12, -0.38, 1.14))]]
CH_L = [(f, V(w), PLH if w[2] > 1.58 else PL) for f, w in [
    (0, (-0.08, -0.49, 1.35)), (4, (-0.04, -0.28, 1.66)), (8, (0.24, -0.14, 1.90)),
    (12, (0.28, -0.08, 1.96)), (20, (0.28, -0.08, 1.88)), (28, (0.28, -0.08, 1.96)),
    (36, (0.28, -0.08, 1.88)), (40, (0.24, -0.14, 1.90)), (44, (-0.04, -0.28, 1.66)),
    (48, (-0.08, -0.49, 1.35))]]

CLIPS = {
    'Combat': {
        'R': COMBAT_R, 'L': COMBAT_L,
        'hand_R': COMBAT_AIM, 'hand_L': 'straight',
        'loop': True,
    },
    'Attack': {
        'R': ATK_R, 'L': ATK_L,
        'hand_R': ATK_AIM, 'hand_L': 'straight',
    },
    'Ability': {
        'R': AB_R, 'L': AB_L,
        'hand_R': AB_AIM, 'hand_L': 'straight',
    },
    'Cheer': {
        'R': CH_R, 'L': CH_L,
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 2.0,
    },
}
