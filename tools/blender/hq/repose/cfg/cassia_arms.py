# Cassia (Classical hero): gladius (R) and round shield (L) re-authored with smooth non-collapsed arm arcs,
# forearm twist sharing (tw_max=80), and clamped wrist swing (wrist_max=48) preserving the artist-authored blade
# and eagle-shield orientations. Eliminates Ability/Cheer/Idle's 98-124 deg wrist folds and 179 deg wrist twist,
# Attack.R's 101 deg forearm snap, and Cheer.L's 148 deg collapsed shield elbow.
import math
from mathutils import Vector as V

HERO = 'cassia'
TW_MAX = 80
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.295, 0.060, 1.360), L (+0.295, 0.060, 1.360), Lu=0.315, Lf=0.276 (tot=0.591)
STANCE_R = V((-0.26, -0.27, 1.19))
STANCE_POLE_R = V((-0.80, 0.00, 1.10))
THRUST_R = V((-0.14, -0.50, 1.36))
THRUST_POLE_R = V((-0.78, -0.10, 1.24))
ORDER_R = V((-0.54, -0.16, 1.84))
ORDER_POLE_R = V((-0.96, 0.10, 1.60))
HIGH_R = V((-0.54, -0.04, 1.88))
HIGH_POLE_R = V((-0.96, 0.16, 1.62))
CHARGE_R = V((-0.34, -0.12, 1.17))
CHARGE_POLE_R = V((-0.84, 0.10, 1.10))
IDLE_R = V((-0.36, -0.18, 0.94))
IDLE_POLE_R = V((-0.80, 0.16, 1.04))

SHIELD_COMBAT = V((0.26, -0.22, 1.16))
SHIELD_POLE = V((0.78, 0.06, 1.10))
SHIELD_SLAM = V((0.34, -0.32, 1.16))
SHIELD_HIGH = V((0.46, -0.10, 1.56))
SHIELD_HIGH_POLE = V((0.88, 0.08, 1.36))
SHIELD_IDLE = V((0.36, 0.02, 0.90))
SHIELD_IDLE_POLE = V((0.80, 0.22, 1.04))


def combat_r(f, n=40):
    return STANCE_R + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), STANCE_POLE_R


def combat_l(f, n=40):
    return SHIELD_COMBAT + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), SHIELD_POLE


def idle_l(f, n=120):
    return SHIELD_IDLE + V((0, 0.015 * math.sin(2 * math.pi * f / n), 0)), SHIELD_IDLE_POLE


CLIPS = {
    'Combat': {
        'R': combat_r,
        'L': combat_l,
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
    'Attack': {   # gladius thrust at frame 6 (ATTACK_FRAME 6): smooth cock -> reach -> recover
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (2, V((-0.32, -0.22, 1.20)), STANCE_POLE_R),
              (4, V((-0.26, -0.36, 1.28)), V((-0.80, -0.04, 1.18))),
              (6, THRUST_R, THRUST_POLE_R),
              (10, THRUST_R + V((0, -0.01, -0.01)), THRUST_POLE_R),
              (14, V((-0.20, -0.42, 1.28)), V((-0.78, -0.04, 1.16))),
              (18, V((-0.24, -0.32, 1.22)), STANCE_POLE_R),
              (21, STANCE_R, STANCE_POLE_R)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (6, V((0.28, -0.28, 1.22)), SHIELD_POLE),
              (12, V((0.28, -0.26, 1.20)), SHIELD_POLE),
              (21, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
    },
    'Ability': {   # Shield Charge: ORDER 12 (gladius raised beside helmet), SLAM 31 (charge behind shield)
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (3, V((-0.36, -0.25, 1.38)), STANCE_POLE_R),
              (6, V((-0.46, -0.22, 1.62)), ORDER_POLE_R),
              (10, ORDER_R, ORDER_POLE_R),
              (18, ORDER_R, ORDER_POLE_R),
              (22, V((-0.40, -0.18, 1.44)), STANCE_POLE_R),
              (26, CHARGE_R, CHARGE_POLE_R),
              (39, CHARGE_R, CHARGE_POLE_R),
              (46, V((-0.30, -0.20, 1.18)), STANCE_POLE_R),
              (52, STANCE_R, STANCE_POLE_R)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (12, V((0.24, -0.20, 1.12)), SHIELD_POLE),
              (22, V((0.26, -0.18, 1.14)), SHIELD_POLE),
              (31, SHIELD_SLAM, SHIELD_POLE),
              (39, SHIELD_SLAM, SHIELD_POLE),
              (46, V((0.28, -0.26, 1.16)), SHIELD_POLE),
              (52, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
    },
    'Cheer': {
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (3, V((-0.42, -0.16, 1.58)), ORDER_POLE_R),
              (6, HIGH_R, HIGH_POLE_R),
              (33, HIGH_R, HIGH_POLE_R),
              (36, V((-0.42, -0.14, 1.60)), ORDER_POLE_R),
              (40, STANCE_R, STANCE_POLE_R)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (6, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (14, SHIELD_HIGH + V((0, 0, -0.04)), SHIELD_HIGH_POLE),
              (24, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (33, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (40, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
    },
    'Idle': {   # relaxed stance with brief gladius check/flourish at 72-84
        'R': [(0, IDLE_R, IDLE_POLE_R),
              (60, IDLE_R, IDLE_POLE_R),
              (66, V((-0.32, -0.32, 1.16)), STANCE_POLE_R),
              (72, V((-0.25, -0.43, 1.37)), V((-0.80, -0.06, 1.22))),
              (84, V((-0.24, -0.43, 1.37)), V((-0.80, -0.06, 1.22))),
              (90, V((-0.30, -0.30, 1.14)), STANCE_POLE_R),
              (96, IDLE_R, IDLE_POLE_R),
              (120, IDLE_R, IDLE_POLE_R)],
        'L': idle_l,
        'hand_R': 'world', 'hand_L': 'world',
        'tw_max': 80, 'wrist_max': 48, 'hand_smooth': 1.5,
        'loop': True,
    },
}
