# Cassia (Classical hero): gladius (R) aimed cleanly with aim mode for a crisp Roman forward thrust (THRUST 6)
# and skyward ORDER raise (12), plus braced eagle-shield (L).
import math
from mathutils import Vector as V

HERO = 'cassia'
AXIS_R = V((-0.089, -0.996, 0.019))
TW_MAX = 110
TW_RATE = 28
WRIST_MAX = 65
PSI_MAX = 30
PSI_RATE = 6

# Shoulders: R (-0.295, 0.060, 1.360), L (+0.295, 0.060, 1.360), Lu=0.315, Lf=0.276 (tot=0.591)
STANCE_R = V((-0.34, -0.24, 1.20))
STANCE_POLE_R = V((-0.84, 0.06, 1.12))
COIL_R = V((-0.44, -0.08, 1.18))
COIL_POLE_R = V((-0.88, 0.18, 1.12))
THRUST_R = V((-0.18, -0.58, 1.38))
THRUST_POLE_R = V((-0.82, -0.12, 1.28))
ORDER_R = V((-0.54, -0.14, 1.84))
ORDER_POLE_R = V((-0.96, 0.10, 1.60))
HIGH_R = V((-0.54, -0.04, 1.88))
HIGH_POLE_R = V((-0.96, 0.16, 1.62))
CHARGE_R = V((-0.38, -0.12, 1.18))
CHARGE_POLE_R = V((-0.86, 0.12, 1.12))
IDLE_R = V((-0.38, -0.16, 0.98))
IDLE_POLE_R = V((-0.82, 0.18, 1.06))

SHIELD_COMBAT = V((0.28, -0.24, 1.18))
SHIELD_POLE = V((0.78, 0.06, 1.12))
SHIELD_SLAM = V((0.30, -0.44, 1.22))
SHIELD_HIGH = V((0.46, -0.10, 1.56))
SHIELD_HIGH_POLE = V((0.88, 0.08, 1.36))
SHIELD_IDLE = V((0.36, 0.02, 0.90))
SHIELD_IDLE_POLE = V((0.80, 0.22, 1.04))

AIM_STANCE = V((0.0, -0.94, 0.34))
AIM_THRUST = V((0.0, -0.99, 0.08))
AIM_UP = V((0.0, -0.14, 0.99))
AIM_IDLE = V((0.0, -0.65, -0.76))


def combat_r(f, n=40):
    return STANCE_R + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), STANCE_POLE_R


def combat_l(f, n=40):
    return SHIELD_COMBAT + V((0, 0, 0.008 * math.sin(2 * math.pi * f / n))), SHIELD_POLE


def idle_l(f, n=120):
    return SHIELD_IDLE + V((0, 0.015 * math.sin(2 * math.pi * f / n), 0)), SHIELD_IDLE_POLE


CLIPS = {
    'Combat': {
        'R': combat_r,
        'hand_R': [(0, AIM_STANCE, None), (40, AIM_STANCE, None)],
        'L': combat_l,
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
        'loop': True,
    },
    'Attack': {   # Roman gladius thrust (THRUST 6): crisp hip pullback -> full forward lunge -> smooth recovery
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (2, COIL_R, COIL_POLE_R),
              (4, V((-0.30, -0.38, 1.28)), V((-0.82, -0.04, 1.20))),
              (6, THRUST_R, THRUST_POLE_R),
              (9, THRUST_R + V((0.02, -0.02, -0.01)), THRUST_POLE_R),
              (14, V((-0.26, -0.40, 1.26)), V((-0.82, -0.04, 1.18))),
              (18, V((-0.30, -0.30, 1.22)), STANCE_POLE_R),
              (21, STANCE_R, STANCE_POLE_R)],
        'hand_R': [(0, AIM_STANCE, None),
                   (2, V((0.0, -0.96, 0.28)), None),
                   (6, AIM_THRUST, None),
                   (9, AIM_THRUST, None),
                   (16, AIM_STANCE, None),
                   (21, AIM_STANCE, None)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (2, V((0.24, -0.30, 1.20)), SHIELD_POLE),
              (6, V((0.38, -0.18, 1.16)), SHIELD_POLE),
              (12, V((0.34, -0.22, 1.18)), SHIELD_POLE),
              (21, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
    },
    'Ability': {   # Shield Charge: ORDER 12 (gladius raised straight skyward), SLAM 31 (shield bash forward)
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (3, V((-0.40, -0.24, 1.40)), STANCE_POLE_R),
              (6, V((-0.48, -0.20, 1.64)), ORDER_POLE_R),
              (10, ORDER_R, ORDER_POLE_R),
              (18, ORDER_R, ORDER_POLE_R),
              (22, V((-0.44, -0.18, 1.44)), STANCE_POLE_R),
              (26, CHARGE_R, CHARGE_POLE_R),
              (39, CHARGE_R, CHARGE_POLE_R),
              (46, V((-0.36, -0.20, 1.18)), STANCE_POLE_R),
              (52, STANCE_R, STANCE_POLE_R)],
        'hand_R': [(0, AIM_STANCE, None),
                   (10, AIM_UP, None),
                   (18, AIM_UP, None),
                   (26, AIM_STANCE, None),
                   (39, AIM_STANCE, None),
                   (52, AIM_STANCE, None)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (12, V((0.26, -0.20, 1.14)), SHIELD_POLE),
              (22, V((0.28, -0.16, 1.14)), SHIELD_POLE),
              (31, SHIELD_SLAM, SHIELD_POLE),
              (39, SHIELD_SLAM, SHIELD_POLE),
              (46, V((0.28, -0.26, 1.18)), SHIELD_POLE),
              (52, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
    },
    'Cheer': {
        'R': [(0, STANCE_R, STANCE_POLE_R),
              (3, V((-0.44, -0.16, 1.58)), ORDER_POLE_R),
              (6, HIGH_R, HIGH_POLE_R),
              (33, HIGH_R, HIGH_POLE_R),
              (36, V((-0.44, -0.14, 1.60)), ORDER_POLE_R),
              (40, STANCE_R, STANCE_POLE_R)],
        'hand_R': [(0, AIM_STANCE, None), (6, AIM_UP, None), (33, AIM_UP, None), (40, AIM_STANCE, None)],
        'L': [(0, SHIELD_COMBAT, SHIELD_POLE),
              (6, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (14, SHIELD_HIGH + V((0, 0, -0.04)), SHIELD_HIGH_POLE),
              (24, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (33, SHIELD_HIGH, SHIELD_HIGH_POLE),
              (40, SHIELD_COMBAT, SHIELD_POLE)],
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 2.0,
    },
    'Idle': {
        'R': lambda f: (IDLE_R + V((0, 0.01 * math.sin(2 * math.pi * f / 120), 0)), IDLE_POLE_R),
        'hand_R': [(0, AIM_IDLE, None), (120, AIM_IDLE, None)],
        'L': idle_l,
        'hand_L': 'world', 'tw_max_L': 80, 'wrist_max_L': 48, 'hand_smooth_L': 1.5,
        'loop': True,
    },
}
