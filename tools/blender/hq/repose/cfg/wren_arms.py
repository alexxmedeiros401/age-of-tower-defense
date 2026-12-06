# Wren (Medieval hero): preserves Combat's clean bow draw and all arrow/bowstring alignments while clamping the
# 156-173 deg backwards right-wrist folds and 91-100 deg left-wrist folds in Attack/Ability (wrist_max=45), and
# re-authoring Cheer (both arms) and Idle.L with straight wrists + smooth twist to fix Cheer.L's 146 deg collapsed
# elbow, 125 deg wrist fold, 109 deg forearm snap, Cheer.R's 118 deg hand flip, and Idle.L's 118 deg wrist fold.
import math
from mathutils import Vector as V

HERO = 'wren'
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

AXIS_R = (-0.002, -0.984, 0.18)          # the arrow, nock -> tip (rest)
DRAW = V((-0.20, -0.30, 1.42))
DRAW_POLE = V((-0.65, 0.05, 1.60))
BOW_POLE = V((0.92, 0.10, 1.38))
BOW_HI_POLE = V((0.95, 0.10, 1.55))
ARROW = {'axis': AXIS_R, 'at': 'hand.L', 'offset': (0, 0.06, 0), 'w': 'auto'}
STRING = {'string_top': 'R', 'string_bot': 'R'}

IDLE_R = V((-0.14, -0.24, 0.98))
IDLE_POLE_R = V((-0.70, 0.20, 1.05))
IDLE_L = V((0.36, -0.14, 1.00))
IDLE_POLE_L = V((0.84, 0.22, 1.06))


def shifted(keys):
    # the shipped wrist path, its drawn end moved from the chin to DRAW
    chin = V((-0.03, -0.15, 1.51))
    out = []
    for f, w in keys:
        w = V(w)
        k = max(0.0, 1.0 - (w - chin).length / 0.25)
        w = w + (DRAW - chin) * k
        k2 = max(0.0, min(1.0, (w.x + 0.12) / 0.2))
        out.append((f, w + V((0, -0.16, -0.28)) * k2, DRAW_POLE))
    return out


def idle_l(f, n=120):
    return IDLE_L + V((0, 0.015 * math.sin(2 * math.pi * f / n), 0)), IDLE_POLE_L


CLIPS = {
    'Attack': {   # RELEASE 1, quiver grab, nock, drawn by 18; clamped wrist_max=45 eliminates 157 deg folds
        'R': shifted([(0, (-0.03, -0.15, 1.51)), (3, (-0.16, -0.14, 1.49)), (6, (-0.26, -0.36, 1.34)),
                      (9, (-0.17, -0.49, 1.50)), (12, (0.20, -0.25, 1.42)), (15, (0.11, -0.22, 1.47)),
                      (18, (-0.03, -0.15, 1.51))]),
        'L': [(0, V((0.70, -0.34, 1.47)), BOW_POLE),
              (3, V((0.70, -0.34, 1.47)), BOW_POLE),
              (6, V((0.56, -0.28, 1.44)), BOW_POLE),
              (9, V((0.43, -0.23, 1.42)), BOW_POLE),
              (12, V((0.43, -0.23, 1.42)), BOW_POLE),
              (15, V((0.56, -0.28, 1.44)), BOW_POLE),
              (18, V((0.70, -0.34, 1.47)), BOW_POLE)],
        'hand_R': 'world', 'hand_L': 'world',
        'wrist_max_R': 45, 'wrist_max_L': 45,
        'hand_smooth': 1.5, 'aim_fix_R': ARROW, 'follow_tail': STRING,
    },
    'Ability': {   # Arrow Rain: three volleys (9, 25, 41) with raised bow; clamped wrist_max=45 eliminates 173 deg folds
        'R': shifted([(0, (-0.03, -0.15, 1.51)), (3, (-0.03, -0.15, 1.49)), (6, (-0.01, -0.16, 1.44)),
                      (9, (-0.03, -0.19, 1.37)), (12, (-0.18, -0.22, 1.31)), (15, (-0.21, -0.41, 1.25)),
                      (18, (-0.09, -0.48, 1.50)), (21, (0.09, -0.22, 1.47)), (24, (-0.01, -0.17, 1.43)),
                      (27, (-0.05, -0.19, 1.33)), (30, (-0.27, -0.37, 1.31)), (33, (-0.17, -0.50, 1.49)),
                      (36, (0.11, -0.23, 1.48)), (39, (0.01, -0.18, 1.44)), (42, (-0.04, -0.19, 1.35)),
                      (45, (-0.33, -0.29, 1.34)), (48, (-0.17, -0.51, 1.40)), (51, (0.10, -0.37, 1.47)),
                      (54, (0.10, -0.21, 1.47)), (57, (-0.03, -0.15, 1.51)), (62, (-0.03, -0.15, 1.51))]),
        'L': [(f, V(w) + V((0.14, 0.04, -0.02)) * k, BOW_HI_POLE) for f, w, k in [
              (0, (0.70, -0.34, 1.47), 0), (3, (0.65, -0.31, 1.64), 0.3), (6, (0.48, -0.24, 1.84), 1),
              (9, (0.41, -0.22, 1.88), 1), (12, (0.40, -0.22, 1.85), 1), (15, (0.31, -0.18, 1.71), 1),
              (18, (0.28, -0.18, 1.60), 1), (21, (0.30, -0.18, 1.65), 1), (24, (0.42, -0.22, 1.88), 1),
              (27, (0.42, -0.22, 1.88), 1), (30, (0.33, -0.19, 1.73), 1), (33, (0.28, -0.18, 1.60), 1),
              (36, (0.28, -0.18, 1.60), 1), (39, (0.39, -0.21, 1.83), 1), (42, (0.41, -0.22, 1.89), 1),
              (45, (0.38, -0.21, 1.78), 1), (48, (0.35, -0.19, 1.62), 1), (51, (0.37, -0.20, 1.52), 0.7),
              (54, (0.55, -0.28, 1.49), 0.3), (57, (0.70, -0.34, 1.47), 0), (62, (0.70, -0.34, 1.47), 0)]],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max_R': 45, 'wrist_max_L': 45,
        'hand_smooth': 1.5,
        'hand_slerp_R': [(14, 21), (29, 36), (45, 53)],
        'aim_fix_R': ARROW, 'follow_tail': STRING, 'blend_L': (2, 2),
    },
    'Cheer': {   # bow hoisted cleanly out at her left, right fist pumps smoothly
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
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
        'loop': True,
    },
}
