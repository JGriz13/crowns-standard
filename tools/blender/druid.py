"""Builds the Druid's leaf gown, antlers, braids and living staff. Run from the project folder:
  blender --background --python tools/blender/druid.py            (full quality)
  blender --background --python tools/blender/druid.py -- 512 4   (quick draft: texture size, samples)
Writes assets/models/druid/druid.glb and its textures.
Full-quality runs also save a complete, reusable copy in the model library (see forge.py).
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
random.seed(33)
forge.APART = ("cloak", "gown", "braid", "mantle", "staff")

HEROES = os.path.join(ROOT, "assets/models/heroes")
body = Body(HEROES, "Superhero_Female_FullBody", "Female_Ranger", ["Boots"])
L = dict(mirror=True)
centre = lambda y: V((0, y, -0.015))
out0 = from_axis(0, -0.015)
side = lambda lim: (lambda v, a: lim / max(abs(math.sin(rad(a))), 0.25))
BELT = {"spine_01": 0.5, "pelvis": 0.5}
SP3 = {"spine_03": 1.0}
rnd = random.uniform


# --- Bodice: living bark over a soft shift ---------------------------------------

fitted("shift", lambda v, a: centre(lerp(0.92, 1.43, v)), around_y, 0, 360, 48, 18, lambda v, a: 0.006, body.inside, "moss", closed=True, limit=side(0.158), blur=2, weights=chest)
jag = [rnd(0, 1) for _ in range(60)]
def ragged(a, n=20):
    t = (a % 360) / 360 * n; i = int(t)
    return lerp(jag[i % n], jag[(i + 1) % n], t - i)
def bark_top(a): return 1.265 + 0.050 * bell(a if a < 180 else a - 360, 24) + 0.035 * ragged(a) - 0.02 * smooth(120, 180, a if a < 180 else 360 - a)
def bark_low(a): return 1.005 - 0.030 * bell(a if a < 180 else a - 360, 30) - 0.025 * ragged(a + 40)
fitted("bark", lambda v, a: centre(lerp(bark_low(a), bark_top(a), v)), around_y, 0, 360, 96, 22,
       lambda v, a: 0.013 + 0.0085 * pleat(rad(a) * 11 + math.sin(v * 7 + rad(a) * 3) * 0.9) + 0.004 * math.sin(v * 17 + rad(a) * 9), body.inside, "bark", closed=True, limit=side(0.180), blur=3,
       thick=0.005, weights=chest, smooth_angle=60)
hull = Draped()
at_ = lambda y, a, gap: hull.around(y, a) + around_y(a) * gap

# Breast of overlapping leaves, pointing down, in mixed greens.
bust = {k: Leaves("bust_" + k, k) for k in ("leafg", "leafd")}
for j in range(6):
    y = 1.255 + j * 0.034
    for i in range(20):
        a = 360 * (i + 0.5 * (j % 2)) / 20 + rnd(-3, 3)
        to_side = math.degrees(math.asin(clamp(abs(math.sin(rad(a))))))
        if y > 1.425 - 0.10 * smooth(45, 88, to_side) - 0.035 * bell(a if a < 180 else a - 360, 25):
            continue
        n = around_y(a); p = at_(y, a, 0.006)
        if abs(p.x) > 0.160: p.x = math.copysign(0.160, p.x)
        random.choice((bust["leafg"], bust["leafg"], bust["leafd"])).add(p, V((rnd(-0.15, 0.15), -1, 0)) + n * 0.10, n, rnd(0.062, 0.075), 0.023, 0.10)
for b in bust.values(): b.done(weights=chest)


# --- Gown: team-coloured cloth under falling tiers of leaves ------------------------

def flare(y): return lerp(0.172, 0.300, clamp((1.02 - y) / 0.80) ** 0.75)
def gown(u, v):
    a = u * math.tau; y = lerp(1.03, 0.175 + 0.012 * math.sin(a * 9), v)
    r = flare(y) - 0.010 + 0.020 * (pleat(a * 7) - 0.4) * smooth(0, 0.4, v)
    return centre(y) + V((math.sin(a) * r, 0, math.cos(a) * r * lerp(0.86, 0.97, v)))
def gown_w(p):          # gentler than legs(): a full skirt shouldn't split down the middle
    l = clamp(0.5 + p.x / 0.36); k = smooth(1.02, 0.72, p.y); c = smooth(0.6, 0.3, p.y) * 0.5
    return {"pelvis": 1 - k, "thigh_l": k * l * (1 - c), "thigh_r": k * (1 - l) * (1 - c), "calf_l": k * l * c, "calf_r": k * (1 - l) * c}
sway_g = lambda p: 0.16 * smooth(0.9, 0.2, p.y)
surface("gown", gown, 112, 30, "cloth", closed=True, out=out0, weights=gown_w, smooth_angle=80, sway=sway_g, kind_at=lambda u, v: "thread" if 0.925 < v < 0.965 or 0.895 < v < 0.907 else "cloth")
tiers = {k: Leaves("gown_" + k, k) for k in ("leafg", "leafd", "leafo")}
for j in range(8):
    y = 0.370 + j * 0.089; n_ = 38 - j * 2
    for i in range(n_):
        a = 360 * (i + 0.5 * (j % 2)) / n_ + rnd(-3, 3); n = around_y(a)
        r = flare(y) + 0.010
        p = centre(y) + V((n.x * r, 0, n.z * r * lerp(0.86, 0.97, clamp((1.03 - y) / 0.85))))
        slope = (flare(y - 0.1) - flare(y)) / 0.1
        k = random.choices(("leafg", "leafd", "leafo"), (5, 4, 1.6 if j < 2 else 0.6))[0]
        tiers[k].add(p, V((rnd(-0.12, 0.12), -1, 0)) + n * (slope + 0.10), n, rnd(0.150, 0.190), rnd(0.026, 0.032), 0.05)
for t in tiers.values(): t.done(weights=gown_w, sway=sway_g)


# --- Vines: belt, arms, shins ---------------------------------------------------------

def vine(name, path, r, w, leaves=0.05, size=0.032, out=None, pile=None, **kw):
    cord(name, path, lambda t: r * (1 - 0.35 * t) * (1 + 0.12 * math.sin(t * 60)), "vine", sides=7, weights=w, **kw)
    if not pile: return
    run = 0.0
    for i in range(1, len(path) - 1):
        run += (path[i] - path[i - 1]).length
        if run > leaves:
            run = 0.0
            n = out(path[i]).normalized(); t = (path[i + 1] - path[i - 1]).normalized(); s = n.cross(t) * random.choice((-1, 1))
            pile.add(path[i] + n * r * 0.6, t * 0.5 + s + n * 0.45, n, size * rnd(0.8, 1.25), size * 0.40, 0.25)

belt_pile = Leaves("belt_leaf", "leafg")
for k in range(3):       # three roots twisted into a belt
    cord("belt", [centre(1.012 + 0.014 * math.sin(t * 9 + k * 2.09)) + V((math.sin(t) * (0.181 + 0.009 * math.cos(t * 9 + k * 2.09)), 0, math.cos(t) * (0.156 + 0.009 * math.cos(t * 9 + k * 2.09)))) for t in [math.tau * i / 80 for i in range(80)]],
         0.0088, ("wood", "vine", "wood")[k], loop=True, sides=7, out=out0, weights=BELT)
for i in range(12):
    a = i * 30 + rnd(-8, 8); n = around_y(a)
    belt_pile.add(centre(1.012) + V((n.x * 0.192, 0, n.z * 0.167)), V((rnd(-1, 1), rnd(-0.8, 0.4), rnd(-1, 1))) + n * 0.4, n, 0.040, 0.016, 0.2)
belt_pile.done(weights=BELT)

arm_c = lambda x: V((x, 1.418, -0.056))
off_arm = lambda p: V((0, p.y - 1.418, p.z + 0.056))
skin = body.outside(0.12)
def arm_w(p):
    if p.x < 0.22:
        k = smooth(0.10, 0.19, p.x); return {"spine_03": (1 - k) * 0.5, "clavicle_l": (1 - k) * 0.5, "upperarm_l": k}
    k = smooth(0.34, 0.44, p.x); h = smooth(0.625, 0.655, p.x)
    return {"upperarm_l": 1 - k, "lowerarm_l": k * (1 - h), "hand_l": k * h}
def coil(x0, x1, turns, phase, gap, n=70):
    out = []
    for i in range(n):
        t = i / (n - 1); a = phase + 360 * turns * t; x = lerp(x0, x1, t)
        out.append(arm_c(x) + around_x(a) * (skin(arm_c(x), around_x(a)) + gap))
    return out
arm_pile = Leaves("arm_leaf", "leafg")
vine("armvine", coil(0.175, 0.655, 5.0, 40, 0.006), 0.0080, arm_w, 0.055, 0.036, off_arm, arm_pile, **L)
vine("armvine2", coil(0.200, 0.600, -3.6, 200, 0.005), 0.0052, arm_w, 0.070, 0.028, off_arm, arm_pile, **L)
arm_pile.done(weights=arm_w, **L)
# Bark grown over the forearms.
def plate_(u, v):
    a = lerp(-78, 78, u); s = abs(u - 0.5) * 2; x = lerp(0.440 + 0.030 * s * s + 0.018 * ragged(u * 300, 13), 0.628 - 0.030 * s * s - 0.018 * ragged(u * 300 + 90, 13), v)
    return arm_c(x) + around_x(a) * (skin(arm_c(x), around_x(a)) + 0.011 + 0.006 * pleat(u * 12 + math.sin(v * 5)) + 0.004 * math.sin(v * 13 + u * 8))
surface("armbark", plate_, 27, 16, "bark", out=off_arm, thick=0.005, weights={"lowerarm_l": 1.0}, smooth_angle=60, **L)

# Shins: leaves bound on with vine, like greaves.
legfit = body.outside(0.105)
leg_at = lambda y: V((0.111, y, -0.045)); off_leg = from_axis(0.111, -0.045)
CALF = {"calf_l": 1.0}
fitted("legging", lambda v, a: leg_at(lerp(0.40, 0.90, v)), around_y, 0, 360, 24, 14, lambda v, a: 0.002, legfit, "moss", closed=True, blur=1,
       weights=lambda p: {"thigh_l": smooth(0.49, 0.59, p.y) * (1 - 0.5 * smooth(0.86, 0.94, p.y)), "calf_l": 1 - smooth(0.49, 0.59, p.y), "pelvis": 0.5 * smooth(0.86, 0.94, p.y)}, **L)
shin = Leaves("shin_leaf", "leafd")
for j in range(5):
    for i in range(7):
        a = lerp(-95, 95, (i + 0.5 * (j % 2)) / 6.5); n = around_y(a); y = 0.215 + j * 0.052
        shin.add(leg_at(y) + n * (legfit(leg_at(y), n) + 0.006), V((rnd(-0.1, 0.1), -1, 0)) + n * 0.12, n, 0.085, 0.024, 0.1)
shin.done(weights=CALF, **L)
for y in (0.16, 0.29, 0.41):
    cord("shinvine", [leg_at(y + 0.015 * math.sin(rad(a))) + around_y(a) * (legfit(leg_at(y), around_y(a)) + 0.014) for a in range(0, 360, 14)], 0.0070, "vine", loop=True, sides=6, out=off_leg, weights=CALF, **L)


# --- Flowers, mushrooms, tools ------------------------------------------------------------

def flower(name, at, n, r, w, **kw):
    """Five team-coloured petals round a gold heart."""
    r *= 1.3
    n = n.normalized(); e = n.cross(V((0.3, 0.9, 0.2))).normalized(); f = n.cross(e)
    vs, fs = [], []
    for k in range(5):
        t = math.tau * k / 5; d = e * math.cos(t) + f * math.sin(t); s = n.cross(d); b = len(vs)
        vs += [at + d * r * 0.12, at + d * r * 0.55 + s * r * 0.40 + n * r * 0.22, at + d * r * 1.0 + s * r * 0.20 + n * r * 0.26, at + d * r * 0.92 + n * r * 0.20, at + d * r * 1.0 - s * r * 0.20 + n * r * 0.26, at + d * r * 0.55 - s * r * 0.40 + n * r * 0.22, at + d * r * 0.5 + n * r * 0.06]
        fs += [(b + i, b + (i + 1) % 6, b + 6) for i in range(6)]
    part(name, vs, fs, "petal", weights=w, smooth_angle=80, **kw)
    lathe(name + "_heart", at + n * r * 0.05, n, [(r * 0.22, 0), (r * 0.24, r * 0.12), (r * 0.12, r * 0.22), (0, r * 0.24)], "gilt", sides=8, weights=w, **kw)

def mushroom(name, at, up, h, r, w, **kw):
    lathe(name, at, up, [(r * 0.32, -0.004), (r * 0.26, h * 0.5), (r * 0.30, h * 0.8)], "bone", sides=8, weights=w, **kw)
    lathe(name + "_cap", at, up, [(r * 0.28, h * 0.78), (r * 0.95, h * 0.74), (r, h * 0.82), (r * 0.82, h * 1.05), (r * 0.45, h * 1.22), (0, h * 1.28)], "leafo", sides=12, weights=w, **kw)

flower("belt_flower", centre(1.014) + V((0.030, 0, 0.188)), V((0.15, 0.15, 1)), 0.034, BELT)
flower("belt_flower", centre(1.004) + V((-0.026, 0, 0.190)), V((-0.2, -0.1, 1)), 0.026, BELT)
flower("belt_flower", centre(1.032) + V((-0.002, 0, 0.184)), V((0, 0.6, 1)), 0.020, BELT)
HIPL, HIPR = {"pelvis": 0.75, "thigh_l": 0.25}, {"pelvis": 0.75, "thigh_r": 0.25}
# A golden sickle on the left hip.
n = around_y(70); T = turned(70); c = centre(0.965) + V((n.x * 0.238, 0, n.z * 0.222))
cord("sickle_grip", [c + V((0, 0.045, 0)), c, c + V((0, -0.055, 0))], lambda t: 0.0105 + 0.002 * math.sin(t * 9), "wood", sides=9, weights=HIPL)
def sickle(u, v):
    t = lerp(-0.25, 3.75, v); R = 0.062 * (1 - 0.06 * t)
    mid = c + T @ V((0.062 - math.cos(t) * R, -0.060 - math.sin(t) * R * 1.05 - 0.004, 0))
    rd = (T @ V((-math.cos(t), -math.sin(t), 0))); w = 0.0130 * (1 - v ** 2.5 * 0.95)
    k = int(round(u * 4)) % 4
    return mid + (rd * w, n * 0.0030 * (1 - v), rd * -w * 0.55, n * -0.0030 * (1 - v))[k]
surface("sickle", sickle, 4, 26, "gold", closed=True, out=lambda p: n, weights=HIPL, smooth_angle=30)
cord("sickle_tie", [c + V((0, 0.040, 0)) + n * 0.011, c + V((0, 0.065, 0)), centre(1.015) + V((n.x * 0.195, 0, n.z * 0.17))], 0.0040, "vine", weights=HIPL)
# Seed pouch and a drinking gourd on the right.
n = around_y(-62); c = centre(0.945) + V((n.x * 0.246, 0, n.z * 0.232))
lathe("gourd", c, V((0.1, 1, 0)), [(0, -0.056), (0.026, -0.050), (0.037, -0.028), (0.033, -0.004), (0.019, 0.014), (0.021, 0.030), (0.016, 0.044), (0.008, 0.052)], "leafo", sides=16, weights=HIPR)
lathe("gourd_cork", c, V((0.1, 1, 0)), [(0.0095, 0.046), (0.0095, 0.064), (0, 0.066)], "wood", sides=8, weights=HIPR)
cord("gourd_tie", [c + V((0.002, 0.016, 0)) + n * 0.02, c + V((0, 0.045, 0)) + n * 0.02, centre(1.018) + V((n.x * 0.192, 0, n.z * 0.168))], 0.0036, "vine", weights=HIPR)
n = around_y(-96); q = centre(0.940) + V((n.x * 0.252, 0, n.z * 0.24)); T2 = turned(-96)
def sack(u, v):
    t = u * math.tau; w = [0.026, 0.050, 0.056, 0.053, 0.040, 0.026, 0.032][min(6, int(v * 6.001))]
    return q + T2 @ V((math.sin(t) * w, lerp(-0.056, 0.052, v), math.cos(t) * w * 0.66 + 0.003 * pleat(t * 4) * v))
surface("sack", sack, 22, 7, "leather", closed=True, out=lambda p: p - q, weights=HIPR, smooth_angle=80)
cord("sack_tie", [sack(i / 18, 5 / 6) + (sack(i / 18, 5 / 6) - q).normalized() * 0.002 for i in range(18)], 0.0045, "vine", loop=True, weights=HIPR)


# --- Cloak and mantle --------------------------------------------------------------------------

def cloak(u, v):
    s = (u - 0.5) * 2; w = lerp(0.150, 0.360, v ** 0.8); ph = s * 9 + 0.6 * math.sin(s * 2.6 + v * 1.5)
    fold = (pleat(ph) * 0.058 - 0.021 + math.sin(s * 23 + v * 2) * 0.006) * smooth(0.02, 0.5, v)
    z = lerp(-0.165, -0.400, v ** 0.72) + s * s * lerp(0.05, 0.15, v) - fold
    tooth = abs(((u * 9) % 1) - 0.5) * 2
    return V((s * w, lerp(1.440 + 0.012 * (1 - s * s), 0.185 + 0.060 * tooth ** 1.6 + 0.05 * s * s, v), z))
def cloak_w(p):
    v = clamp((1.44 - p.y) / 1.2); k = smooth(0.0, 0.5, v); g = smooth(0.5, 1.0, v) * 0.35; s = clamp(0.5 + p.x / 0.4)
    return {"spine_03": 1 - k, "pelvis": k * (1 - g), "thigh_l": k * g * s, "thigh_r": k * g * (1 - s)}
sway_c = lambda p: clamp((1.42 - p.y) / 1.2) ** 2
def hem(u, v):
    e = min(min(u, 1 - u) * 0.72, 1 - v)
    return "leafd" if e < 0.020 else "thread" if 0.052 < e < 0.066 else "cloth"
surface("cloak", cloak, 91, 48, "cloth", out=lambda p: V((0, 0, -1)), thick=0.005, weights=cloak_w, smooth_angle=80, sway=sway_c, kind_at=hem)
def mantle_w(p):
    k = clamp((abs(p.x) - 0.085) / 0.11) * 0.75
    return {"spine_03": 1 - k, ("upperarm_l" if p.x > 0 else "upperarm_r"): k}
def mantle_at(a, v):
    n = around_y(a); r = lerp(0.082, 0.198, v)
    return V((n.x * r, lerp(1.478, 1.405, v ** 1.4), n.z * r * 0.74 - 0.034))
surface("mantle_bed", lambda u, v: mantle_at(u * 360, v), 48, 6, "mossy", closed=True, out=lambda p: V((p.x, 0.4, p.z + 0.034)), weights=mantle_w, smooth_angle=80)
man = {k: Leaves("mantle_" + k, k) for k in ("leafg", "leafd", "leafo")}
for j, (v, num, ln, wd) in enumerate(((1.0, 26, 0.120, 0.034), (0.78, 24, 0.105, 0.031), (0.52, 20, 0.088, 0.027), (0.26, 16, 0.068, 0.022))):
    for i in range(num):
        a = 360 * (i + 0.5 * (j % 2)) / num + rnd(-5, 5); n = around_y(a); p = mantle_at(a, v)
        wide = 1 + 0.35 * abs(n.x)
        random.choices((man["leafg"], man["leafd"], man["leafo"]), (6, 3, 1))[0].add(p + V((0, 0.004 * j, 0)), n + V((rnd(-0.2, 0.2), lerp(-0.55, -0.15, abs(n.x)) + 0.1 * j, rnd(-0.2, 0.2))), V((n.x * 0.5, 1, n.z * 0.5)), ln * wide * rnd(0.9, 1.1), wd, 0.45)
for m in man.values(): m.done(weights=mantle_w)
for i in range(240):     # moss between the leaves
    a = rnd(0, 360); v = random.random(); n = around_y(a); p = mantle_at(a, v)
    d = V((n.x * 0.5, 1, n.z * 0.5)) + V((rnd(-0.6, 0.6), 0, rnd(-0.6, 0.6)))
    cord("mantle_moss", [p, p + d * 0.010, p + d * 0.018 + n * 0.004], lambda t: 0.0034 * (1 - 0.8 * t), "mossy", sides=4, weights=mantle_w(p))
for x, z, h, r in ((0.150, 0.010, 0.036, 0.021), (0.172, -0.030, 0.028, 0.016), (0.138, -0.052, 0.022, 0.013)):
    mushroom("mantle_mushroom", V((x, 1.425, z - 0.02)), V((0.35, 1, 0.1)), h, r, mantle_w(V((x, 0, 0))))
for x, z, r in ((-0.150, 0.020, 0.032), (-0.172, -0.030, 0.024), (-0.118, 0.052, 0.020)):
    flower("mantle_flower", V((x, 1.445, z - 0.01)), V((-0.5, 1, 0.5)), r, mantle_w(V((x, 0, 0))))
lathe("mantle_brooch", V((0, 1.398, 0.112)), V((0, 0.25, 1)), [(0.026, -0.006), (0.028, 0.003), (0.022, 0.008), (0.016, 0.007), (0.015, 0.011), (0, 0.013)], "gold", sides=18, weights=SP3)
lathe("mantle_gem", V((0, 1.400, 0.120)), V((0, 0.25, 1)), [(0.014, 0), (0.012, 0.006), (0.006, 0.010), (0, 0.011)], "potion_g", sides=10, weights=SP3)


# --- Hair ----------------------------------------------------------------------------------------

def hair_w(p):
    k = smooth(1.46, 1.58, p.y)
    return {"spine_03": 1 - k, "Head": k}
SC = V((0, 1.652, -0.010)); SR = V((0.0840, 0.126, 0.1290))
def scalp(side_, phi, zeta, lift=0.0):      # side -1/1, phi from the parting down, zeta front to back
    h = math.sqrt(max(0.0, 1 - zeta * zeta))
    d = V((side_ * math.sin(rad(phi)) * h, math.cos(rad(phi)) * h, zeta))
    return SC + V((d.x * (SR.x + lift), d.y * (SR.y + lift), d.z * (SR.z + lift)))
def hairline(zeta): return 118 if zeta < 0.10 else lerp(118, 47, smooth(0.10, 0.74, zeta))
for s in (-1, 1):
    surface("hair_core", lambda u, v: scalp(s, hairline(lerp(0.74, -0.985, u)) * v, lerp(0.74, -0.985, u), -0.003), 22, 9, "auburn", out=lambda p: p - SC, weights=HEAD, smooth_angle=80)
for i in range(330):
    s = random.choice((-1, 1)); z0 = rnd(-0.97, 0.75); end = hairline(max(-0.97, z0 - 0.30)) * rnd(0.93, 1.02); lift = rnd(0.0, 0.006)
    pth = []
    for j in range(8):
        t = j / 7
        zt = max(-0.985, z0 - 0.42 * t ** 1.3 * (1 - max(0, -z0) * 0.8))
        pth.append(scalp(s, min(end * t + 1.0, hairline(zt) + 3), zt, lift + 0.002 * math.sin(t * 5 + i)))
    cord("hair", pth, lambda k: lerp(0.0056, 0.0036, k), "auburn", sides=5, flat=0.5, out=lambda p: p - SC, weights=HEAD)
for i in range(150):     # loose hair down the back, over the cloak
    x = rnd(-1, 1); b = V((x * 0.078, 1.600 + rnd(-0.02, 0.04), -0.060 - 0.050 * math.sqrt(max(0, 1 - x * x))))
    e = V((x * 0.125 + rnd(-0.01, 0.01), 1.215 + 0.05 * abs(x) + rnd(-0.05, 0.05), -0.235 + 0.035 * x * x + rnd(-0.01, 0.01)))
    pth = [b.lerp(e, t) + V((0.010 * math.sin(t * 9 + x * 5), 0, -0.045 * math.sin(math.pi * min(1, t * 1.3)) + 0.006 * math.sin(t * 11 + i))) for t in [j / 9 for j in range(10)]]
    cord("hair_back", pth, lambda k: 0.0072 * (1 - 0.82 * k ** 2.2), "auburn", sides=5, flat=0.5, out=lambda p: V((0, 0, -1)), weights=hair_w)
surface("hair_backcore", lambda u, v: V(((u - 0.5) * 2 * lerp(0.070, 0.105, v), lerp(1.640, 1.285, v), lerp(-0.095, -0.215, v) - 0.030 * math.sin(math.pi * min(1, v * 1.3)) + 0.03 * ((u - 0.5) * 2) ** 2)), 13, 12, "auburn", out=lambda p: V((0, 0, -1)), weights=hair_w, smooth_angle=80)
# A braid over each shoulder, bound with vine and flowers.
front = Draped(skip=("cloak", "gown", "hair", "armvine", "arm_leaf"))
axis = spline([V((0.070, 1.625, 0.000)), V((0.088, 1.545, 0.040)), V((0.092, 1.470, 0.088)), V((0.084, 1.400, 0.140)), V((0.078, 1.300, 0.165)), V((0.076, 1.240, 0.168)), V((0.074, 1.180, 0.168))], 70)
for i, p in enumerate(axis):
    if p.y < 1.47: p.z = max(p.z, front.front(p.x, p.y) + 0.016)
for _ in range(6): axis = [axis[0]] + [(axis[i - 1] + axis[i] * 2 + axis[i + 1]) / 4 for i in range(1, 69)] + [axis[-1]]
for k in range(3):
    pth = []
    for i, p in enumerate(axis):
        t = i / 69; g = 30 * t + k * math.tau / 3; w = 0.0145 * (1 - 0.35 * t)
        d = (axis[min(i + 1, 69)] - axis[max(i - 1, 0)]).normalized(); sx = d.cross(V((0, 0, 1))).normalized(); fz = sx.cross(d)
        pth.append(p + sx * math.sin(g) * w + fz * math.sin(2 * g) * w * 0.48)
    cord("braid", pth, lambda t: 0.0125 * (1 - 0.35 * t), "auburn", sides=8, flat=0.8, out=lambda p: V((0, 0, 1)), weights=hair_w, **L)
e = axis[-1]; dn = (axis[-1] - axis[-4]).normalized()
for i in range(16):
    o = V((rnd(-1, 1), 0, rnd(-1, 1))) * 0.010
    cord("braid_tip", [e + o * 0.5, e + dn * 0.030 + o * 1.3, e + dn * rnd(0.055, 0.075) + o * 0.8], lambda t: 0.0050 * (1 - 0.8 * t), "auburn", sides=5, weights=hair_w, **L)
for i in (66, 40):
    lathe("braid_band", axis[i], (axis[i + 1] - axis[i - 1]).normalized(), [(0.013, -0.010), (0.0175, -0.007), (0.0175, 0.007), (0.013, 0.010)], "gold", sides=14, weights=hair_w, **L)
flower("braid_flower", axis[40] + V((0.004, 0, 0.018)), V((0.2, 0.1, 1)), 0.019, hair_w, **L)


# --- Crown of vine, antlers ------------------------------------------------------------------------

def circ(t, k=0): return V((math.sin(t) * (0.0905 + 0.005 * math.cos(t * 8 + k)), 1.712 + 0.010 * math.cos(t) + 0.006 * math.sin(t * 8 + k), math.cos(t) * (0.1245 + 0.005 * math.cos(t * 8 + k)) - 0.004))
for k in range(2):
    cord("crown", [circ(math.tau * i / 64, k * math.pi) for i in range(64)], 0.0062, ("vine", "wood")[k], loop=True, sides=7, weights=HEAD)
cr = {k: Leaves("crown_" + k, k) for k in ("leafg", "leafd", "leafo")}
for i in range(30):
    t = math.tau * i / 30 + rnd(-0.08, 0.08); p = circ(t); n = V((p.x, 0.0, p.z)).normalized(); tan = V((n.z, 0, -n.x))
    random.choices(tuple(cr.values()), (5, 3, 1))[0].add(p + n * 0.004, tan * random.choice((-1, 1)) + V((0, rnd(0.1, 0.9), 0)) + n * 0.35, n, rnd(0.034, 0.048), 0.0135, 0.2)
for c_ in cr.values(): c_.done(weights=HEAD)
for t, r in ((0.0, 0.021), (0.42, 0.016), (-0.42, 0.016), (1.15, 0.018), (-1.15, 0.018), (2.2, 0.018), (-2.2, 0.018)):
    p = circ(t); n = V((p.x, 0.02, p.z)).normalized(); flower("crown_flower", p + n * 0.010, n, r, HEAD)

def tine(name, pts, r0, r1, n=26, **kw):
    P = spline(pts, n)
    cord(name, P, lambda t: lerp(r0, r1, t ** 0.85) * (1 + 0.07 * math.sin(t * 40) + 0.05 * math.sin(t * 97)), "bone", sides=10, weights=HEAD, **kw)
    return P
beam = [V(p) for p in ((0.046, 1.735, 0.012), (0.070, 1.790, -0.004), (0.118, 1.840, -0.040), (0.172, 1.905, -0.070), (0.205, 1.990, -0.066), (0.196, 2.080, -0.030), (0.168, 2.150, 0.012))]
main = tine("antler", beam, 0.0165, 0.0030, 44, **L)
lathe("antler_burr", V((0.048, 1.740, 0.011)), V((0.4, 1, -0.2)), [(0.014, -0.010), (0.022, -0.004), (0.023, 0.003), (0.016, 0.010)], "bone", sides=14, weights=HEAD, **L)
forks = [((0.075, 1.795, -0.008), (0.084, 1.830, 0.045), (0.082, 1.888, 0.085), (0.074, 1.930, 0.094)), ((0.135, 1.858, -0.052), (0.128, 1.915, -0.015), (0.122, 1.985, 0.010)),
         ((0.185, 1.930, -0.070), (0.238, 1.965, -0.064), (0.272, 2.030, -0.044), (0.276, 2.080, -0.030)), ((0.205, 2.000, -0.064), (0.232, 2.055, -0.096), (0.238, 2.130, -0.108)), ((0.190, 2.095, -0.022), (0.218, 2.140, 0.000), (0.226, 2.190, 0.006))]
for f, r in zip(forks, (0.0115, 0.0100, 0.0105, 0.0090, 0.0065)):
    tine("antler_tine", [V(p) for p in f], r, 0.0016, 20, **L)
ap = Leaves("antler_leaf", "leafg")
wind = []
for i in range(60):      # a vine climbing each antler
    t = i / 59; j = min(42, t * 34); k = int(j); p = main[k].lerp(main[k + 1], j - k); r = 0.0165 * (1 - 0.65 * t) + 0.003
    d = (main[k + 1] - main[k]).normalized(); e1 = d.cross(V((0, 0, 1))).normalized(); e2 = d.cross(e1); g = t * 26
    wind.append(p + (e1 * math.cos(g) + e2 * math.sin(g)) * r)
near = lambda p: p - min(main, key=lambda q: (q - p).length_squared)
vine("antler_vine", wind, 0.0034, HEAD, 0.050, 0.030, near, ap, **L)
ap.done(weights=HEAD, **L)
for i in range(60):      # moss at the roots of the antlers
    k = int(rnd(0, 13)); d = V((rnd(-1, 1), rnd(-0.2, 1), rnd(-1, 1))).normalized(); p = main[k] + d * 0.013
    cord("antler_moss", [p, p + d * 0.010, p + d * 0.016 + V((0, -0.005, 0))], lambda t: 0.0036 * (1 - 0.8 * t), "mossy", sides=4, weights=HEAD, **L)
for i, r in ((14, 0.017), (27, 0.014)):
    flower("antler_flower", main[i] + V((0.004, 0.010, 0.012)), V((0.3, 0.5, 1)), r, HEAD, **L)
tipf = V(forks[2][2])     # charms on a thread
cord("antler_thread", [tipf + V((0, -0.006, 0)), tipf + V((0.002, -0.040, 0)), tipf + V((0, -0.075, 0))], 0.0016, "thread", sides=5, weights=HEAD, **L)
lathe("antler_bead", tipf + V((0, -0.060, 0)), V((0, 1, 0)), [(0, -0.008), (0.007, 0), (0, 0.008)], "gem", sides=8, weights=HEAD, **L)
fe = Leaves("antler_feather", "petal"); fe.add(tipf + V((0, -0.074, 0)), V((0.05, -1, 0.1)), V((0.3, 0, 1)), 0.070, 0.011, 0.05); fe.done(weights=HEAD, **L)


# --- Living staff (grip at the origin, kept upright by the game) ---------------------------------------

ST = dict(group="staff")
shaft = lambda t: V((0.018 * math.sin(t * 8.0) + 0.009 * math.sin(t * 19), lerp(-0.86, 0.56, t), 0.016 * math.cos(t * 7.0) + 0.008 * math.sin(t * 15)))
def trunk(u, v):
    a = u * math.tau; r = lerp(0.0165, 0.0225, v) * (1 + 0.22 * bell(v - 0.22, 0.02) + 0.26 * bell(v - 0.50, 0.02) + 0.24 * bell(v - 0.80, 0.025))
    r *= 1 + 0.22 * pleat(a * 1.5 + v * 20) + 0.06 * math.sin(a * 5 - v * 34)
    return shaft(v) + V((math.sin(a) * r, 0, math.cos(a) * r))
surface("staff_trunk", trunk, 18, 90, "bark", closed=True, out=lambda p: V((p.x, 0, p.z)), smooth_angle=80, **ST)
for i in range(5):       # roots at the foot
    b = around_y(i * 72 + 15); p = shaft(0.03)
    cord("staff_root", spline([p + V((0, 0.07, 0)) + b * 0.010, p + b * 0.022, p + b * 0.034 + V((0, -0.030, 0)), p + b * (0.030 + 0.012 * (i % 2)) + V((0, -0.062, 0))], 12), lambda t: lerp(0.0090, 0.0022, t), "bark", sides=7, **ST)
# The head: a great curl of wood sheltering the crystal, with twigs still in leaf.
top = shaft(1.0)
def curl(t):
    g = lerp(-0.45 * math.pi, 1.28 * math.pi, t); R = lerp(0.112, 0.060, t ** 1.4)
    return V((top.x * (1 - t), 0.745 + math.sin(g) * R * 1.12, top.z * (1 - t) + 0.0)) + V((math.cos(g) * R, 0, 0.018 * math.sin(t * 7)))
neck_ = spline([shaft(0.93), shaft(0.975), top + V((0.010, 0.030, 0)), curl(0.10), curl(0.18)], 16)
P = neck_[:-1] + [curl(lerp(0.18, 1.0, i / 46)) for i in range(47)]
cord("staff_curl", P, lambda t: lerp(0.0215, 0.0060, t ** 1.25) * (1 + 0.10 * math.sin(t * 46)), "bark", sides=11, **ST)
Q = [p + V((math.sin(i * 0.42) * 0.020, math.cos(i * 0.42) * 0.010, math.cos(i * 0.42) * 0.020)) * lerp(1.0, 0.55, i / len(P)) for i, p in enumerate(P)]
cord("staff_strand", Q[:54], lambda t: lerp(0.0095, 0.0030, t), "wood", sides=7, **ST)
stl = {k: Leaves("staff_" + k, k) for k in ("leafg", "leafd", "leafo")}
def twig(a, b, c, n=5):
    S = spline([a, b, c], 12); cord("staff_twig", S, lambda t: lerp(0.0058, 0.0014, t), "bark", sides=6, **ST)
    for i in range(n):
        p = S[min(11, 3 + i * 2)]; random.choices(tuple(stl.values()), (6, 2, 1))[0].add(p, V((rnd(-1, 1), rnd(0.0, 1), rnd(-1, 1))), V((rnd(-0.4, 0.4), 0.5, 1)), rnd(0.042, 0.060), 0.0165, 0.2)
for i, d in ((24, V((0.06, 0.07, 0.02))), (31, V((0.02, 0.10, -0.03))), (39, V((-0.05, 0.085, 0.02))), (46, V((-0.085, 0.03, -0.02))), (17, V((0.085, 0.01, 0.0)))):
    twig(P[i], P[i] + d * 0.55 + V((0, 0.008, 0.01)), P[i] + d)
vp = [shaft(0.30 + 0.66 * t) + V((math.sin(t * 34), 0, math.cos(t * 34))) * 0.0275 for t in [i / 110 for i in range(111)] if abs(0.30 + 0.66 * t - 0.605) > 0.075]
low = [p for p in vp if p.y < 0.0]; high = [p for p in vp if p.y > 0.0]
for seg in (low, high):
    vine("staff_vine", seg, 0.0050, None, 0.085, 0.040, lambda p: V((p.x, 0, p.z)), stl["leafg"], **ST)
for l_ in stl.values(): l_.done(**ST)
for i in range(13):      # a grip of wound vine where she holds it
    y = lerp(-0.100, 0.100, i / 12); c = shaft((y + 0.86) / 1.42)
    cord("staff_wrap", [c + V((math.sin(t) * 0.0245, 0.012 * (t / math.tau - 0.5), math.cos(t) * 0.0245)) for t in [math.tau * k / 14 for k in range(15)]], 0.0088, "leather", flat=0.45, out=lambda p: V((p.x, 0, p.z)), sides=5, **ST)
flower("staff_flower", P[20] + V((0.012, 0.006, 0.020)), V((0.3, 0.2, 1)), 0.032, None, **ST); flower("staff_flower", P[16] + V((-0.004, -0.008, 0.022)), V((-0.2, 0, 1)), 0.023, None, **ST)
mushroom("staff_mushroom", shaft(0.80) + V((0.020, 0, 0.012)), V((1, 0.9, 0.5)), 0.026, 0.016, None, **ST); mushroom("staff_mushroom", shaft(0.775) + V((0.022, 0, 0.004)), V((1, 0.5, 0.2)), 0.020, 0.012, None, **ST)
# Two tendrils hold the crystal in the middle of the curl.
hub = V((0, 0.745, 0))
for i in (50, 22):
    cord("staff_tendril", spline([P[i], P[i].lerp(hub, 0.45) + V((0, 0.010, 0.018)), hub + V((0, 0.034 if i > 40 else -0.036, 0.016)), hub + V((0.010, 0, 0.026))], 16), lambda t: lerp(0.0050, 0.0018, t), "vine", sides=6, **ST)
for s in (0, 1):
    b = V((-0.012 + 0.030 * s, -0.004, 0.026)); c0 = shaft(0.90)
    cord("staff_cord", [c0 + b, c0 + b + V((0.004, -0.050 - 0.03 * s, 0.004)), c0 + b + V((0, -0.10 - 0.05 * s, 0))], 0.0020, "thread", sides=5, **ST)
    fs_ = Leaves("staff_feather", "petal"); fs_.add(c0 + b + V((0, -0.10 - 0.05 * s, 0)), V((0.05, -1, 0.1)), V((0.2, 0, 1)), 0.085, 0.014, 0.06); fs_.done(**ST)

CR = dict(group="crystal")
lathe("crystal", hub, V((0.12, 1, 0)), [(0, -0.058), (0.022, -0.030), (0.029, 0.0), (0.024, 0.030), (0, 0.060)], "glass", sides=6, **CR)
for a, y in ((60, -0.02), (200, 0.012), (310, -0.006)):
    b = around_y(a); lathe("crystal", hub + b * 0.018 + V((0, y, 0)), V((0, 1, 0)) + b * 0.9, [(0, -0.022), (0.0095, -0.008), (0.0105, 0.006), (0, 0.028)], "glass", sides=6, **CR)


OUT = os.path.join(ROOT, "assets/models/druid")
os.makedirs(OUT, exist_ok=True)
made = finish(body, os.path.join(OUT, "druid"), SIZE, SAMPLES,
       scale={"gown_": 0.9, "gown": 0.65, "shift": 0.3, "mantle": 1.1, "antler": 1.2, "crown": 1.3, "bark": 1.2, "hair_core": 0.4, "hair_backcore": 0.4, "hair": 0.6, "braid": 1.2, "crystal": 0.3, "cloak": 0.85})
if SIZE >= 2048:
    shelve(body, "Druid", os.path.join(OUT, "druid"), made, [("Female_Ranger", ["Boots"], "T_Ranger_3_BaseColor")],
           {"staff": "r", "crystal": "r"}, (0.051, 0.171, 0.890), HEROES, face=dict(sex="Female", above=1.42, hands=0.13, brows=(0.10, 0.03, 0.012), tone="Dark_BaseColor"), glow=(0.15, 1.0, 0.13),
           base="Head, arms, boots and skeleton by Quaternius.")
