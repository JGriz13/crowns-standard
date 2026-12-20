"""Builds the Ranger's scale vest, hooded cloak, quiver and crossbow. Run from the project folder:
  blender --background --python tools/blender/ranger.py            (full quality)
  blender --background --python tools/blender/ranger.py -- 512 4   (quick draft: texture size, samples)
Writes assets/models/ranger/ranger.glb and its textures.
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
random.seed(21)
forge.APART = ("cloak", "hood", "quiver", "bolt", "bedroll", "knee", "tabard", "fur")

HEROES = os.path.join(ROOT, "assets/models/heroes")
body = Body(HEROES, "Superhero_Male_FullBody", "Male_Ranger", ["Legs", "Arms", "Boots"])
L = dict(mirror=True)
centre = lambda y: V((0, y, -0.015))
out0 = from_axis(0, -0.015)
side = lambda lim: (lambda v, a: lim / max(abs(math.sin(rad(a))), 0.25))
BELT = {"spine_01": 0.5, "pelvis": 0.5}
SP3 = {"spine_03": 1.0}
HIPL, HIPR = {"pelvis": 0.75, "thigh_l": 0.25}, {"pelvis": 0.75, "thigh_r": 0.25}


# --- Tunic and vest of leaf-shaped scales --------------------------------------

fitted("tunic", lambda v, a: centre(lerp(1.00, 1.505, v)), around_y, 0, 360, 48, 18, lambda v, a: 0.010 + 0.004 * pleat(rad(a) * 6 + v) * (1 - v), body.inside, "moss",
       closed=True, limit=side(0.205), blur=3, weights=chest)
def hem_w(p):           # a short skirt has to follow the thighs almost from the belt down
    l = clamp(0.5 + p.x / 0.20); k = smooth(1.02, 0.80, p.y)
    return {"pelvis": 1 - k, "thigh_l": k * l, "thigh_r": k * (1 - l)}
for n, (a0, a1) in enumerate(((-82, 82), (96, 264))):
    def skirt(u, v):
        a = lerp(a0, a1, u)
        r = lerp(0.182, 0.262, v ** 0.6) + 0.014 * pleat(rad(a) * 6.5 + 0.4) * smooth(0, 0.4, v)
        return centre(lerp(1.05, 0.665 + 0.02 * math.cos(rad(a * 2)), v)) + V((math.sin(rad(a)) * r, 0, math.cos(rad(a)) * r * 0.88))
    surface("skirt%d" % n, skirt, 57, 17, "moss", out=out0, thick=0.005, weights=hem_w, smooth_angle=80, sway=lambda p: 0.15 * smooth(0.95, 0.65, p.y),
            kind_at=lambda u, v: "thread" if 0.86 < v < 0.925 or min(u, 1 - u) < 0.018 else "cloth" if v > 0.925 or 0.80 < v < 0.83 else "moss")

base = Draped(skip=("skirt",))
def neckline(a):         # dips at the throat and under the arms
    to_side = math.degrees(math.asin(clamp(abs(math.sin(rad(a))))))
    return 1.455 - 0.055 * bell(a, 24) - 0.115 * smooth(42, 88, to_side)
verts, faces = [], []
N = 28
for j in range(11):
    y = 1.065 + j * 0.0365
    for i in range(N):
        a = 360 * (i + 0.5 * (j % 2)) / N
        if y + 0.022 > neckline(a if a < 180 else a - 360):
            continue
        n = around_y(a); t = V((n.z, 0, -n.x))
        q = base.around(y, a)
        r = min((q - V((0, y, 0))).length, 0.200 / max(abs(n.x), 0.3)) + 0.007
        c = V((0, y, 0)) + n * r
        w = math.tau * r / N * 0.60; k = len(verts)
        for s_, d_, o_ in ((-0.85, -0.45, 0), (0.85, -0.45, 0), (1.0, 0.15, 0.004), (0.62, 0.62, 0.007), (0, 1.0, 0.009), (-0.62, 0.62, 0.007), (-1.0, 0.15, 0.004), (0, 0.15, 0.0115)):
            verts.append(c + t * s_ * w + V((0, -d_ * 0.036, 0)) + n * o_)
        faces += [(k + p, k + (p + 1) % 7, k + 7) for p in range(7)]
fl = sum((verts[f[1]] - verts[f[0]]).cross(verts[f[2]] - verts[f[0]]).dot(V((verts[f[0]].x, 0, verts[f[0]].z))) for f in faces)
part("scales", verts, faces if fl > 0 else [tuple(reversed(f)) for f in faces], "leaf", thick=0.0032, weights=chest, smooth_angle=25)
# Collar of the vest, laced at the throat.
cols = [V((0, neckline(a if a < 180 else a - 360) + 0.004, 0)) for a in range(0, 360, 10)]
edge = []
for a, c in zip(range(0, 360, 10), cols):
    q = base.around(c.y, a); n = around_y(a)
    edge.append(V((0, c.y, 0)) + n * (min((q - V((0, c.y, 0))).length, 0.200 / max(abs(n.x), 0.3)) + 0.008))
cord("vest_edge", edge, 0.0085, "leather", loop=True, flat=0.7, out=out0, weights=chest)


# --- Belt, tabard, and a hunter's kit -------------------------------------------

def belt(name, y, tilt, turn, r, rx, rz, kind, flat):
    f = lambda a: centre(y + tilt * math.cos(rad(a - turn))) + V((math.sin(rad(a)) * rx, 0, math.cos(rad(a)) * rz))
    cord(name, [f(i * 8) for i in range(45)], r, kind, loop=True, flat=flat, out=out0, weights=BELT)
    return f
b1 = belt("belt", 1.045, 0.0, 0, 0.0245, 0.184, 0.153, "leather", 0.30)
b2 = belt("belt2", 1.005, -0.022, 55, 0.0150, 0.200, 0.172, "leather", 0.35)
bz = b1(0).z
box("buckle", V((0, 1.045, bz + 0.010)), (0.066, 0.058, 0.008), "gold", None, 0.003, weights=BELT)
box("buckle_hole", V((0, 1.045, bz + 0.0135)), (0.044, 0.036, 0.006), "leather", None, 0.001, weights=BELT)
box("buckle_pin", V((0.005, 1.045, bz + 0.018)), (0.052, 0.007, 0.005), "gold", None, 0.001, weights=BELT)
# Tabard in team colour, cut like an oak leaf at the hem, over the front of the tunic.
over = Draped(skip=("belt", "buckle"))
zs = [over.front(0, lerp(1.04, 0.56, i / 24)) if lerp(1.04, 0.56, i / 24) > 0.67 else 0 for i in range(25)]
last = max(z for z in zs[12:20]) if any(zs[12:20]) else 0.22
zs = [max(z, 0.0) or last for z in zs]
for _ in range(5): zs = [max(zs[i], (zs[max(i - 1, 0)] + zs[min(i + 1, 24)]) / 2) for i in range(25)]
def tabard(u, v):
    s = (u - 0.5) * 2; i = min(23, int(v * 24)); z = lerp(zs[i], zs[i + 1], v * 24 - i)
    w = lerp(0.072, 0.098, v) * (1 - 0.12 * abs(math.sin(v * 9)) * smooth(0.5, 1, v))
    y = lerp(1.035, 0.53 + 0.085 * abs(s) ** 1.3, v)
    return V((s * w, y, z + 0.016 - s * s * 0.016 + 0.006 * math.sin(s * 5 + 0.6) * v))
tab_sway = lambda p: 0.3 * smooth(0.95, 0.5, p.y)
surface("tabard", tabard, 21, 31, "cloth", out=lambda p: V((0, 0, 1)), thick=0.005, weights=hem_w, smooth_angle=80, sway=tab_sway,
        kind_at=lambda u, v: "thread" if 0.06 < min(u, 1 - u, (1 - v) * 2.4) < 0.14 else "cloth")
def on_tab(x, y, h): return tabard(0.5 + x, 0.55 - y) + V((0, 0, h))
leaf = [(0, 0.26), (0.10, 0.17), (0.07, 0.14), (0.20, 0.10), (0.13, 0.05), (0.27, -0.02), (0.14, -0.05), (0.18, -0.12), (0.03, -0.12), (0.025, -0.24), (-0.025, -0.24), (-0.03, -0.12), (-0.18, -0.12), (-0.14, -0.05), (-0.27, -0.02), (-0.13, 0.05), (-0.20, 0.10), (-0.07, 0.14), (-0.10, 0.17)]
relief("tabard_leaf", leaf, on_tab, 0.0025, "thread", bevel=0.0, step=0.08, weights=hem_w, sway=tab_sway)

def hang(a, dy, gap): return b2(a) + around_y(a) * gap + V((0, dy, 0))
def pouch(a, w, h, d, wts):
    q = hang(a, -0.040, d / 2 + 0.008); T = turned(a)
    box("pouch", q, (w, h, d), "leather", T, 0.009, weights=wts)
    box("pouch_flap", q + V((0, h * 0.25, 0)) + around_y(a) * 0.004, (w * 1.08, h * 0.54, d * 1.04), "leaf", T, 0.007, weights=wts)
    lathe("pouch_stud", q + around_y(a) * (d / 2 + 0.005) + V((0, h * 0.05, 0)), around_y(a), [(0.009, 0), (0.008, 0.004), (0, 0.006)], "gold", sides=10, weights=wts)
pouch(-36, 0.066, 0.072, 0.036, HIPR); pouch(-118, 0.078, 0.084, 0.044, HIPR); pouch(128, 0.066, 0.070, 0.038, HIPL)
# Hunting knife in a fringed sheath on the left.
a = 62; n = around_y(a); c = hang(a, -0.040, 0.026)
knife("huntknife", c + V((0, 0.030, 0)), V((0, -1, 0)), n, 0.03, 0.0135, handle=0.095, weights=HIPL)
part("sheath", [c + turned(a) @ V(q) for q in [(x * w_ + lean, y, z * t_) for y, w_, t_, lean in ((0.026, 0.023, 0.012, 0), (-0.12, 0.020, 0.010, 0.004), (-0.185, 0.004, 0.005, 0.016)) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]],
     [(3, 2, 1, 0), (8, 9, 10, 11)] + [(4 * j + k, 4 * j + (k + 1) % 4, 4 * j + 4 + (k + 1) % 4, 4 * j + 4 + k) for j in range(2) for k in range(4)], "leather", bevel=0.003, weights=HIPL)
for i in range(6):
    p = c + turned(a) @ V((0.022, -0.02 - i * 0.022, 0))
    cord("sheath_fringe", [p, p + turned(a) @ V((0.016, -0.014, 0.002)), p + turned(a) @ V((0.022, -0.036, 0.0))], 0.0024, "leather", sides=5, weights=HIPL)
for y in (0.005, -0.09):
    cord("sheath_band", [c + V((0, y, 0)) + turned(a) @ V((math.sin(t) * 0.0245, 0, math.cos(t) * 0.0135)) for t in [math.tau * i / 14 for i in range(14)]], 0.0035, "gold", loop=True, sides=6, weights=HIPL)
# Signal horn on the right, capped with bronze.
h0 = hang(-74, -0.02, 0.030); T = turned(-74)
path = [h0 + T @ V((lerp(-0.085, 0.085, t), -0.075 * math.sin(math.pi * (t * 0.85 + 0.08)), 0.012)) for t in [i / 14 for i in range(15)]]
cord("horn", path, lambda t: lerp(0.0085, 0.030, t ** 1.2), "lining", sides=12, weights=HIPR)
for t, r in ((0, 0.0110), (7, 0.0205), (14, 0.0325)):
    d = (path[min(t + 1, 14)] - path[max(t - 1, 0)]).normalized()
    lathe("horn_ring", path[t], d, [(r * 0.8, -0.008), (r, -0.006), (r, 0.006), (r * 0.8, 0.008)], "gold", sides=14, weights=HIPR)
cord("horn_strap", [path[2], path[2].lerp(b2(-84), 0.5) + around_y(-80) * 0.012, b2(-84) + around_y(-84) * 0.006], 0.0040, "leather", weights=HIPR)
cord("horn_strap", [path[11], path[11].lerp(b2(-62), 0.5) + around_y(-64) * 0.012, b2(-62) + around_y(-62) * 0.006], 0.0040, "leather", weights=HIPR)

# Baldric that carries the quiver: right shoulder to left hip.
hull = Draped(skip=("skirt", "belt", "buckle", "tabard", "pouch", "huntknife", "sheath", "horn"))
def strap(a):
    y = 1.275 + 0.180 * math.cos(rad(a + 42))
    r = min((hull.around(y, a) - V((0, y, 0))).length, 0.206 / max(abs(math.sin(rad(a))), 0.3))
    return V((0, y, 0)) + around_y(a) * (r + 0.004)
pts = [strap(i * 9) for i in range(40)]
for _ in range(2): pts = [(pts[i - 1] + pts[i] * 2 + pts[(i + 1) % 40]) / 4 + V((pts[i].x, 0, pts[i].z)).normalized() * 0.0012 for i in range(40)]
cord("baldric", pts, 0.0240, "leather", loop=True, flat=0.28, sides=8, out=out0, weights=chest)
p = strap(6); box("baldric_buckle", p + V((0, 0, 0.010)), (0.044, 0.052, 0.006), "gold", Matrix.Rotation(rad(38), 3, "Z"), 0.003, weights=chest)
box("baldric_hole", p + V((0, 0, 0.0125)), (0.026, 0.034, 0.006), "leather", Matrix.Rotation(rad(38), 3, "Z"), 0.001, weights=chest)


# --- Arms --------------------------------------------------------------------

arm_c = lambda x: V((x, 1.456, -0.069))
off_arm = lambda p: V((0, p.y - 1.456, p.z + 0.069))
armfit = body.outside(0.13)
UP, FORE = {"upperarm_l": 0.82, "clavicle_l": 0.18}, {"lowerarm_l": 1.0}
fitted("sleeve", lambda v, a: arm_c(lerp(0.165, 0.375, v)), around_x, 0, 360, 28, 12, lambda v, a: 0.012 + 0.010 * v + 0.003 * math.sin(v * 22 + math.sin(rad(a)) * 2), armfit, "moss", closed=True, blur=2,
       limit=lambda v, a: 0.098, thick=0.004, weights=arm, smooth_angle=80, **L)
def cap(name, x0, x1, r0, r1, half_, points, kind, w, **kw):
    """A shoulder lame with a scalloped, leaf-like edge."""
    def f(u, v):
        a = lerp(-half_, half_, u)
        sc = 0.018 * abs(math.sin(u * math.pi * points)) * v * v
        x = lerp(x0, x1, v) + sc - 0.026 * (abs(u - 0.5) * 2) ** 2 * v
        return V((x, 1.456, -0.066)) + around_x(a) * (lerp(r0, r1, v) + 0.014 * math.sin(math.pi * v) + 0.004 * abs(math.sin(u * math.pi * points)))
    pts = surface(name, f, 36, 8, kind, out=off_arm, thick=0.005, bevel=0.0015, weights=w, **kw)
    rim(name, pts, 0.0050, "leather", out=off_arm, weights=w, **kw)
    for i in range(points):
        u = (i + 0.5) / points
        rivet(name + "_stud", f(u, 0.55), around_x(lerp(-half_, half_, u)), 0.0070, "gold", weights=w, **kw)
cap("cap1", 0.140, 0.262, 0.088, 0.118, 100, 5, "leaf", UP, **L)
cap("cap2", 0.240, 0.312, 0.098, 0.104, 94, 5, "leaf", {"upperarm_l": 1.0}, **L)
cap("cap3", 0.292, 0.360, 0.084, 0.090, 88, 5, "leaf", {"upperarm_l": 1.0}, **L)
# Bracers laced on the inside; the left one carries spare bolts.
def brace(v, a): return 0.012 + 0.007 * (1 - v) ** 3 + 0.004 * bell(a, 25)
fitted("bracer", lambda v, a: arm_c(lerp(0.505, 0.675, v)), around_x, 0, 360, 32, 10, brace, armfit, "leather", closed=True, blur=5, rims=0.0052, rim_kind="leaf", thick=0.005, bevel=0.0015, weights=FORE, **L)
for x in (0.535, 0.590, 0.645):
    cord("bracer_strap", [arm_c(x) + around_x(a) * (armfit(arm_c(x), around_x(a)) + 0.0180) for a in range(0, 360, 18)], 0.0082, "leaf", loop=True, flat=0.4, out=off_arm, weights=FORE, **L)
def guard(u, v):
    a = lerp(-34, 34, u); s = abs(u - 0.5) * 2
    x = lerp(0.512 + 0.018 * s, 0.668 - 0.030 * s, v)
    return arm_c(x) + around_x(a) * (armfit(arm_c(x), around_x(a)) + 0.024 + 0.006 * bell(u - 0.5, 0.14))
pts = surface("armleaf", guard, 11, 10, "leaf", out=off_arm, thick=0.004, bevel=0.0012, weights=FORE, **L)
cord("armleaf_vein", [guard(0.5, i / 9) + V((0, 0.0005, 0)) for i in range(10)], 0.0028, "gold", sides=5, out=off_arm, weights=FORE, **L)
for s in (-1, 1):
    for v in (0.25, 0.45, 0.65):
        cord("armleaf_vein", [guard(0.5, v), guard(0.5 + s * 0.34, v + 0.17)], 0.0018, "gold", sides=5, out=off_arm, weights=FORE, **L)

def bolt(name, tail, tip, w, fletch=0.013, **kw):
    """A crossbow bolt with team-coloured fletching at the tail."""
    d = (tip - tail).normalized(); ln = (tip - tail).length
    s1 = d.cross(V((0.3, 0.2, 1))).normalized()
    cord(name, [tail, tail.lerp(tip, 0.5), tip - d * 0.020], 0.0042, "wood", sides=6, weights=w, **kw)
    lathe(name + "_head", tip - d * 0.024, d, [(0.0045, 0), (0.0090, 0.004), (0.0060, 0.016), (0, 0.030)], "steel", sides=4, weights=w, **kw)
    for k in range(3):
        o = Matrix.Rotation(math.tau * k / 3, 3, d) @ s1
        a0, a1 = tail + d * 0.006, tail + d * min(0.062, ln * 0.4)
        part(name + "_vane", [a0 + o * 0.003, a1 + o * 0.003, a1 + o * 0.005 - d * 0.006, a0 + o * fletch + d * 0.012, a0 + o * fletch - d * 0.004], [(0, 1, 2, 3, 4)], "cloth", thick=0.0015, weights=w, **kw)


# --- Legs --------------------------------------------------------------------

legfit = body.outside(0.12)
leg_at = lambda y: V((0.114, y, -0.045))
off_leg = from_axis(0.114, -0.045)
KNEE = {"thigh_l": 0.45, "calf_l": 0.55}
def knee(u, v):
    a = lerp(-84, 84, u); s = abs(u - 0.5) * 2
    y = lerp(0.625 - 0.03 * s * s, 0.440 + 0.045 * s * s, v)
    return leg_at(y) + around_y(a) * (0.074 + 0.022 * math.sin(math.pi * v) ** 0.8 + 0.016 * bell(a, 22) * math.sin(math.pi * v)) + V((0, 0, 0.010))
pts = surface("knee", knee, 25, 12, "leaf", out=off_leg, thick=0.006, bevel=0.0018, weights=KNEE, **L)
rim("knee", pts, 0.0058, "leather", out=off_leg, weights=KNEE, **L)
cord("knee_vein", [knee(0.5, lerp(0.08, 0.92, i / 9)) + V((0, 0, 0.001)) for i in range(10)], 0.0032, "gold", sides=5, out=off_leg, weights=KNEE, **L)
for y in (0.600, 0.470):
    cord("kneestrap", [leg_at(y) + around_y(a) * (legfit(leg_at(y), around_y(a)) + 0.018) for a in range(0, 360, 15)], 0.0090, "leather", loop=True, flat=0.4, out=off_leg, weights={"thigh_l": 1.0} if y > 0.54 else {"calf_l": 1.0}, **L)
# Wrapped shins above the boots.
for i in range(5):
    y0 = 0.200 + i * 0.044
    cord("wrap", [leg_at(y0 + 0.020 * math.sin(rad(a + 40 * (i % 2)))) + around_y(a) * (legfit(leg_at(y0), around_y(a)) + 0.006) for a in range(0, 360, 15)], 0.0150, "leather", loop=True, flat=0.28, out=off_leg, weights={"calf_l": 1.0}, **L)


# --- Fur -----------------------------------------------------------------------

def tuft(name, root, d, ln, r, w, droop=0.5, **kw):
    pth, p, d = [], root.copy(), d.normalized()
    for j in range(4):
        pth.append(p.copy()); p = p + d * ln / 3
        d = (d + V((0, -droop, 0))).normalized()
    cord(name, pth, lambda t: r * (1 - t ** 1.5 * 0.88), "fur", sides=4, flat=0.6, weights=w, **kw)
for i in range(150):     # boot cuffs
    a = random.uniform(0, 360); y = 0.425 + random.uniform(-0.012, 0.018); n = around_y(a)
    tuft("bootfur", leg_at(y) + n * (legfit(leg_at(y), n) + 0.004), n + V((random.uniform(-0.3, 0.3), 0.25, random.uniform(-0.3, 0.3))), random.uniform(0.045, 0.062), 0.0085, {"calf_l": 1.0}, 0.7, **L)
def mantle_at(a, v):     # a pelt over the shoulders, under the hood
    n = around_y(a); r = lerp(0.086, 0.250, v)
    return V((n.x * r, lerp(1.575, 1.435, v ** 0.9), n.z * r * 0.78 - 0.035))
def pelt_w(p):
    k = clamp((abs(p.x) - 0.12) / 0.14) * 0.55
    return {"spine_03": 1 - k, ("upperarm_l" if p.x > 0 else "upperarm_r"): k}
surface("pelt", lambda u, v: mantle_at(u * 360, v), 48, 7, "brown", closed=True, out=lambda p: V((p.x, 0.3, p.z + 0.035)), weights=pelt_w, smooth_angle=80)
for i in range(620):
    a = random.uniform(0, 360); v = random.random() ** 0.75; n = around_y(a)
    tuft("fur", mantle_at(a, v), V((n.x, 0.10, n.z)) + V((random.uniform(-0.35, 0.35), random.uniform(0, 0.3), random.uniform(-0.35, 0.35))), random.uniform(0.050, 0.075), random.uniform(0.008, 0.0115), pelt_w(mantle_at(a, v)), 0.45)


# --- Hood, face ------------------------------------------------------------------

def neck_w(p):
    k = smooth(1.52, 1.62, p.y)
    return {"spine_03": 1 - k, "Head": k}
SEC = [(0.070, 0.099, 1.832), (0.040, 0.112, 1.864), (0.000, 0.120, 1.876), (-0.050, 0.122, 1.872), (-0.100, 0.114, 1.846), (-0.145, 0.092, 1.798), (-0.185, 0.060, 1.728), (-0.225, 0.026, 1.655), (-0.250, 0.002, 1.610)]
def hood(u, v):
    t = v * (len(SEC) - 1); i = min(len(SEC) - 2, int(t)); t -= i
    z, w, top = (lerp(SEC[i][k], SEC[i + 1][k], t) for k in range(3))
    th = lerp(-148, 148, u); c, s = math.cos(rad(th)), math.sin(rad(th))
    mid, low = lerp(1.700, 1.615, smooth(0.45, 1.0, v)), lerp(1.515, 1.560, smooth(0.5, 1.0, v))
    y = mid + (top - mid) * max(0, c) ** 0.78 if c > 0 else mid + (mid - low) * c / abs(math.cos(rad(148)))
    peak = 0.046 * max(0, c) ** 3 * (1 - v) ** 3 - 0.020 * max(0, -c) * (1 - v) ** 2
    cr = 0.005 * math.sin(v * 22 + abs(s) * 4) * smooth(0.05, 0.3, v) * (1 - v) + 0.004 * math.sin(th * 0.09 + v * 8) * v
    return V((s * (w + cr + 0.014 * max(0, -c) * (1 - v)), y + cr * max(0, c), z + peak))
surface("hood", hood, 41, 33, "moss", out=lambda p: p - V((0, 1.69, -0.04)), thick=0.007, weights=neck_w, smooth_angle=80, kind_at=lambda u, v: "cloth" if 0.03 < v < 0.11 else "thread" if 0.11 < v < 0.145 else "moss")
cord("hood_edge", [hood(i / 40, 0.0) for i in range(41)], 0.0068, "leather", out=lambda p: V((0, 0, 1)), weights=neck_w)
cord("hood_seam", [hood(0.5, v) + V((0, 0.001, 0)) for v in [lerp(0.15, 0.8, i / 18) for i in range(19)]], 0.0030, "leather", sides=5, out=lambda p: V((0, 1, 0)), weights=neck_w)
# Short, full beard and a fringe of hair.
def beard_w(p):
    k = smooth(1.58, 1.48, p.y) * 0.5
    return {"Head": 1 - k, "spine_03": k}
surface("beard_core", lambda u, v: V(((u - 0.5) * 2 * 0.060 * (1 - 0.45 * v ** 2), lerp(1.632 + 0.035 * (abs(u - 0.5) * 2) ** 2, 1.540, v), 0.092 + 0.012 * math.sin(math.pi * v) - 0.062 * (abs(u - 0.5) * 2) ** 2)), 13, 8, "brown", out=lambda p: V((0, 0, 1)), thick=0.012, weights=beard_w, smooth_angle=80)
for i in range(190):
    s = random.uniform(-1, 1); t = random.random()
    root = V((0.070 * s, 1.598 + 0.080 * s * s + t * 0.030 * (1 - abs(s) * 0.5), 0.096 - 0.088 * s * s + 0.003 * t))
    ln = lerp(0.085, 0.045, abs(s)) * random.uniform(0.8, 1.15)
    d = V((0.45 * s, -1.0, 0.45 * (1 - abs(s)) + 0.08)).normalized()
    cord("beard", [root, root + d * ln * 0.45 + V((0, 0, 0.006)), root + d * ln * 0.8, root + d * ln + V((-0.008 * s, 0, -0.006))], lambda k: 0.0052 * (1 - k ** 2 * 0.85), "brown", sides=5, flat=0.6, out=lambda p: V((0, 0, 1)), weights=beard_w)
for s in (-1, 1):
    for i in range(10):
        t = i / 9
        root = V((s * (0.003 + 0.016 * t), 1.655 - 0.003 * t, 0.114 - 0.008 * t))
        cord("beard_tache", [root, root + V((s * 0.016, -0.008, 0.004)), root + V((s * 0.030, -0.028, -0.006)), root + V((s * 0.036, -0.052, -0.012))], lambda k: 0.0048 * (1 - k ** 2 * 0.8), "brown", sides=5, weights=HEAD)
    for i in range(20):
        t = random.random()
        root = V((s * (0.030 + 0.050 * t), 1.805 - 0.030 * t, 0.082 - 0.045 * t))
        cord("lock", [root, root + V((s * 0.012, -0.030, 0.016)), root + V((s * 0.016, -0.065, 0.012)), root + V((s * 0.010, -0.085 - 0.06 * t, 0.006))], lambda k: 0.0052 * (1 - k ** 2 * 0.85), "brown", sides=5, flat=0.6, weights=HEAD)


# --- Cloak, quiver, bedroll -----------------------------------------------------------

def cloak(u, v):
    s = (u - 0.5) * 2
    w = lerp(0.195, 0.385, v ** 0.8)
    ph = s * 9.2 + 0.6 * math.sin(s * 2.8 + v * 1.5)
    fold = (pleat(ph) * 0.060 - 0.022 + math.sin(s * 24 + v * 2.2) * 0.006) * smooth(0.02, 0.5, v)
    z = lerp(-0.185, -0.400, v ** 0.72) + s * s * lerp(0.055, 0.15, v) - fold
    tooth = abs(((u * 13) % 1) - 0.5) * 2           # the hem is cut into leaf points
    hem = 0.255 + 0.055 * tooth ** 1.4 + 0.07 * s * s
    return V((s * w, lerp(1.485 + 0.016 * (1 - s * s), hem, v), z))
def cloak_w(p):
    v = clamp((1.49 - p.y) / 1.2)
    k = smooth(0.0, 0.5, v); g = smooth(0.5, 1.0, v) * 0.35; s = clamp(0.5 + p.x / 0.4)
    return {"spine_03": 1 - k, "pelvis": k * (1 - g), "thigh_l": k * g * s, "thigh_r": k * g * (1 - s)}
sway_c = lambda p: clamp((1.45 - p.y) / 1.2) ** 2
def cloak_kind(u, v):
    e = min(min(u, 1 - u) * 0.75, (1 - v))
    return "cloth" if 0.02 < e < 0.105 else "thread" if 0.105 < e < 0.128 else "moss"
surface("cloak", cloak, 105, 48, "moss", out=lambda p: V((0, 0, -1)), weights=cloak_w, smooth_angle=80, sway=sway_c, kind_at=cloak_kind)
surface("cloak_lining", lambda u, v: cloak(u, v) + V((0, 0, 0.005)), 105, 30, "cloth", out=lambda p: V((0, 0, 1)), weights=cloak_w, smooth_angle=80, sway=sway_c)
for s in (-1, 1):       # leaf clasps and the chain between them
    c = V((s * 0.105, 1.440, 0.148))
    relief("clasp", [(x * 0.115, y * 0.115) for x, y in leaf], lambda x, y, h: c + V((x, y, h - abs(x) * 0.5)), 0.006, "gold", bevel=0.0015, step=0.01, weights=SP3)
for k in range(2):
    cord("clasp_chain", [V((x, 1.432 - k * 0.012 - (0.030 + 0.016 * k) * (1 - (x / 0.10) ** 2), 0.158 + 0.012 * (1 - (x / 0.10) ** 2))) for x in [lerp(-0.10, 0.10, i / 14) for i in range(15)]], lambda t: 0.0030 + 0.0012 * math.sin(t * 90), "gold", sides=6, weights=SP3)

q0, q1 = V((0.115, 1.050, -0.338)), V((-0.085, 1.500, -0.272))
ax = (q1 - q0).normalized(); QL = (q1 - q0).length
lathe("quiver", q0, ax, [(0, -0.012), (0.034, -0.010), (0.046, 0.0), (0.050, 0.02), (0.052, 0.15), (0.058, QL * 0.75), (0.066, QL), (0.056, QL), (0.050, QL * 0.8)], "leather", sides=22, weights=SP3)
for h, r in ((0.015, 0.053), (0.16, 0.0545), (QL * 0.72, 0.0600), (QL - 0.006, 0.0685)):
    lathe("quiver_band", q0 + ax * h, ax, [(r - 0.004, -0.013), (r + 0.002, -0.011), (r + 0.002, 0.011), (r - 0.004, 0.013)], "leaf" if h > 0.1 and h < QL * 0.7 else "gold", sides=22, weights=SP3)
qx = ax.cross(V((0, 0, 1))).normalized(); qy = qx.cross(ax)
if qy.z > 0: qy = -qy
relief("quiver_leaf", [(x * 0.22, y * 0.22) for x, y in leaf], lambda x, y, h: q0 + ax * (0.295 + y) + qx * math.sin(x / 0.058) * (0.058 + h) + qy * math.cos(x / 0.058) * (0.058 + h), 0.004, "gold", bevel=0.001, step=0.01, weights=SP3)
for i in range(11):
    t = math.tau * i / 8 if i < 8 else math.tau * (i - 8) / 3
    r = 0.040 if i < 8 else 0.016
    o = qx * math.sin(t) * r + qy * math.cos(t) * r
    top_ = q0 + ax * (QL + random.uniform(0.075, 0.125)) + o * 1.35
    bolt("bolt", top_, q0 + ax * (QL - 0.14) + o, SP3, 0.0155)
# Bedroll slung below the quiver.
rx = V((1, 0.10, 0)).normalized(); rc = V((0.0, 1.005, -0.362))
lathe("bedroll", rc, rx, [(0, -0.165), (0.030, -0.168), (0.052, -0.160), (0.056, -0.10), (0.055, 0.0), (0.056, 0.10), (0.052, 0.160), (0.030, 0.168), (0, 0.165)], "lining", sides=20, weights={"spine_01": 0.6, "pelvis": 0.4})
for x in (-0.095, 0.095):
    lathe("bedroll_strap", rc + rx * x, rx, [(0.055, -0.013), (0.061, -0.011), (0.061, 0.011), (0.055, 0.013)], "leather", sides=20, weights={"spine_01": 0.6, "pelvis": 0.4})


# --- Crossbow: held like a pistol, the bolt flies towards -Z ---------------------------------

XB = dict(group="crossbow")
def stock(u, v):          # tiller: deep at the trigger, slim at the nose, a shaped butt
    prof_ = [(0.215, 0.010, 0.020, 0.046), (0.190, 0.014, 0.022, 0.050), (0.120, 0.026, 0.018, 0.032), (0.060, 0.040, 0.019, 0.027), (0.0, 0.052, 0.023, 0.032), (-0.080, 0.058, 0.024, 0.031), (-0.180, 0.063, 0.020, 0.024), (-0.300, 0.066, 0.018, 0.020), (-0.420, 0.067, 0.016, 0.017), (-0.440, 0.067, 0.012, 0.013)]
    t = v * (len(prof_) - 1); i = min(len(prof_) - 2, int(t)); t -= i
    z, y, w, h = (lerp(prof_[i][k], prof_[i + 1][k], t) for k in range(4))
    a = u * math.tau; c, s = math.cos(a), math.sin(a)
    q = lambda x: math.copysign(abs(x) ** 0.62, x)        # a squared-off oval
    return V((q(s) * w, y + q(c) * h, z))
surface("xb_stock", stock, 24, 40, "wood", closed=True, out=lambda p: p - V((0, 0.05, p.z)), smooth_angle=50, **XB)
part("xb_butt", [V((x * 0.021, 0.010 + y * 0.048, 0.2155 + z)) for z in (0, 0.010) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], "gold", bevel=0.004, **XB)
lathe("xb_grip", V((0, -0.005, 0.010)), V((0, 1, 0.16)), [(0, -0.088), (0.017, -0.085), (0.021, -0.07), (0.0175, -0.045), (0.0185, -0.015), (0.0165, 0.015), (0.020, 0.040)], "leather", sides=14, squash=(1.25, 0.95), **XB)
for i in range(6):
    y = -0.070 + i * 0.016
    cord("xb_wrap", [V((math.sin(t) * 0.0185, y - 0.003, 0.010 + y * 0.16 + math.cos(t) * 0.0235)) for t in [math.tau * k / 14 for k in range(14)]], 0.0035, "leaf", loop=True, sides=5, **XB)
cord("xb_trigger", [V((0, 0.030, -0.030)), V((0, 0.008, -0.042)), V((0, -0.014, -0.036)), V((0, -0.026, -0.044))], 0.0042, "steel", **XB)
cord("xb_guard", [V((0, 0.026, -0.085)), V((0, -0.010, -0.080)), V((0, -0.034, -0.052)), V((0, -0.040, -0.010))], 0.0042, "gold", flat=0.5, out=lambda p: V((0, 1, 1)), **XB)
# Flight groove, nut and steel side plates.
box("xb_rail", V((0, 0.0885, -0.270)), (0.014, 0.007, 0.300), "steel", None, 0.002, **XB)
lathe("xb_nut", V((-0.013, 0.088, -0.122)), V((1, 0, 0)), [(0, 0), (0.015, 0.001), (0.015, 0.025), (0, 0.026)], "steel", sides=14, **XB)
for s in (-1, 1):
    relief("xb_plate", [(-0.060, -0.013), (0.050, -0.016), (0.075, 0.0), (0.050, 0.016), (-0.060, 0.013), (-0.080, 0.0)], lambda x, y, h: V((s * (0.0235 + h), 0.060 + y, -0.100 - x * s * -s)), 0.004, "gold", bevel=0.001, step=0.02, **XB)
    for z in (-0.045, -0.150):
        rivet("xb_rivet", V((s * 0.026, 0.060, z)), V((s, 0, 0)), 0.0060, "steel", **XB)
# The bow itself: layered steel, curling forward then back at the tips.
def limb(t): x = t * 0.285; return V((x, 0.072, -0.415 + 0.165 * abs(t) ** 2.0 - 0.060 * max(0, abs(t) - 0.72) / 0.28 * abs(t)))
def prod(name, r0, r1, lift, t1, kind):
    cord(name, [limb(t) + V((0, 0, lift)) for t in [lerp(-t1, t1, i / 28) for i in range(29)]], lambda k: lerp(r0, r1, abs(k - 0.5) * 2), kind, flat=0.42, sides=10, out=lambda p: V((0, 0, 1)), **XB)
prod("xb_limb", 0.0205, 0.0080, 0.0, 1.0, "steel"); prod("xb_limb2", 0.0180, 0.0110, 0.009, 0.62, "leaf"); prod("xb_limb3", 0.0165, 0.0110, 0.017, 0.34, "steel")
for t in (-0.60, -0.32, 0.32, 0.60):
    c = limb(t); d = (limb(t + 0.02) - limb(t - 0.02)).normalized()
    lathe("xb_bind", c + V((0, 0, 0.004)), d, [(0.019, -0.010), (0.0215, -0.007), (0.0215, 0.007), (0.019, 0.010)], "gold", sides=14, squash=(1.0, 0.70), **XB)
for s in (-1, 1):       # leaf finials
    e = limb(s * 1.0)
    cord("xb_tip", [e, e + V((s * 0.012, 0, -0.010)), e + V((s * 0.016, 0, -0.026))], lambda t: 0.0095 * (1 - t * 0.8), "gold", **XB)
lathe("xb_lash", V((0, 0.068, -0.402)), V((0, 0, 1)), [(0.022, -0.022), (0.030, -0.018), (0.030, 0.018), (0.022, 0.022)], "leather", sides=16, **XB)
e0, e1, nck = limb(-0.97), limb(0.97), V((0, 0.0945, -0.130))
cord("xb_string", [e0 + V((0, 0, 0.006)), nck + V((-0.016, 0, -0.004)), nck, nck + V((0.016, 0, -0.004)), e1 + V((0, 0, 0.006))], 0.0030, "lining", sides=6, **XB)
cord("xb_serve", [nck + V((x, 0, -0.004 * abs(x) / 0.02)) for x in (-0.022, -0.01, 0, 0.01, 0.022)], 0.0044, "cloth", sides=6, **XB)
# Foot stirrup and sight.
cord("xb_stirrup", [V((math.sin(t) * 0.040, 0.066, -0.468 - math.cos(t) * 0.036)) for t in [math.tau * i / 22 for i in range(22)]], 0.0055, "steel", loop=True, **XB)
cord("xb_sight", [V((-0.012, 0.094, -0.060)), V((-0.012, 0.120, -0.058)), V((0, 0.128, -0.058)), V((0.012, 0.120, -0.058)), V((0.012, 0.094, -0.060))], 0.0030, "gold", sides=6, **XB)
bolt("xb_loaded", V((0, 0.0985, -0.130)), V((0, 0.0985, -0.505)), None, 0.0150, **XB)
for i, a in enumerate((0.0, 0.5)):     # feathers tied under the nose
    p = V((0.018 * (1 if i else -1), 0.045, -0.375))
    surface("xb_feather", lambda u, v: p + V(((u - 0.5) * 0.020 * math.sin(math.pi * min(1, 0.15 + v * 0.9)), -v * (0.085 + 0.02 * i), 0.012 * v * (1 if i else -1) + 0.010 * v * v)), 5, 10, "cloth", out=lambda q: V((0, 0, -1)), thick=0.0018, smooth_angle=80, kind_at=lambda u, v: "white" if v > 0.7 else "cloth", **XB)


OUT = os.path.join(ROOT, "assets/models/ranger")
os.makedirs(OUT, exist_ok=True)
made = finish(body, os.path.join(OUT, "ranger"), SIZE, SAMPLES,
       scale={"xb_": 1.5, "hood": 1.25, "scales": 1.2, "quiver": 1.2, "cloak_lining": 0.7, "fur": 0.5, "bootfur": 0.4, "pelt": 0.4, "tunic": 0.5, "cap": 1.2, "tabard": 1.2, "clasp": 1.5, "bolt": 0.8})
if SIZE >= 2048:
    shelve(body, "Ranger", os.path.join(OUT, "ranger"), made, [("Male_Ranger", ["Legs", "Arms", "Boots"], "T_Ranger_BaseColor")],
           {"crossbow": "r aim"}, (0.051, 0.171, 0.890), HEROES, face=dict(sex="Male", above=1.47, hands=False, brows=(0.045, 0.022, 0.012), tone="Dark"),
           base="Head, trousers, gloves, boots and skeleton by Quaternius.")
