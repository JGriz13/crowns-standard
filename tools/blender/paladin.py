"""Builds the Paladin's gear. Run from the project folder:
  blender --background --python tools/blender/paladin.py            (full quality)
  blender --background --python tools/blender/paladin.py -- 512 4   (quick draft: texture size, samples)
Writes assets/models/paladin/paladin.glb and its textures, plus an editable tools/blender/paladin.blend.
"""
import sys, os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from forge import *
import forge

ROOT = os.path.dirname(os.path.dirname(HERE))
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SIZE = int(args[0]) if args else 2048
SAMPLES = int(args[1]) if len(args) > 1 else 48
random.seed(7)
forge.APART = ("tasset", "poleyn", "knee", "couter", "feather", "tab")

body = Body(os.path.join(ROOT, "assets/models/heroes"), "Superhero_Male_FullBody", "Male_Ranger", ["Legs", "Arms", "Boots"])
rad = math.radians


# --- How parts follow the skeleton -----------------------------------------

def legs(p):
    l = clamp(0.5 + p.x / 0.26)
    if p.y > 0.6:
        k = smooth(0.98, 0.6, p.y)
        return {"pelvis": 1 - k, "thigh_l": k * l, "thigh_r": k * (1 - l)}
    c = smooth(0.6, 0.35, p.y) * 0.75
    return {"thigh_l": l * (1 - c), "thigh_r": (1 - l) * (1 - c), "calf_l": l * c, "calf_r": (1 - l) * c}

def chest(p):
    k = smooth(1.05, 1.28, p.y)
    return {"spine_03": k, "spine_01": 1 - k}

def arm(p):
    if p.x < 0.3:
        k = smooth(0.16, 0.26, p.x)
        return {"spine_03": 1 - k, "upperarm_l": k}
    k = smooth(0.42, 0.5, p.x)
    return {"upperarm_l": 1 - k, "lowerarm_l": k}

HEAD = {"Head": 1.0}

def around_y(a): return V((math.sin(rad(a)), 0, math.cos(rad(a))))     # 0 = front, 90 = left
def around_x(a): return V((0, math.cos(rad(a)), math.sin(rad(a))))     # 0 = up (outer side of a lowered arm), 90 = front
def from_axis(x=0.0, z=0.0): return lambda p: V((p.x - x, 0, p.z - z))


# --- Torso -----------------------------------------------------------------

torso = lambda y: V((0, y, -0.015))
side = lambda lim: (lambda v, a: lim / max(abs(math.sin(rad(a))), 0.25))

# Mail shirt under everything.
fitted("mail", lambda v, a: torso(lerp(0.96, 1.50, v)), around_y, 0, 360, 48, 18, lambda v, a: 0.007, body.inside, "mail",
       closed=True, limit=side(0.205), blur=2, weights=chest)

def breast_top(a): return 1.462 - 0.125 * smooth(38, 88, abs(a))
def breast_shape(v, a):
    keel = 0.020 * bell(a, 13) * math.sin(math.pi * clamp(v * 1.05)) ** 0.7
    chest_ = 0.016 * bell(v - 0.68, 0.27) * bell(abs(a) - 30, 38)
    return 0.017 + keel + chest_
breast = fitted("breast", lambda v, a: torso(lerp(1.05, breast_top(a), v)), around_y, -97, 97, 52, 22, breast_shape, body.inside, "steel",
       limit=side(0.198), blur=8, rims=0.0085, thick=0.006, bevel=0.0015, weights=chest)
def back_top(a): return 1.475 - 0.14 * smooth(38, 88, abs(a - 180))
fitted("back", lambda v, a: torso(lerp(1.05, back_top(a), v)), around_y, 88, 272, 44, 18,
       lambda v, a: 0.014 + 0.006 * bell(abs(a - 180) - 26, 20), body.inside, "steel",
       limit=side(0.192), blur=8, rims=0.007, thick=0.006, bevel=0.0015, weights=chest)

# Plackart: a second plate over the belly, rising to a point.
def plack_top(a): return 1.135 + 0.125 * max(0.0, 1 - abs(a) / 62) ** 1.4
fitted("plackart", lambda v, a: torso(lerp(1.04, plack_top(a), v)), around_y, -84, 84, 44, 9,
       lambda v, a: 0.031 + 0.017 * bell(a, 13), body.inside, "steel",
       limit=side(0.203), blur=8, rims=0.0085, thick=0.006, bevel=0.0015, weights=chest)
for i in range(-3, 4):
    a = i * 22
    c = torso(1.068)
    d = around_y(a)
    rivet("plack_rivet", c + d * min(body.inside(c, d) + 0.036 + 0.014 * bell(a, 13), 0.2 / max(abs(d.x), 0.25)), d, 0.0075, weights=chest)

# The crown of the realm, raised on the breastplate.
def crown(w, h):
    pts = [(-0.5, 0), (0.5, 0), (0.5, 0.2), (0.62, 0.78), (0.28, 0.42), (0, 1.0), (-0.28, 0.42), (-0.62, 0.78), (-0.5, 0.2)]
    return [(x * w, y * h) for x, y in pts]
def on_breast(x, y, h):
    best = min((p for r in breast for p in r if p.z > 0), key=lambda p: (p.x - x) ** 2 + (p.y - y) ** 2)
    near = sorted((p for r in breast for p in r if p.z > 0), key=lambda p: (p.x - x) ** 2 + (p.y - y) ** 2)[:4]
    ws = [1 / ((p.x - x) ** 2 + (p.y - y) ** 2 + 1e-6) for p in near]
    return V((x, y, sum(p.z * w for p, w in zip(near, ws)) / sum(ws) + h))
relief("breast_crown", [(x, y + 1.305) for x, y in crown(0.105, 0.085)], on_breast, 0.007, "gold", weights=chest)

# Gorget: two lames and a standing collar.
neck = lambda y: V((0, y, -0.03))
def collar(name, y0, y1, r0, r1, bone, rimr=0.006):
    pts = surface(name, lambda u, v: neck(lerp(y0, y1, v)) + V((math.sin(u * math.tau) * lerp(r0, r1, v ** 0.7), 0.012 * math.cos(u * math.tau) * -1 * (1 - v), math.cos(u * math.tau) * lerp(r0, r1, v ** 0.7) * 0.95)),
                  40, 5, "steel", closed=True, out=from_axis(0, -0.03), thick=0.005, bevel=0.0015, weights=bone)
    rim(name, pts, rimr, closed=True, out=from_axis(0, -0.03), which=[1] if y1 > 1.54 else [0], weights=bone)
collar("gorget1", 1.452, 1.520, 0.162, 0.116, {"spine_03": 1.0}, 0.008)
collar("gorget2", 1.500, 1.556, 0.118, 0.102, {"spine_03": 0.5, "neck_01": 0.5})

# Mail coif, spreading over the shoulders.
fitted("coif", lambda v, a: neck(lerp(1.40, 1.50, v)), around_y, 0, 360, 36, 7, lambda v, a: 0.010, body.inside, "mail", closed=True, blur=3, limit=side(0.195), weights={"spine_03": 1.0})
surface("coif_neck", lambda u, v: neck(lerp(1.47, 1.62, v)) + V((math.sin(u * math.tau) * lerp(0.125, 0.088, smooth(0, 0.5, v)), 0, math.cos(u * math.tau) * lerp(0.115, 0.093, smooth(0, 0.5, v)) + 0.012)), 28, 8, "mail", closed=True, out=from_axis(0, -0.03),
        weights=lambda p: {"spine_03": 1 - smooth(1.47, 1.52, p.y), "neck_01": smooth(1.47, 1.52, p.y) * (1 - smooth(1.52, 1.59, p.y)), "Head": smooth(1.52, 1.59, p.y)})

# Belt with a heavy buckle.
hips = lambda y: V((0, y, -0.012))
surface("belt", lambda u, v: hips(lerp(1.028, 1.066, v)) + V((math.sin(u * math.tau) * 0.182, 0, math.cos(u * math.tau) * 0.146)), 44, 3, "leather",
        closed=True, out=from_axis(0, -0.012), thick=0.012, bevel=0.003, weights={"spine_01": 0.5, "pelvis": 0.5})
BELT = {"spine_01": 0.5, "pelvis": 0.5}
relief("buckle", [(-0.036, -0.03), (0.036, -0.03), (0.044, 0), (0.036, 0.03), (-0.036, 0.03), (-0.044, 0)], lambda x, y, h: V((x, y + 1.047, 0.136 + h)), 0.012, "gold", bevel=0.004, weights=BELT)
lathe("buckle_gem", V((0, 1.047, 0.146)), V((0, 0, 1)), [(0.019, 0), (0.019, 0.004), (0.012, 0.011), (0, 0.013)], "gem", sides=10, weights=BELT)
for i in range(12):
    a = 30 * i + 15
    rivet("stud", hips(1.047) + V((math.sin(rad(a)) * 0.182, 0, math.cos(rad(a)) * 0.146)), around_y(a), 0.008, weights=BELT)

# Fauld: overlapping hoops flaring over the hips.
def hoopw(p):
    w = legs(p)
    k = 0.6
    return {"pelvis": 1 - k + k * w.get("pelvis", 0), "thigh_l": k * w.get("thigh_l", 0), "thigh_r": k * w.get("thigh_r", 0)}
for i in range(4):
    y1, y0 = 1.035 - i * 0.045, 0.975 - i * 0.045
    rt, rb = 0.174 + i * 0.019, 0.196 + i * 0.021
    f = lambda u, v, y1=y1, y0=y0, rt=rt, rb=rb: hips(lerp(y1, y0, v)) + V((math.sin(u * math.tau) * lerp(rt, rb, v), 0, math.cos(u * math.tau) * lerp(rt, rb, v) * 0.82))
    pts = surface("fauld%d" % i, f, 52, 4, "steel", closed=True, out=from_axis(0, -0.012), thick=0.005, bevel=0.0015, weights=hoopw)
    rim("fauld%d" % i, pts, 0.0055, closed=True, out=from_axis(0, -0.012), which=[1], weights=hoopw)

# Mail skirt below the hoops.
surface("mailskirt", lambda u, v: hips(lerp(0.93, 0.70 + 0.012 * math.cos(u * math.tau * 14), v)) + V((math.sin(u * math.tau), 0, math.cos(u * math.tau) * 0.86)) * (lerp(0.208, 0.240, v) + 0.006 * v * math.sin(u * math.tau * 9)),
        84, 9, "mail", closed=True, out=from_axis(0, -0.012), thick=0.005, weights=legs)


# --- Arms (left; the right is mirrored) ------------------------------------

L = dict(mirror=True)
shoulder = V((0, 1.456, -0.066))
armfit = body.outside(0.13)
arm_at = lambda x: V((x, 1.456, -0.069))

fitted("mailsleeve", lambda v, a: arm_at(lerp(0.17, 0.50, v)), around_x, 0, 360, 24, 12, lambda v, a: 0.006, armfit, "mail", closed=True, blur=1,
       limit=lambda v, a: 0.085, weights=arm, **L)

PAUL = {"upperarm_l": 0.8, "clavicle_l": 0.2}
off_arm = lambda p: V((0, p.y - 1.456, p.z + 0.066))
def lame(name, x0, x1, prof, a0, a1, kind, w, n=26, m=7, squash=1.06, rimr=0.007, which=None, kind_at=None, droop=0.0):
    def f(u, v):
        a = lerp(a0, a1, u)
        e = abs(u - 0.5) * 2
        x = lerp(x0, x1, v) - droop * e ** 2 * v
        r = prof(v)
        return V((x, 1.456, -0.066)) + V((0, math.cos(rad(a)) * r, math.sin(rad(a)) * r * squash))
    pts = surface(name, f, n, m, kind, out=off_arm, thick=0.006, bevel=0.0018, weights=w, kind_at=kind_at, **L)
    rim(name, pts, rimr, out=off_arm, which=which, weights=w, **L)
    return pts

def cop(v):     # the big shoulder cap
    k = [(0.0, 0.082), (0.2, 0.116), (0.45, 0.139), (0.7, 0.142), (0.88, 0.134), (1.0, 0.128)]
    for (a, ra), (b, rb) in zip(k, k[1:]):
        if v <= b:
            t = (v - a) / (b - a)
            return lerp(ra, rb, t * t * (3 - 2 * t) * 0.4 + t * 0.6)
    return k[-1][1]
# Team-coloured field, framed in steel.
lame("pauldron", 0.135, 0.318, cop, -112, 112, "steel", PAUL, n=37, m=15, droop=0.03, rimr=0.0085,
     kind_at=lambda u, v: "enamel" if 0.3 < v < 0.86 and 0.16 < u < 0.84 else "steel")
for v in (0.3, 0.86):
    cord("paul_band", [V((lerp(0.135, 0.318, v) - 0.03 * (abs(u - 0.5) * 2) ** 2 * v, 1.456, -0.066)) + V((0, math.cos(rad(a)) * (cop(v) + 0.002), math.sin(rad(a)) * (cop(v) + 0.002) * 1.06))
         for u in [0.16 + 0.68 * i / 24 for i in range(25)] for a in [lerp(-112, 112, u)]], 0.0055, "gold", out=off_arm, weights=PAUL, **L)
for i in range(7):
    u = 0.2 + 0.1 * i; a = lerp(-112, 112, u); v = 0.935
    d = around_x(a)
    rivet("paul_rivet", V((lerp(0.135, 0.318, v) - 0.03 * (abs(u - 0.5) * 2) ** 2 * v, 1.456, -0.066)) + V((0, d.y * cop(v), d.z * cop(v) * 1.06)), d, 0.0075, weights=PAUL, **L)
lame("paul_lame1", 0.300, 0.352, lambda v: lerp(0.118, 0.121, v), -104, 104, "steel", {"upperarm_l": 1.0}, droop=0.02, m=4, rimr=0.006)
lame("paul_lame2", 0.336, 0.388, lambda v: lerp(0.101, 0.104, v), -98, 98, "steel", {"upperarm_l": 1.0}, droop=0.02, m=4, rimr=0.006)
lame("paul_lame3", 0.372, 0.420, lambda v: lerp(0.084, 0.086, v), -92, 92, "steel", {"upperarm_l": 1.0}, droop=0.02, m=4, rimr=0.006)
# Standing guard beside the neck.
def haute(u, v):
    a = lerp(-70, 78, u)
    h = 0.05 * math.sin(math.pi * clamp(u * 0.9 + 0.05)) ** 0.6 * v
    r = 0.104 + h
    return V((0.158 - 0.014 * v - 0.02 * v * v, 1.456 + math.cos(rad(a)) * r, -0.066 + math.sin(rad(a)) * r * 1.06))
pts = surface("haute", haute, 26, 5, "steel", out=lambda p: V((-1, 0, 0)), thick=0.006, bevel=0.0018, weights=PAUL, **L)
rim("haute", pts, 0.0065, out=off_arm, weights=PAUL, **L)

# Elbow cop with a fan.
ELBOW = {"upperarm_l": 0.5, "lowerarm_l": 0.5}
def elbow(u, v):
    a = lerp(-200, 40, u)      # wraps the back and outer side
    x = lerp(0.405, 0.522, v)
    r = 0.056 + 0.022 * math.sin(math.pi * v) ** 0.8 + 0.018 * bell(a + 90, 40) * math.sin(math.pi * v)
    return V((x, 1.456, -0.069)) + around_x(a) * r
pts = surface("couter", elbow, 30, 10, "steel", out=off_arm, thick=0.006, bevel=0.0018, weights=ELBOW, **L)
rim("couter", pts, 0.006, out=off_arm, weights=ELBOW, **L)
lathe("couter_boss", V((0.463, 1.456 + 0.074, -0.069)), V((0, 1, 0)), [(0.036, 0), (0.036, 0.004), (0.026, 0.008), (0.012, 0.009), (0.010, 0.015), (0, 0.018)], "gold", sides=16, weights=ELBOW, **L)

# Vambrace.
FORE = {"lowerarm_l": 1.0}
def vam(v, a): return 0.013 + 0.010 * (1 - v) ** 3 + 0.007 * bell(a, 16)
fitted("vambrace", lambda v, a: arm_at(lerp(0.515, 0.66, v)), around_x, 0, 360, 32, 8, vam, armfit, "steel", closed=True, blur=6,
       rims=0.006, thick=0.006, bevel=0.0018, weights=FORE, **L)
for x in (0.555, 0.615):
    d = around_x(0)
    cord("strap", [arm_at(x) + around_x(a) * (armfit(arm_at(x), around_x(a)) + 0.021) for a in range(0, 360, 15)], 0.0075, "leather", loop=True, flat=0.5, out=off_arm, weights=FORE, **L)

# Gauntlet: flared cuff, back-of-hand plates, knuckle guard.
def cuff(u, v):
    r = lerp(0.066, 0.045, v ** 0.6)
    return V((lerp(0.628, 0.715, v), 1.456, -0.066)) + V((0, math.cos(u * math.tau) * r, math.sin(u * math.tau) * r * 1.08))
pts = surface("cuff", cuff, 32, 6, "steel", closed=True, out=off_arm, thick=0.005, bevel=0.0015, weights={"lowerarm_l": 0.6, "hand_l": 0.4}, **L)
rim("cuff", pts, 0.0065, closed=True, out=off_arm, which=[0], weights={"lowerarm_l": 0.6, "hand_l": 0.4}, **L)
HAND = {"hand_l": 1.0}
for i in range(3):
    x0 = 0.712 + i * 0.026
    pts = surface("handplate%d" % i, lambda u, v: V((lerp(x0, x0 + 0.036, v), 1.452, -0.066)) + V((0, math.cos(rad(lerp(-74, 74, u))) * (0.040 - i * 0.002 + 0.003 * v), math.sin(rad(lerp(-74, 74, u))) * 0.054)),
                  14, 3, "steel", out=off_arm, thick=0.005, bevel=0.0015, weights=HAND, **L)
rim("handplate", pts, 0.005, out=off_arm, weights=HAND, **L)


# --- Legs ------------------------------------------------------------------

legfit = body.outside(0.12)
leg_at = lambda y: V((0.114, y, -0.045 if y > 0.2 else -0.055))
off_leg = from_axis(0.114, -0.045)
THIGH, CALF = {"thigh_l": 1.0}, {"calf_l": 1.0}

fitted("mailleg", lambda v, a: leg_at(lerp(0.43, 0.92, v)), around_y, 0, 360, 26, 14, lambda v, a: -0.002, legfit, "mail", closed=True, blur=1,
       weights=lambda p: {"thigh_l": smooth(0.49, 0.59, p.y), "calf_l": 1 - smooth(0.49, 0.59, p.y)}, **L)

# Tassets hanging from the fauld.
TASS = {"thigh_l": 0.92, "pelvis": 0.08}
def tass(u, v):
    a = lerp(0, 100, u)
    e = abs(u - 0.5) * 2
    y = lerp(0.885, 0.665 + 0.06 * e ** 2, v)
    r = 0.134 + 0.012 * v + 0.012 * bell(u - 0.5, 0.12)
    return V((0.112, y, -0.03)) + V((math.sin(rad(a)) * r, 0, math.cos(rad(a)) * r * 1.12))
pts = surface("tasset", tass, 17, 11, "steel", out=from_axis(0.112, -0.03), thick=0.006, bevel=0.0018, weights=TASS, **L,
              kind_at=lambda u, v: "enamel" if 0.2 < u < 0.8 and 0.25 < v < 0.8 else "steel")
rim("tasset", pts, 0.0075, out=from_axis(0.112, -0.03), weights=TASS, **L)

fitted("cuisse", lambda v, a: leg_at(lerp(0.585, 0.80, v)), around_y, -75, 165, 34, 8, lambda v, a: 0.016 + 0.008 * bell(a, 16), legfit, "steel", blur=6,
       rims=0.006, thick=0.006, bevel=0.0018, weights=THIGH, **L)

KNEE = {"thigh_l": 0.45, "calf_l": 0.55}
def knee(u, v):
    a = lerp(-108, 108, u)
    y = lerp(0.625, 0.455, v)
    r = 0.080 + 0.022 * math.sin(math.pi * v) ** 0.8 + 0.022 * bell(a, 24) * math.sin(math.pi * v) ** 1.5
    return leg_at(y) + around_y(a) * r + V((0, 0, 0.012))
pts = surface("poleyn", knee, 31, 12, "steel", out=off_leg, thick=0.006, bevel=0.0018, weights=KNEE, **L)
rim("poleyn", pts, 0.007, out=off_leg, weights=KNEE, **L)
# Side wing on the outer knee, shaped like a shell.
def wing(u, v):
    a = lerp(-95, 95, u)
    r = 0.018 + 0.052 * v * (1 - 0.06 * math.cos(u * math.tau * 5))
    return V((0.114 + 0.103 + 0.016 * v * v, 0.54 + math.sin(rad(a)) * r, -0.04 - math.cos(rad(a)) * r * 0.9 + 0.02))
pts = surface("knee_wing", wing, 31, 4, "gold", out=lambda p: V((1, 0, 0)), thick=0.005, bevel=0.0015, weights=KNEE, **L)
lathe("knee_boss", V((0.212, 0.54, -0.022)), V((1, 0, 0)), [(0.024, 0), (0.024, 0.008), (0.015, 0.014), (0, 0.016)], "gold", sides=14, weights=KNEE, **L)

def greave(v, a): return 0.010 + 0.011 * bell(a, 14) + 0.006 * (v ** 4)
fitted("greave", lambda v, a: leg_at(lerp(0.125, 0.475, v)), around_y, 0, 360, 36, 13, greave, legfit, "steel", closed=True, blur=7,
       rims=0.0065, thick=0.006, bevel=0.0018, weights=CALF, **L)
for y in (0.2, 0.37):
    cord("gstrap", [leg_at(y) + around_y(a) * (legfit(leg_at(y), around_y(a)) + 0.014) for a in range(100, 265, 11)], 0.010, "leather", flat=0.5, out=off_leg, weights=CALF, **L)

# Sabaton: lames across the foot, then a toe cap.
footfit = body.outside(0.12)
def foot(v0, v1, name, bone, n=3):
    c = lambda z: V((0.114, 0.018, z))
    d = lambda a: V((math.sin(rad(a)), math.cos(rad(a)), 0))
    return fitted(name, lambda v, a: c(lerp(v0, v1, v)), d, -96, 96, 20, n, lambda v, a: 0.009 + 0.004 * v + 0.008 * bell(a, 18), footfit, "steel", blur=2,
                  rims=0.0045, which=[0], thick=0.005, bevel=0.0015, weights=bone, **L)
for i in range(5):
    z = -0.035 + i * 0.032
    foot(z, z + 0.042, "sabaton%d" % i, {"foot_l": 1.0} if i < 3 else {"foot_l": 0.5, "ball_l": 0.5} if i == 3 else {"ball_l": 1.0})
fitted("heel", lambda v, a: V((0.114, lerp(0.012, 0.15, v), -0.07)), around_y, 80, 280, 20, 5, lambda v, a: 0.009, body.outside(0.12), "steel", blur=2,
       rims=0.0045, which=[0], thick=0.005, bevel=0.0015, weights={"foot_l": 1.0}, **L)
def toe(u, v):
    a = lerp(-97, 97, u)
    k = math.sqrt(max(0.0, 1 - (v * 0.995) ** 2.4))
    c = V((0.114, 0.018, lerp(0.085, 0.195, v)))
    return c + V((math.sin(rad(a)) * 0.062 * k, math.cos(rad(a)) * (0.052 * k + 0.008 * bell(a, 18) * k), 0))
pts = surface("toecap", toe, 21, 10, "steel", out=lambda p: p - V((0.114, 0.0, 0.1)), thick=0.005, bevel=0.0015, weights={"ball_l": 1.0}, **L)


# --- Helm: a closed helm with a pointed visor, a crown, wings and a horsehair crest -------------

HC = V((0, 0, -0.002))
def hd(a, rx=0.112, rz=0.134): return V((math.sin(rad(a)) * rx, 0, math.cos(rad(a)) * rz))
head_out = from_axis(0, 0)
def dome(y):     # radius factor of the skull by height
    t = clamp((y - 1.73) / (1.868 - 1.73))
    return math.sqrt(max(0.0, 1 - t ** 2.2))
def skull(u, v):
    a = u * 360
    y = lerp(1.722, 1.868, math.sin(v * math.pi / 2))
    ridge = 0.016 * (bell(min(a, 360 - a), 9) + bell(a - 180, 9)) * min(1, dome(y) * 1.5)
    p = HC + hd(a) * (dome(y) + 0.01) + V((0, y + 0.004, 0))
    return p + around_y(a) * ridge
surface("skull", skull, 64, 14, "steel", closed=True, out=lambda p: p - V((0, 1.7, 0)), bevel=0.0, weights=HEAD)
# Comb along the top.
cord("comb", [HC + V((0, 1.735 + math.cos(t) * 0.143, math.sin(t) * 0.152)) for t in [lerp(1.35, -1.5, i / 22) for i in range(23)]], 0.0085, "gold", flat=1.3, out=lambda p: p - V((0, 1.735, 0)), weights=HEAD)
# Darkness behind the eye slit.
surface("void", lambda u, v: HC + hd(u * 360) * 0.93 + V((0, lerp(1.58, 1.76, v), 0)), 32, 2, "dark", closed=True, out=head_out, weights=HEAD)
# Nape and cheeks.
def nape(u, v):
    a = lerp(70, 290, u)
    y = lerp(1.735, 1.548, v)
    k = 1.0 + 0.16 * smooth(0.6, 1.0, v) * smooth(60, 10, abs(a - 180))
    return HC + hd(a) * k + V((0, y, 0))
pts = surface("nape", nape, 44, 10, "steel", out=head_out, thick=0.005, bevel=0.0015, weights=HEAD)
rim("nape", pts, 0.006, out=head_out, weights=HEAD)
# Visor: below the slit, drawn forward into a prow.
def visor_top(a): return 1.694 - 0.010 * bell(a, 26) + 0.012 * smooth(30, 95, abs(a))
def visor(u, v):
    a = lerp(-100, 100, u)
    y = lerp(visor_top(a), 1.552 + 0.02 * smooth(40, 100, abs(a)), v)
    prow = 0.040 * bell(a, 30) * math.sin(math.pi * clamp(0.22 + v * 0.62)) + 0.010 * bell(a, 9)
    k = 1.035 - 0.10 * smooth(0.55, 1.0, v)
    return HC + hd(a) * k + V((0, y, prow))
vis = surface("visor", visor, 51, 13, "steel", out=head_out, thick=0.006, bevel=0.0018, weights=HEAD)
rim("visor", vis, 0.0065, out=head_out, weights=HEAD)
def brow(u, v):
    a = lerp(-100, 100, u)
    y = lerp(1.765, 1.722 - 0.006 * bell(a, 26) + 0.004 * smooth(30, 95, abs(a)), v)
    return HC + hd(a) * (1.035 + 0.035 * v) + V((0, y, 0.012 * bell(a, 12)))
pts = surface("brow", brow, 41, 4, "steel", out=head_out, thick=0.006, bevel=0.0018, weights=HEAD)
rim("brow", pts, 0.005, out=head_out, weights=HEAD)
# Breaths: slots cut in the visor.
def on_visor(a, v): return visor((a + 100) / 200, v)
for s in (-1, 1):
    for i in range(5):
        a = s * (17 + i * 9)
        v0, v1 = 0.36 + i * 0.015, 0.74 - i * 0.05
        cord("breath", [on_visor(a, lerp(v0, v1, t / 4)) + around_y(a) * 0.0005 for t in range(5)], lambda t: 0.0042 * math.sin(math.pi * clamp(t * 0.9 + 0.05)) ** 0.4, "dark", flat=0.5, out=head_out, weights=HEAD)
# Nasal bar crossing the slit.
cord("nasal", [HC + V((0, y, z)) for y, z in [(1.775, 0.147), (1.74, 0.158), (1.705, 0.166), (1.67, 0.180), (1.64, 0.190), (1.60, 0.189)]], lambda t: lerp(0.0135, 0.006, t), "gold", flat=0.7, out=lambda p: V((0, 0, 1)), weights=HEAD)
# Circlet with crown points.
def circ(a, y, k=1.0): return HC + hd(a) * (1.075 * k) + V((0, y, 0.012 * bell(min(a % 360, 360 - a % 360), 12)))
surface("circlet", lambda u, v: circ(u * 360, lerp(1.752, 1.778, v)), 60, 3, "gold", closed=True, out=head_out, thick=0.009, bevel=0.002, weights=HEAD)
for i in range(12):
    a0 = i * 30
    tall = 0.046 if i % 2 == 0 else 0.03
    relief("point", [(-13, 0), (13, 0), (7, tall * 0.55), (0, tall), (-7, tall * 0.55)], lambda x, y, h: circ(a0 + x, 1.776 + y, 1.0 + y * 1.1) + around_y(a0 + x) * (h - 0.006), 0.005, "gold", bevel=0.0015, step=6, weights=HEAD)
    lathe("jewel", circ(a0, 1.765) + around_y(a0) * 0.001, around_y(a0), [(0.0085, 0), (0.0085, 0.002), (0.005, 0.006), (0, 0.007)], "gem" if i % 2 == 0 else "steel", sides=8, weights=HEAD)
# Wings, left then mirrored: three rows of feathers on a swept arm.
lathe("pivot", V((0.117, 1.712, 0.005)), V((1, 0, 0)), [(0.030, -0.004), (0.030, 0.006), (0.022, 0.012), (0.012, 0.013), (0.010, 0.019), (0, 0.021)], "gold", sides=18, weights=HEAD, **L)
def feather(i, root, d, length, width, lift, kind):
    d = d.normalized()
    n = V((1, 0, 0)); s = n.cross(d).normalized()
    def f(u, v):
        w = width * (0.55 + 0.45 * math.sin(math.pi * min(1, v * 1.2))) * (1 if v < 0.72 else math.sqrt(max(0, 1 - ((v - 0.72) / 0.28) ** 2)))
        x = (u - 0.5) * 2
        curve = s * (0.10 * length * v * v)
        return root + d * length * v + s * x * max(w, 0.0006) + curve + n * (lift + 0.0045 * (1 - abs(x)) - 0.10 * length * v * v + 0.05 * length * v)
    surface("feather", f, 5, 9, kind, out=lambda p: n, thick=0.0042, bevel=0.001, weights=HEAD, **L)
for i in range(7):     # long outer feathers
    t = i / 6
    feather(i, V((0.122, 1.712 + 0.016 * t, -0.005 - 0.014 * t)), V((0.62, lerp(1.25, 0.12, t), -1.0)), lerp(0.255, 0.135, t), 0.0165, 0.004 + 0.0012 * i, "gilt")
for i in range(5):     # coverts
    t = i / 4
    feather(i, V((0.122, 1.712 + 0.008 * t, 0.0)), V((0.64, lerp(1.35, 0.2, t), -1.0)), lerp(0.140, 0.08, t), 0.0145, 0.015 + 0.0012 * i, "steel")
# Horsehair crest.
for i in range(150):
    t = random.random()
    ang = lerp(0.95, -1.25, t)
    base = HC + V((random.uniform(-0.007, 0.007), 1.735 + math.cos(ang) * 0.143, math.sin(ang) * 0.152))
    d = V((random.uniform(-0.16, 0.16), math.cos(ang) * 1.0 + 0.1, math.sin(ang) * 1.0 - 0.18)).normalized()
    ln = (0.065 + 0.075 * math.sin(math.pi * clamp(0.18 + t * 0.62))) * random.uniform(0.85, 1.1) + 0.10 * smooth(0.65, 1.0, t)
    pth = []
    p = base.copy()
    for j in range(6):
        pth.append(p.copy())
        d = (d + V((0, -0.10 - 0.16 * t, -0.16))).normalized()
        p = p + d * ln / 5
    cord("crest", pth, lambda k: lerp(0.0085, 0.0012, k ** 1.6), "hair", sides=5, flat=0.6, out=lambda p: V((1, 0, 0)), weights=HEAD)


# --- Cloth -----------------------------------------------------------------

def cape_w(p):
    v = clamp((1.50 - p.y) / 1.25)
    k = smooth(0.0, 0.5, v)
    g = smooth(0.5, 1.0, v) * 0.35
    s = clamp(0.5 + p.x / 0.4)
    return {"spine_03": 1 - k, "pelvis": k * (1 - g), "thigh_l": k * g * s, "thigh_r": k * g * (1 - s)}
def cape(u, v):
    s = (u - 0.5) * 2
    w = lerp(0.185, 0.34, v ** 0.75)
    # Folds run down from the two shoulder clasps, deepening and spreading towards the hem.
    ph = s * 9.5 + 0.5 * math.sin(s * 3.0 + v * 1.4)
    fold = (1 - abs(math.sin(ph)) ** 0.75) * 0.056 - 0.022
    fine = math.sin(s * 23 + v * 2.2) * 0.007
    swag = 0.020 * math.sin(math.pi * clamp(v * 5)) * (1 - s * s) * math.cos(s * 4)
    z = lerp(-0.175, -0.36, v ** 0.75) + s * s * lerp(0.045, 0.11, v) - (fold + fine) * smooth(0.02, 0.5, v) - swag
    y = lerp(1.478 + 0.018 * (1 - s * s), 0.20 + 0.012 * math.sin(s * 9.5 * 2), v)
    return V((s * w + 0.010 * math.cos(ph * 2) * v, y, z))
sway_cape = lambda p: clamp((1.45 - p.y) / 1.25) ** 2
def hem(u, v):
    e = min(u * 0.6, (1 - u) * 0.6, (1 - v) * 1.1)
    return "thread" if 0.012 < e < 0.034 or 0.042 < e < 0.050 else "cloth"
surface("cape", cape, 61, 41, "cloth", out=lambda p: V((0, 0, -1)), thick=0.006, weights=cape_w, sway=sway_cape, kind_at=hem, smooth_angle=80)
# Rolled collar and the clasps that hold it.
cord("cape_roll", [cape(i / 24, 0.0) + V((0, 0.004, 0.0)) for i in range(25)], 0.014, "cloth", weights={"spine_03": 1.0})
lathe("clasp", V((0.155, 1.452, 0.062)), V((0.25, 0.35, 1)), [(0.028, -0.008), (0.028, 0.004), (0.022, 0.009), (0.014, 0.009), (0.012, 0.015), (0, 0.018)], "gold", sides=16, weights={"spine_03": 1.0}, **L)
cord("clasp_strap", [V((0.185, 1.485, -0.14)), V((0.19, 1.53, -0.07)), V((0.18, 1.515, 0.0)), V((0.155, 1.455, 0.06))], 0.013, "leather", flat=0.5, out=lambda p: V((0.3, 1, 0.3)), weights={"spine_03": 1.0}, **L)

# Tabard: front and back strips over the mail, under the belt.
def tab(front):
    f = 1 if front else -1
    def g(u, v):
        s = (u - 0.5) * 2
        w = lerp(0.078, 0.108, v)
        y = lerp(1.04, 0.40 - 0.05 * (1 - abs(s)), v)
        z = (0.156 if front else -0.170) + f * (0.074 * smooth(0.0, 0.30, v) + 0.012 * v + 0.010 * math.sin(s * 5.5 + 0.6) * v - s * s * 0.018)
        return V((s * w, y, z))
    return g
for front in (True, False):
    n = "tabard_f" if front else "tabard_b"
    surface(n, tab(front), 21, 29, "cloth", out=lambda p, f=front: V((0, 0, 1 if f else -1)), thick=0.005, weights=legs, sway=lambda p: 0.35 * clamp((1.0 - p.y) / 0.6) ** 2, smooth_angle=80,
            kind_at=lambda u, v: "thread" if 0.05 < min(u, 1 - u, (1 - v) * 3.2) < 0.15 else "cloth")
def on_tab(x, y, h):
    v = clamp((1.04 - y) / 0.66)
    p = tab(True)(0.5 + x / 2 / lerp(0.078, 0.108, v), v)
    return V((x, y, p.z + h))
relief("tab_crown", [(x, y + 0.60) for x, y in crown(0.085, 0.085)], on_tab, 0.003, "thread", bevel=0.0008, weights=legs)


# --- Sword (grip at the origin, blade up +Y) --------------------------------

SW = dict(group="sword")
def blade(u, v):
    L_ = 0.86
    taper = lerp(1.0, 0.74, v) * (1 if v < 0.86 else max(0.0, 1 - ((v - 0.86) / 0.14) ** 1.5))
    ring = [(-1, 0), (-0.42, 1), (-0.24, 0.55), (0, 0.45), (0.24, 0.55), (0.42, 1), (1, 0), (0.42, -1), (0.24, -0.55), (0, -0.45), (-0.24, -0.55), (-0.42, -1)]
    x, z = ring[int(round(u * 12)) % 12]
    full = smooth(0.70, 0.62, v)           # the fuller fades out before the point
    if abs(x) < 0.4:
        z = math.copysign(lerp(1.15 - abs(x) * 0.36, abs(z), full), z)
    return V((x * 0.040 * taper, 0.085 + v * L_, z * 0.0085 * max(taper, 0.02)))
surface("blade", blade, 12, 30, "steel", closed=True, out=lambda p: V((p.x * 0.05, 0, p.z)), smooth_angle=25, **SW)
relief("ricasso", [(-0.03, 0.085), (0.03, 0.085), (0.024, 0.15), (0, 0.19), (-0.024, 0.15)], lambda x, y, h: V((x, y, h + 0.005)), 0.004, "gold", **SW)
relief("ricasso2", [(-0.03, 0.085), (0.03, 0.085), (0.024, 0.15), (0, 0.19), (-0.024, 0.15)], lambda x, y, h: V((-x, y, -h - 0.005)), 0.004, "gold", **SW)
cord("guard", [V((x, 0.082 + 0.10 * abs(x / 0.14) ** 2.2 * 0.35, 0)) for x in [lerp(-0.14, 0.14, i / 20) for i in range(21)]],
     lambda t: 0.011 + 0.008 * bell(t - 0.5, 0.12) + 0.006 * (bell(t, 0.07) + bell(t - 1, 0.07)), "gold", out=lambda p: V((0, 0, 1)), **SW)
for s in (-1, 1):
    lathe("guard_gem", V((0, 0.084, s * 0.014)), V((0, 0, s)), [(0.015, 0), (0.015, 0.004), (0.009, 0.010), (0, 0.011)], "gem", sides=10, **SW)
lathe("grip", V((0, 0, 0)), V((0, 1, 0)), [(0.0145 + 0.0022 * (i % 2) + 0.003 * math.sin(math.pi * i / 24), lerp(-0.105, 0.07, i / 24)) for i in range(25)], "leather", sides=12, squash=(0.8, 1.1), **SW)
lathe("grip_ring", V((0, -0.105, 0)), V((0, 1, 0)), [(0.012, -0.006), (0.020, -0.004), (0.020, 0.004), (0.012, 0.006)], "gold", sides=14, **SW)
lathe("pommel", V((0, -0.137, -0.015)), V((0, 0, 1)), [(0.0, 0), (0.020, 0.0), (0.030, 0.007), (0.032, 0.015), (0.030, 0.023), (0.020, 0.03), (0, 0.03)], "gold", sides=20, **SW)
for s in (-1, 1):
    lathe("pommel_gem", V((0, -0.137, s * 0.014)), V((0, 0, s)), [(0.015, 0), (0.014, 0.003), (0.008, 0.007), (0, 0.008)], "gem", sides=10, **SW)


# --- Shield (face towards +Z, hand side at the origin) -----------------------

SH = dict(group="shield")
def half(y):       # half-width by height, -0.40..0.30
    t = (0.30 - y) / 0.70
    return 0.222 if t < 0.34 else 0.222 * math.sqrt(max(0.0, 1 - ((t - 0.34) / 0.66) ** 2.1))
def bow(x): return 0.065 - 1.15 * x * x
def face(grow=0.0, back=0.0, top=0.30, bottom=-0.40):
    def f(u, v):
        s = (u - 0.5) * 2
        y = lerp(top, bottom + 0.004, v ** 0.9)
        w = max(0.004, half(y) + grow)
        arch = 0.034 * (1 - abs(s) ** 1.6) * smooth(0.18, 0.0, v)
        return V((s * w, y + arch, bow(s * w) - back + 0.010 * bell(s * w, 0.03) * (1 if back == 0 else 0)))
    return f
pts = surface("shield_face", face(), 29, 33, "enamel", out=lambda p: V((0, 0, 1)), thick=0.012, kind_at=lambda u, v: "steel" if min(u, 1 - u) < 0.075 or v < 0.07 or v > 0.94 else "enamel", smooth_angle=50, **SH)
border = perimeter(pts)[0]
cord("shield_rim", border, 0.0155, "steel", loop=True, out=lambda p: V((p.x, p.y + 0.02, 0)), sides=10, **SH)
inner = [V((p.x * 0.86, (p.y + 0.02) * 0.885 - 0.02, 0)) for p in border]
cord("shield_inlay", [V((p.x, p.y, bow(p.x) + 0.010 * bell(p.x, 0.03) + 0.001)) for p in inner], 0.0065, "gold", loop=True, out=lambda p: V((0, 0, 1)), **SH)
for i in range(0, len(border), 6):
    p = border[i]
    q = V((p.x * 0.935, (p.y + 0.02) * 0.945 - 0.02, 0))
    rivet("shield_rivet", V((q.x, q.y, bow(q.x) + 0.001)), V((q.x * 2, 0, 1)), 0.0085, **SH)
def on_shield(x, y, h): return V((x, y, bow(x) + 0.010 * bell(x, 0.03) + h))
relief("shield_crown", [(x, y - 0.005) for x, y in crown(0.205, 0.165)], on_shield, 0.013, "gold", bevel=0.004, **SH)
relief("crown_band", [(-0.108, -0.043), (0.108, -0.043), (0.108, -0.015), (-0.108, -0.015)], on_shield, 0.013, "gold", bevel=0.004, **SH)
for x, y, r in ((0, 0.172, 0.014), (-0.127, 0.134, 0.012), (0.127, 0.134, 0.012)):
    lathe("crown_ball", on_shield(x, y, 0.0), V((0, 0, 1)), [(r, 0), (r, 0.008), (r * 0.7, 0.016), (0, 0.019)], "gold", sides=12, **SH)
for x in (-0.07, 0, 0.07):
    lathe("crown_gem", on_shield(x, -0.029, 0.012), V((0, 0, 1)), [(0.010, 0), (0.009, 0.004), (0.005, 0.008), (0, 0.009)], "gem", sides=8, **SH)
# A sword-like spine below the crown.
relief("shield_spine", [(-0.016, -0.065), (0.016, -0.065), (0.010, -0.26), (0, -0.315), (-0.010, -0.26)], on_shield, 0.010, "gold", bevel=0.004, step=0.008, **SH)
relief("shield_bar", [(-0.062, -0.10), (0.062, -0.10), (0.070, -0.112), (0.062, -0.124), (-0.062, -0.124), (-0.070, -0.112)], on_shield, 0.010, "gold", bevel=0.004, **SH)
surface("shield_back", face(-0.004, 0.0135), 17, 21, "wood", out=lambda p: V((0, 0, -1)), **SH)
for y in (-0.08, 0.08):
    cord("shield_strap", [V((x, y, bow(x) - 0.016 - 0.045 * math.sin(math.pi * (x + 0.08) / 0.16))) for x in [lerp(-0.08, 0.08, i / 10) for i in range(11)]], 0.013, "leather", flat=0.35, out=lambda p: V((0, 0, 1)), **SH)


OUT = os.path.join(ROOT, "assets/models/paladin")
os.makedirs(OUT, exist_ok=True)
finish(body, os.path.join(OUT, "paladin"), SIZE, SAMPLES, blend=os.path.join(HERE, "paladin.blend"),
       scale={"shield": 1.35, "crown": 1.35, "visor": 1.5, "skull": 1.3, "brow": 1.5, "circlet": 1.5, "nape": 1.2, "pauldron": 1.25, "breast": 1.25, "crest": 0.6, "mail": 0.8, "void": 0.2, "fauld": 0.8, "cape": 0.8})
