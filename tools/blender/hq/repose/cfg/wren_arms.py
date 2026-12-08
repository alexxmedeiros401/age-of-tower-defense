# Wren (Medieval hero): clean archery form — bow arm extended forward-left well clear of her face on Attack & Ability,
# right draw hand pulls cleanly beside her right cheek with crisp release recoil, preserving arrow aim & bowstring.
import math
from mathutils import Vector as V

HERO = 'wren'
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

AXIS_R = (-0.002, -0.984, 0.18)          # the arrow, nock -> tip (rest)
DRAW = V((-0.24, -0.26, 1.44))           # cleanly to the right of her cheek (never clipping face!)
DRAW_POLE = V((-0.74, 0.08, 1.56))
BOW_POLE = V((0.92, 0.06, 1.38))
BOW_HI_POLE = V((0.96, 0.02, 1.58))
ARROW = {'axis': AXIS_R, 'at': 'hand.L', 'offset': (0, 0.06, 0), 'w': 'auto'}
STRING = {'string_top': 'R', 'string_bot': 'R'}

IDLE_R = V((-0.14, -0.24, 0.98))
IDLE_POLE_R = V((-0.70, 0.20, 1.05))
IDLE_L = V((0.36, -0.14, 1.00))
IDLE_POLE_L = V((0.84, 0.22, 1.06))


def shifted(keys):
    # Move drawn anchor out beside her right cheek & keep forward-nock clear of her chest/face
    chin = V((-0.03, -0.15, 1.51))
    out = []
    for f, w in keys:
        w = V(w)
        k = max(0.0, 1.0 - (w - chin).length / 0.26)
        w = w + (DRAW - chin) * k
        k2 = max(0.0, min(1.0, (w.x + 0.10) / 0.22))
        out.append((f, w + V((0, -0.18, -0.24)) * k2, DRAW_POLE))
    return out


def idle_l(f, n=120):
    return IDLE_L + V((0, 0.015 * math.sin(2 * math.pi * f / n), 0)), IDLE_POLE_L


CLIPS = {
    'Attack': {   # RELEASE 1 -> crisp draw-hand recoil -> quiver grab -> nock -> clean draw by 18
        'R': shifted([(0, (-0.03, -0.15, 1.51)), (2, (-0.28, -0.06, 1.48)), (4, (-0.30, -0.10, 1.44)),
                      (6, (-0.30, -0.34, 1.34)), (9, (-0.20, -0.50, 1.46)),
                      (12, (0.18, -0.28, 1.40)), (15, (0.08, -0.24, 1.46)),
                      (18, (-0.03, -0.15, 1.51))]),
        'L': [(0, V((0.66, -0.42, 1.47)), BOW_POLE),
              (3, V((0.66, -0.44, 1.48)), BOW_POLE),
              (6, V((0.56, -0.36, 1.44)), BOW_POLE),
              (9, V((0.46, -0.32, 1.42)), BOW_POLE),
              (12, V((0.46, -0.32, 1.42)), BOW_POLE),
              (15, V((0.56, -0.36, 1.44)), BOW_POLE),
              (18, V((0.66, -0.42, 1.47)), BOW_POLE)],
        'hand_R': 'world', 'hand_L': 'world',
        'wrist_max_R': 52, 'wrist_max_L': 50,
        'hand_smooth': 1.5, 'aim_fix_R': ARROW, 'follow_tail': STRING,
    },
    'Ability': {   # Arrow Rain: three volleys (9, 25, 41) with bow pushed forward-up WELL CLEAR of her face!
        'R': shifted([(0, (-0.03, -0.15, 1.51)), (3, (-0.06, -0.16, 1.49)), (6, (-0.08, -0.18, 1.44)),
                      (9, (-0.12, -0.22, 1.38)), (12, (-0.24, -0.18, 1.34)), (15, (-0.26, -0.40, 1.28)),
                      (18, (-0.14, -0.48, 1.48)), (21, (0.06, -0.26, 1.46)), (24, (-0.06, -0.20, 1.43)),
                      (27, (-0.12, -0.22, 1.35)), (30, (-0.28, -0.34, 1.32)), (33, (-0.18, -0.50, 1.48)),
                      (36, (0.08, -0.28, 1.46)), (39, (-0.05, -0.20, 1.44)), (42, (-0.12, -0.22, 1.36)),
                      (45, (-0.34, -0.26, 1.34)), (48, (-0.22, -0.48, 1.40)), (51, (0.04, -0.38, 1.46)),
                      (54, (0.04, -0.26, 1.46)), (57, (-0.03, -0.15, 1.51)), (62, (-0.03, -0.15, 1.51))]),
        'L': [(f, V(w) + V((0.18, -0.18, -0.04)) * k, BOW_HI_POLE) for f, w, k in [
              (0, (0.66, -0.42, 1.47), 0), (3, (0.60, -0.38, 1.62), 0.35), (6, (0.46, -0.34, 1.80), 1),
              (9, (0.40, -0.34, 1.84), 1), (12, (0.40, -0.34, 1.82), 1), (15, (0.36, -0.32, 1.70), 1),
              (18, (0.34, -0.32, 1.62), 1), (21, (0.36, -0.32, 1.66), 1), (24, (0.42, -0.34, 1.84), 1),
              (27, (0.42, -0.34, 1.84), 1), (30, (0.36, -0.32, 1.72), 1), (33, (0.34, -0.32, 1.62), 1),
              (36, (0.34, -0.32, 1.62), 1), (39, (0.40, -0.34, 1.80), 1), (42, (0.42, -0.34, 1.85), 1),
              (45, (0.38, -0.34, 1.76), 1), (48, (0.36, -0.34, 1.62), 1), (51, (0.38, -0.34, 1.54), 0.7),
              (54, (0.54, -0.38, 1.50), 0.3), (57, (0.66, -0.42, 1.47), 0), (62, (0.66, -0.42, 1.47), 0)]],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max_R': 52, 'wrist_max_L': 50,
        'hand_smooth': 1.5,
        'hand_slerp_R': [(14, 21), (29, 36), (45, 53)],
        'aim_fix_R': ARROW, 'follow_tail': STRING, 'blend_L': (2, 2),
    },
    'Cheer': {
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (4, V((-0.44, -0.18, 1.36)), V((-0.86, 0.14, 1.24))),
              (8, V((-0.50, -0.12, 1.74)), V((-0.92, 0.12, 1.46))),
              (16, V((-0.48, -0.14, 1.46)), V((-0.90, 0.14, 1.28))),
              (24, V((-0.50, -0.12, 1.74)), V((-0.92, 0.12, 1.46))),
              (32, V((-0.48, -0.14, 1.46)), V((-0.90, 0.14, 1.28))),
              (36, V((-0.36, -0.20, 1.24)), V((-0.82, 0.16, 1.14))),
              (40, IDLE_R, IDLE_POLE_R)],
        'hand_R': 'straight',
        'L': [(0, IDLE_L, IDLE_POLE_L),
              (4, V((0.46, -0.02, 1.46)), V((0.90, 0.16, 1.32))),
              (8, V((0.52, -0.02, 1.88)), V((0.96, 0.14, 1.62))),
              (32, V((0.52, -0.02, 1.88)), V((0.96, 0.14, 1.62))),
              (36, V((0.46, -0.02, 1.46)), V((0.90, 0.16, 1.32))),
              (40, IDLE_L, IDLE_POLE_L)],
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 2.0,
        'hand_slerp_L': [(0, 8), (32, 40)],
    },
    'Idle': {
        'L': idle_l,
        'hand_L': 'straight',
        'loop': True,
    },
}
