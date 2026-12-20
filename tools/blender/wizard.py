"""Builds the Wizard's robes, hat, beard and staff. Run from the project folder:
  blender --background --python tools/blender/wizard.py            (full quality)
  blender --background --python tools/blender/wizard.py -- 512 4   (quick draft: texture size, samples)
Writes assets/models/wizard/wizard.glb and its textures.
Full-quality runs also save a complete, reusable copy in the model library (see forge.py).
"""
import sys, os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from forge import *
import forge
from mathutils import Matrix

ROOT = os.path.dirname(os.path.dirname(HERE))
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SIZE = int(args[0]) if args else 2048
SAMPLES = int(args[1]) if len(args) > 1 else 48
random.seed(11)
forge.APART = ("stole", "beard", "hat", "brim", "book", "sleeve")

HEROES = os.path.join(ROOT, "assets/models/heroes")
body = Body(HEROES, "Superhero_Male_FullBody", "Male_Peasant", ["Feet"])
L = dict(mirror=True)
centre = lambda y: V((0, y, -0.015))
ring = lambda u: (math.sin(u * math.tau), math.cos(u * math.tau))     # x, z; u = 0 is the front
out0 = from_axis(0, -0.015)


# --- Robes -----------------------------------------------------------------

def robe_w(p):
    if p.y > 1.03:
        w = chest(p)
        k = smooth(0.15, 0.22, abs(p.x)) * smooth(1.30, 1.42, p.y) * 0.5
        w = {b: v * (1 - k) for b, v in w.items()}
        w["upperarm_l" if p.x > 0 else "upperarm_r"] = k
        return w
    return legs(p)

# Chest of the robe: loose cloth, bloused over the belt and crossed over in front.
side = lambda lim: (lambda v, a: lim / max(abs(math.sin(rad(a))), 0.25))
fitted("robe_top", lambda v, a: centre(lerp(1.03, 1.50, v)), around_y, 0, 360, 72, 22,
       lambda v, a: 0.022 + 0.020 * bell(v - 0.16, 0.10) + 0.006 * pleat(rad(a) * 7 + v * 2.2) * (1 - v) + 0.004 * math.sin(v * 24 + math.sin(rad(a) * 3) * 2) * bell(v - 0.3, 0.25),
       body.inside, "robe", closed=True, limit=side(0.215), blur=4, weights=robe_w)
cross = lambda s: [V((lerp(0.075, -0.10, t) * s, lerp(1.485, 1.06, t), 0)) for t in [i / 14 for i in range(15)]]

# Inner gown: pale linen seen through the open front, down to the ankles.
def gown(u, v):
    x, z = ring(u)
    a = u * math.tau
    r = lerp(0.165, 0.265, v ** 0.8) + 0.020 * pleat(a * 8) * smooth(0, 0.3, v)
    return centre(lerp(1.05, 0.075, v)) + V((x * r, 0, z * r * lerp(0.84, 0.96, v)))
surface("gown", gown, 96, 16, "lining", closed=True, out=out0, weights=legs, smooth_angle=80, sway=lambda p: 0.12 * smooth(0.9, 0.1, p.y),
        kind_at=lambda u, v: "thread" if 0.88 < v < 0.95 else "lining")

# Outer robe: heavy starry cloth, open in front, with deep folds and a wide gold border.
crowd = lambda u: u - 0.8 * math.sin(u * math.tau) / math.tau        # columns gather at the front edges, so the border runs straight
def coat(u, v):
    u = crowd(u)
    a = lerp(13, 347, u)
    e = min(u, 1 - u)
    r = lerp(0.186, 0.345, v ** 0.72)
    folds = pleat(rad(a) * 5.5 + 0.5 * math.sin(rad(a) * 2 + v)) * 0.052 + 0.006 * math.sin(rad(a) * 19 + v * 2)
    r += (folds - 0.014) * smooth(0.02, 0.45, v) * smooth(0.0, 0.05, e)
    r += 0.006 * smooth(0.06, 0.0, e) * v               # the front edges turn outward
    y = lerp(1.055, 0.045 + 0.030 * smooth(0.12, 0.0, e) + 0.008 * math.sin(rad(a) * 11), v)
    return centre(y) + V((math.sin(rad(a)) * r, 0, math.cos(rad(a)) * r * lerp(0.84, 0.97, v) - 0.03 * v * (1 - math.cos(rad(a))) * 0.5))
def coat_kind(u, v):
    u = crowd(u)
    e = min(min(u, 1 - u) * 1.9, (1 - v) * 1.0)
    return "thread" if e < 0.032 or 0.046 < e < 0.055 else "starry"
surface("coat", coat, 151, 56, "starry", out=out0, thick=0.007, weights=legs, kind_at=coat_kind, smooth_angle=80, sway=lambda p: 0.18 * smooth(0.9, 0.1, p.y))

# Sleeves: close at the shoulder, opening into long hanging bells.
arm_c = lambda x: V((x, 1.456, -0.068))
off_arm = lambda p: V((0, p.y - 1.456, p.z + 0.068))
def sleeve(u, v):
    a = u * 360                              # 0 = up, 90 = front, 270 = back (hangs down when the elbow bends)
    d = around_x(a)
    x = lerp(0.145, 0.665, v)
    open_ = smooth(0.42, 1.0, v)
    r = lerp(0.092, 0.066, smooth(0, 0.35, v)) + 0.040 * open_
    r += 0.0065 * math.sin(v * 46 + math.sin(rad(a)) * 2.4) * bell(v - 0.50, 0.16)          # crumples at the elbow
    r += 0.012 * pleat(rad(a) * 4 + 1) * open_
    hang = max(0.0, -d.z * 0.85 - d.y * 0.35)
    r += 0.150 * open_ ** 1.5 * hang ** 1.6
    x += 0.045 * open_ ** 2 * hang - 0.035 * open_ ** 2 * max(0, d.y)
    return arm_c(x) + d * r
def sleeve_w(p):
    if p.x < 0.3:
        k = smooth(0.13, 0.24, p.x)
        return {"spine_03": (1 - k) * 0.6, "clavicle_l": (1 - k) * 0.4, "upperarm_l": k}
    k = smooth(0.41, 0.52, p.x)
    return {"upperarm_l": 1 - k, "lowerarm_l": k}
surface("sleeve", sleeve, 48, 44, "robe", closed=True, out=off_arm, thick=0.005, weights=sleeve_w, smooth_angle=80,
        kind_at=lambda u, v: "thread" if v > 0.935 or 0.895 < v < 0.915 else "robe", sway=lambda p: 0.10 * smooth(0.5, 0.7, p.x), **L)
for k_, v_ in (("band1", 0.27), ("band2", 0.30)):
    cord("sleeve_" + k_, [sleeve(i / 32, v_) + around_x(i / 32 * 360) * 0.002 for i in range(32)], 0.0042, "thread", loop=True, out=off_arm, weights=sleeve_w, **L)
# Linen undersleeve and a leather bracer with a gem.
FORE = {"lowerarm_l": 1.0}
armfit = body.outside(0.13)
fitted("undersleeve", lambda v, a: arm_c(lerp(0.46, 0.665, v)), around_x, 0, 360, 28, 9, lambda v, a: 0.010 + 0.003 * math.sin(v * 26), armfit, "lining", closed=True, blur=2, weights=FORE, **L)
pts = fitted("bracer", lambda v, a: arm_c(lerp(0.585, 0.672, v)), around_x, 0, 360, 28, 5, lambda v, a: 0.016, armfit, "leather", closed=True, blur=3, thick=0.005, bevel=0.0015, rims=0.0045, weights=FORE, **L)
top = arm_c(0.63) + V((0, armfit(arm_c(0.63), V((0, 1, 0))) + 0.015, 0))
lathe("bracer_gem", top, V((0, 1, 0)), [(0.021, 0), (0.021, 0.004), (0.015, 0.006), (0.013, 0.010), (0.006, 0.014), (0, 0.015)], "gold", sides=14, weights=FORE, **L)
lathe("bracer_gem2", top + V((0, 0.006, 0)), V((0, 1, 0)), [(0.012, 0), (0.011, 0.006), (0.006, 0.011), (0, 0.012)], "gem", sides=10, weights=FORE, **L)


# --- Belt and everything on it ---------------------------------------------

BELT = {"spine_01": 0.5, "pelvis": 0.5}
HIP = {"pelvis": 0.75, "thigh_l": 0.25}
HIPR = {"pelvis": 0.75, "thigh_r": 0.25}
def belt_at(a, y=1.045, r=0.0): x, z = math.sin(rad(a)), math.cos(rad(a)); return V((x * (0.196 + r), y, z * (0.166 + r) - 0.012))
pts = surface("belt", lambda u, v: belt_at(u * 360, lerp(1.015, 1.075, v)), 52, 3, "leather", closed=True, out=out0, thick=0.012, bevel=0.003, weights=BELT)
for y in (1.018, 1.072):
    cord("belt_edge", [belt_at(i * 8, y, 0.001) for i in range(45)], 0.0045, "gold", loop=True, out=out0, weights=BELT)
lathe("buckle", V((0, 1.045, 0.152)), V((0, 0, 1)), [(0.046, 0), (0.048, 0.006), (0.042, 0.012), (0.034, 0.012), (0.031, 0.007), (0, 0.007)], "gold", sides=24, weights=BELT)
relief("buckle_star", [(math.sin(i * math.pi / 8) * (0.031 if i % 4 == 0 else 0.020 if i % 2 == 0 else 0.009), math.cos(i * math.pi / 8) * (0.031 if i % 4 == 0 else 0.020 if i % 2 == 0 else 0.009)) for i in range(16)],
       lambda x, y, h: V((x, y + 1.045, 0.160 + h)), 0.005, "gold", bevel=0.001, weights=BELT)
lathe("buckle_gem", V((0, 1.045, 0.164)), V((0, 0, 1)), [(0.010, 0), (0.009, 0.004), (0.005, 0.008), (0, 0.009)], "gem", sides=10, weights=BELT)

def turned(a): return Matrix.Rotation(rad(a), 3, "Y")        # face outward at this angle round the body
# Spellbook on the left hip, hanging from straps.
A = 76
hang = Draped()
def on_coat(a, y, gap):
    p = hang.around(y, a)
    return p + around_y(a) * gap
c = on_coat(A, 0.86, 0.045); T = turned(A)
def bk(x, y, z): return c + T @ V((x, y, z))
box("book_cover", bk(0, 0, 0.024), (0.150, 0.195, 0.009), "leather", T, 0.003, weights=HIP)
box("book_cover", bk(0, 0, -0.024), (0.150, 0.195, 0.009), "leather", T, 0.003, weights=HIP)
box("book_pages", bk(0.004, 0, 0), (0.136, 0.182, 0.041), "paper", T, 0.001, weights=HIP)
cord("book_spine", [bk(-0.073, lerp(-0.095, 0.095, i / 4), 0) for i in range(5)], 0.027, "leather", flat=0.5, out=lambda p: T @ V((1, 0, 0)), sides=10, weights=HIP)
for y in (-0.062, -0.02, 0.02, 0.062):
    cord("book_rib", [bk(-0.073 + 0.02 * (1 - abs(t)), y, t * 0.030) if abs(t) == 1 else bk(-0.0885 + 0.012 * abs(t), y, t * 0.030) for t in (-1, -0.5, 0, 0.5, 1)], 0.0042, "gold", weights=HIP)
for sx in (-1, 1):
    for sy in (-1, 1):
        box("book_corner", bk(sx * 0.061, sy * 0.084, 0.0255), (0.032, 0.032, 0.011), "gold", T, 0.003, weights=HIP)
lathe("book_boss", bk(0, 0, 0.028), T @ V((0, 0, 1)), [(0.034, 0), (0.034, 0.003), (0.027, 0.005), (0.025, 0.003), (0.013, 0.003), (0.012, 0.008), (0, 0.011)], "gold", sides=20, weights=HIP)
lathe("book_gem", bk(0, 0, 0.034), T @ V((0, 0, 1)), [(0.010, 0), (0.008, 0.005), (0, 0.008)], "gem", sides=8, weights=HIP)
box("book_clasp", bk(0.074, 0, 0), (0.010, 0.030, 0.062), "gold", T, 0.003, weights=HIP)
for x in (-0.04, 0.04):
    top = belt_at(A + (14 if x > 0 else -14), 1.02, 0.012)
    cord("book_strap", [top, top.lerp(bk(x, 0.10, 0.032), 0.5) + around_y(A) * 0.012, bk(x, 0.10, 0.032), bk(x, 0.0, 0.0305), bk(x, -0.099, 0.030), bk(x, -0.102, -0.02)], 0.009, "leather", flat=0.35, out=lambda p: around_y(A), weights=HIP)
# Potions and a pouch on the right, scrolls at the back.
for i, (a, kind) in enumerate(((-52, "potion_r"), (-66, "potion_g"), (-80, "gem"))):
    p = on_coat(a, 0.955, 0.026) + V((0, 0.004 * i, 0)); up = V((0, 1, 0))
    lathe("flask", p, up, [(0, -0.044), (0.017, -0.041), (0.024, -0.026), (0.023, -0.010), (0.012, 0.006), (0.0095, 0.020), (0.0095, 0.024)], kind, sides=14, weights=HIPR)
    lathe("flask_cork", p, up, [(0.0125, 0.020), (0.0125, 0.027), (0.009, 0.028), (0.008, 0.040), (0, 0.041)], "wood", sides=10, weights=HIPR)
    lathe("flask_ring", p, up, [(0.0245, -0.030), (0.027, -0.027), (0.027, -0.022), (0.0245, -0.019)], "gold", sides=14, weights=HIPR)
    cord("flask_tie", [p + V((0, 0.022, 0)), p + V((0, 0.05, 0)) - around_y(a) * 0.004, belt_at(a, 1.03, 0.012)], 0.0045, "leather", weights=HIPR)
q = on_coat(-108, 0.925, 0.040); Q = turned(-108)
def pouch(u, v):
    x, z = ring(u)
    w = [0.030, 0.058, 0.066, 0.064, 0.052, 0.036, 0.040][min(6, int(v * 6.001))]
    return q + Q @ V((x * w, lerp(-0.066, 0.058, v), z * w * 0.62 + 0.004 * pleat(u * 22) * v))
surface("pouch", pouch, 26, 7, "leather", closed=True, out=lambda p: p - q, weights=HIPR, smooth_angle=80)
cord("pouch_tie", [pouch(i / 20, 5 / 6) + (pouch(i / 20, 5 / 6) - q).normalized() * 0.002 for i in range(20)], 0.005, "thread", loop=True, weights=HIPR)
for k in range(2):
    s = on_coat(-140 - k * 9, 0.975 - k * 0.03, 0.034)
    ax = V((math.cos(rad(-140)), 0.35, -math.sin(rad(-140))))
    lathe("scroll", s, ax, [(0.004, -0.092), (0.020, -0.092), (0.021, 0.092), (0.013, 0.092), (0.013, 0.086), (0.004, 0.086)], "paper", sides=16, weights=HIPR)
    lathe("scroll_tie", s, ax, [(0.021, -0.010), (0.024, -0.008), (0.024, 0.008), (0.021, 0.010)], "cloth", sides=16, weights=HIPR)


# --- Team colours: stole, mantle, cloak --------------------------------------

rest = Draped(skip=("sleeve", "undersleeve", "bracer", "flask", "pouch", "book", "scroll"))
def settle_line(x0, x1, y0, y1, gap, n=40):
    """How far forward the robe is down a slanted line, smoothed so cloth hangs over the dips."""
    z = [rest.front(lerp(x0, x1, i / n), lerp(y0, y1, i / n)) for i in range(n + 1)]
    for _ in range(6):
        z = [max(z[i], (z[max(i - 1, 0)] + z[i] * 2 + z[min(i + 1, n)]) / 4) for i in range(n + 1)]
    return [v + gap for v in z]
edge_in, edge_out = lambda v: lerp(0.035, 0.050, v), lambda v: lerp(0.105, 0.150, v)
lines = [settle_line(lerp(0.035, 0.105, k / 6), lerp(0.050, 0.150, k / 6), 1.47, 0.40, 0.016) for k in range(7)]
for _ in range(2):
    lines = [[max(l[i], (lines[max(k - 1, 0)][i] + l[i] + lines[min(k + 1, 6)][i]) / 3) for i in range(41)] for k, l in enumerate(lines)]
def stole(u, v):
    i = min(39, int(v * 40)); t = v * 40 - i
    k = min(5, int(clamp(u) * 6)); q = clamp(u) * 6 - k
    z = lerp(lerp(lines[k][i], lines[k][i + 1], t), lerp(lines[k + 1][i], lines[k + 1][i + 1], t), q)
    return V((lerp(edge_in(v), edge_out(v), u), lerp(1.47, 0.40, v) - 0.02 * abs(u - 0.5) * 2 * v, z + 0.012 * v + 0.005 * math.sin(math.pi * clamp(u))))
def stole_w(p):
    if p.y > 1.05: return chest(p)
    return legs(p)
surface("stole", stole, 15, 60, "cloth", out=lambda p: V((0, 0, 1)), thick=0.005, weights=stole_w, smooth_angle=80, sway=lambda p: 0.22 * smooth(0.95, 0.35, p.y),
        kind_at=lambda u, v: "thread" if min(u, 1 - u) < 0.14 or 0.955 < v or 0.90 < v < 0.925 else "cloth", **L)
for i in range(11):      # fringe
    p = stole(0.04 + 0.092 * i, 1.0)
    cord("stole_fringe", [p, p + V((0.001, -0.028, 0.002)), p + V((0.002 * math.sin(i * 3), -0.060, 0.0))], lambda t: lerp(0.0050, 0.0036, t), "thread", sides=5, weights=legs, sway=lambda p: 0.25, **L)
def on_stole(v0, size):
    def f(x, y, h):
        u, v = 0.5 + x * size, v0 - y * size * 0.085
        return stole(u, v) + V((0, 0, h))
    return f
star = lambda n, a, b: [(math.sin(i * math.pi / n) * (a if i % 2 == 0 else b), math.cos(i * math.pi / n) * (a if i % 2 == 0 else b)) for i in range(2 * n)]
moon = [(math.cos(t) * 1.0 - 0.1, math.sin(t) * 1.0) for t in [rad(50 + 260 * i / 14) for i in range(15)]] + [(math.cos(t) * 0.72 + 0.17, math.sin(t) * 0.78) for t in [rad(298 - 236 * i / 12) for i in range(13)]]
for i, v0 in enumerate((0.16, 0.27, 0.55, 0.67, 0.79)):
    relief("stole_sign", star(4, 1, 0.38) if i % 2 == 0 else moon, on_stole(v0, 0.24), 0.0025, "thread", bevel=0.0, step=0.5, weights=stole_w, sway=lambda p: 0.22 * smooth(0.95, 0.35, p.y), **L)

# Cloak behind.
def cloak(u, v):
    s = (u - 0.5) * 2
    w = lerp(0.20, 0.43, v ** 0.8)
    ph = s * 11 + 0.6 * math.sin(s * 3 + v * 1.3)
    fold = (pleat(ph) * 0.064 - 0.022 + math.sin(s * 26 + v * 2) * 0.006) * smooth(0.03, 0.5, v)
    z = lerp(-0.185, -0.47, v ** 0.7) + s * s * lerp(0.05, 0.17, v) - fold
    y = lerp(1.475 + 0.02 * (1 - s * s), 0.09 + 0.014 * math.sin(s * 21), v)
    return V((s * w, y, z))
def cloak_w(p):
    v = clamp((1.50 - p.y) / 1.35)
    k = smooth(0.0, 0.5, v); g = smooth(0.5, 1.0, v) * 0.35; s = clamp(0.5 + p.x / 0.4)
    return {"spine_03": 1 - k, "pelvis": k * (1 - g), "thigh_l": k * g * s, "thigh_r": k * g * (1 - s)}
def hem(u, v):
    e = min(min(u, 1 - u) * 0.7, (1 - v) * 1.25)
    return "thread" if 0.014 < e < 0.046 or 0.058 < e < 0.068 else "cloth"
surface("cloak", cloak, 77, 48, "cloth", out=lambda p: V((0, 0, -1)), thick=0.006, weights=cloak_w, kind_at=hem, smooth_angle=80, sway=lambda p: clamp((1.45 - p.y) / 1.35) ** 2)

# Shoulder mantle with a cut, pointed hem.
def mantle(u, v):
    a = u * math.tau
    dag = abs(((u * 18) % 1) - 0.5) * 2                      # 0 at the points, 1 between them
    r = lerp(0.092, 0.290, v ** 0.72) + 0.010 * pleat(a * 9) * v
    y = lerp(1.545, 1.375 + 0.038 * dag ** 1.3, v * v * 0.55 + v * 0.45)
    front = max(0.0, math.cos(a))
    return V((math.sin(a) * r * 1.02, y - 0.030 * front * v, math.cos(a) * r * lerp(0.86, 0.74, v) - 0.025 + 0.02 * front * v))
def mantle_w(p):
    k = clamp((abs(p.x) - 0.11) / 0.18) * 0.62 * smooth(1.55, 1.42, p.y)
    return {"spine_03": 1 - k, ("upperarm_l" if p.x > 0 else "upperarm_r"): k}
surface("mantle", mantle, 144, 14, "cloth", closed=True, out=lambda p: V((p.x, 0.25, p.z + 0.025)), thick=0.006, weights=mantle_w, smooth_angle=80,
        kind_at=lambda u, v: "thread" if 0.84 < v or 0.70 < v < 0.76 else "cloth")
# Standing collar.
def collar(u, v):
    a = lerp(42, 318, u)
    r = lerp(0.094, 0.128, v ** 1.4)
    return V((math.sin(rad(a)) * r, lerp(1.52, 1.625 - 0.035 * smooth(0.14, 0, min(u, 1 - u)), v), math.cos(rad(a)) * r * 0.98 - 0.035))
pts = surface("collar", collar, 33, 6, "robe", out=lambda p: V((p.x, 0, p.z + 0.035)), thick=0.006, weights={"spine_03": 0.6, "neck_01": 0.4}, smooth_angle=70)
rim("collar", pts, 0.0055, "thread", out=lambda p: V((p.x, 0, p.z + 0.035)), weights={"spine_03": 0.6, "neck_01": 0.4})
# Brooch.
CH = {"spine_03": 1.0}
bz = Draped(skip=("sleeve",)).front(0, 1.40) + 0.004
lathe("brooch", V((0, 1.40, bz)), V((0, 0.12, 1)), [(0.038, 0), (0.040, 0.005), (0.034, 0.010), (0.028, 0.009), (0.026, 0.013), (0.019, 0.013), (0, 0.013)], "gold", sides=22, weights=CH)
lathe("brooch_gem", V((0, 1.4015, bz + 0.012)), V((0, 0.12, 1)), [(0.019, 0), (0.017, 0.006), (0.010, 0.012), (0, 0.014)], "gem", sides=12, weights=CH)


# --- Hair and beard --------------------------------------------------------

def beard_w(p):
    k = smooth(1.60, 1.36, p.y) * 0.75
    return {"Head": 1 - k, "spine_03": k}
def strand(name, path, r, w, flat=0.55, out=None):
    cord(name, path, lambda t: lerp(r * 0.75, r, min(1, t * 4)) * (1 - t ** 2.4 * 0.88), "white", sides=5, flat=flat, out=out or (lambda p: V((0, 0, 1))), weights=w)
def flow(root, tip, bulge, n, wave, ph):
    out = []
    for j in range(n):
        t = j / (n - 1)
        p = root.lerp(tip, t) + bulge * math.sin(math.pi * min(1, t * 1.05)) * (1 - 0.35 * t)
        out.append(p + V((math.sin(t * 8 + ph) * wave * t, 0, math.cos(t * 7 + ph) * wave * 0.6 * t)))
    return out
chest_top = Draped(skip=("sleeve",))
def over(p, gap):          # keep hair on top of the clothes
    if p.y < 1.56:
        p.z = max(p.z, chest_top.front(p.x, p.y) + gap)
    return p
# A solid core so no gaps show through.
surface("beard_core", lambda u, v: over(V(((u - 0.5) * 2 * (0.052 * (1 - v ** 1.5) + 0.002), lerp(1.625 - 0.02 * (1 - abs(u - 0.5) * 2), 1.335, v), 0.075 + 0.045 * (1 - ((u - 0.5) * 2) ** 2) * (1 - v * 0.2) + 0.065 * smooth(0.1, 0.6, v) - 0.055 * abs(u - 0.5) ** 2 * 4 * (1 - v))), 0.016),
        13, 14, "white", out=lambda p: V((0, 0, 1)), thick=0.012, weights=beard_w, smooth_angle=80)
for i in range(230):
    s = random.uniform(-1, 1); layer = random.random()
    root = V((0.069 * s, 1.600 + 0.062 * s * s + layer * 0.026, 0.094 - 0.086 * s * s + 0.004 * layer))
    ln = lerp(0.33, 0.12, abs(s) ** 1.5) * random.uniform(0.78, 1.06)
    tip = V((root.x * (0.22 + 0.5 * abs(s)) + random.uniform(-0.012, 0.012), root.y - ln, lerp(0.168, 0.105, abs(s) ** 1.5) + random.uniform(-0.004, 0.012)))
    strand("beard", [over(p, 0.020 + 0.014 * layer) for p in flow(root, tip, V((0.010 * s, 0, 0.022 + 0.012 * layer)), 9, 0.009, random.uniform(0, 6))], random.uniform(0.0050, 0.0080), beard_w)
for s in (-1, 1):        # moustache and brows
    for i in range(13):
        t = i / 12
        root = V((s * (0.004 + 0.014 * t), 1.655 - 0.004 * t + random.uniform(-0.003, 0.003), 0.113 - 0.008 * t))
        tip = V((s * (0.060 + random.uniform(-0.016, 0.016)), 1.53 + random.uniform(-0.035, 0.02), 0.128))
        strand("beard_tache", [over(p, 0.040) for p in flow(root, tip, V((s * 0.030, 0.012, 0.022)), 8, 0.003, i)], 0.0060, beard_w)
    for i in range(9):
        t = i / 8
        root = V((s * (0.014 + 0.036 * t), 1.717 + 0.007 * math.sin(math.pi * t), 0.099 - 0.020 * t))
        strand("beard_brow", [root, root + V((s * 0.010, 0.006, 0.007)), root + V((s * 0.024, 0.003 - 0.006 * t, 0.006)), root + V((s * 0.037, -0.008, -0.004))], 0.0050, HEAD)
for i in range(180):     # long hair behind the ears
    a = random.uniform(80, 280); b = around_y(a)
    root = V((b.x * 0.082, 1.765 - random.random() * 0.05, b.z * 0.104 - 0.010))
    dn = random.uniform(0.27, 0.36)
    sd = abs(b.x)
    tip = V((b.x * (0.125 + 0.02 * random.random()), root.y - dn, b.z * 0.16 - 0.055 + 0.07 * sd))
    strand("hair", flow(root, tip, V((b.x * 0.030, 0, b.z * 0.030)), 8, 0.008, random.uniform(0, 6)), random.uniform(0.0055, 0.0090), lambda p: {"Head": smooth(1.46, 1.64, p.y), "spine_03": 1 - smooth(1.46, 1.64, p.y)}, out=lambda p: V((p.x, 0, p.z + 0.01)))
surface("hair_core", lambda u, v: (lambda b: V((b.x * lerp(0.088, 0.112, v), lerp(1.77, 1.49, v), b.z * lerp(0.108, 0.128, v) - 0.012)))(around_y(lerp(84, 276, u))), 22, 6, "white", out=lambda p: V((p.x, 0, p.z)), weights={"Head": 1.0}, smooth_angle=80)
# Half-moon spectacles.
for s in (-1, 1):
    c = V((s * 0.032, 1.688, 0.108))
    cord("specs", [c + V((math.cos(t) * 0.0215, math.sin(t) * (0.0165 if math.sin(t) < 0 else 0.006), -0.006 * abs(math.cos(t)) * (1 if math.cos(t) * s > 0 else 0))) for t in [math.tau * i / 18 for i in range(18)]], 0.0020, "gold", loop=True, sides=5, weights=HEAD)
    cord("specs_arm", [V((s * 0.053, 1.690, 0.102)), V((s * 0.073, 1.694, 0.060)), V((s * 0.080, 1.700, 0.0))], 0.0020, "gold", sides=5, weights=HEAD)
cord("specs_bridge", [V((-0.011, 1.690, 0.108)), V((0, 1.695, 0.114)), V((0.011, 1.690, 0.108))], 0.0020, "gold", sides=5, weights=HEAD)


# --- Hat -------------------------------------------------------------------

# A tall cone that kinks and flops over backwards. (height, depth, radius)
SPINE = [(1.742, -0.004, 0.1115), (1.785, -0.006, 0.1135), (1.85, -0.010, 0.100), (1.93, -0.022, 0.082), (2.00, -0.030, 0.070), (2.06, -0.055, 0.058), (2.115, -0.105, 0.047),
         (2.130, -0.165, 0.037), (2.105, -0.220, 0.027), (2.055, -0.255, 0.017), (2.005, -0.270, 0.004)]
def spine(v):
    t = v * (len(SPINE) - 1); i = min(len(SPINE) - 2, int(t)); t -= i
    P = [SPINE[max(0, min(len(SPINE) - 1, i + k))] for k in (-1, 0, 1, 2)]
    return [0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(*P)]
def hat(u, v, lift=0.0):
    y, z, r = spine(v)
    y2, z2, _ = spine(min(1, v + 0.01)); y1, z1, _ = spine(max(0, v - 0.01))
    t = V((0, y2 - y1, z2 - z1)).normalized()
    side_, fwd = V((1, 0, 0)), None
    fwd = side_.cross(t)
    if fwd.z < 0 and v < 0.3: fwd = -fwd
    a = u * math.tau
    crease = smooth(0.14, 0.3, v) * (1 - smooth(0.85, 1.0, v))
    r *= 1 + crease * (0.075 * math.sin(v * 58 + 1.5 * math.sin(a + 0.6)) + 0.05 * math.sin(a * 3 + v * 9))
    squash = 1.12 if v < 0.25 else 1.0 - 0.15 * smooth(0.5, 0.7, v)
    return V((0.012 * math.sin(v * 7) * crease, y, z)) + side_ * math.sin(a) * (max(r, 0.001) + lift) + fwd * math.cos(a) * (max(r, 0.001) + lift) * squash
surface("hat", hat, 48, 58, "robe", closed=True, out=lambda p: p - V((0, p.y, min((s[1] for s in SPINE if abs(s[0] - p.y) < 0.06), default=-0.2))), weights=HEAD, smooth_angle=80)
def brim(u, v):
    a = u * math.tau
    f = max(0.0, math.cos(a)) ** 1.5
    r = lerp(0.108, 0.325 - 0.105 * f, v) + 0.012 * math.sin(a * 3 + 0.8) * v
    droop = v * v * (-0.052 + 0.030 * math.sin(a * 2 + 0.5) + 0.016 * math.sin(a * 5 + 1)) + 0.012 * math.sin(math.pi * v) + 0.165 * f * v ** 1.5
    return V((math.sin(a) * r, 1.772 + droop, math.cos(a) * r * 1.06 - 0.006))
surface("brim", brim, 90, 12, "robe", closed=True, out=lambda p: V((0, 1, 0)), thick=0.008, weights=HEAD, smooth_angle=80,
        kind_at=lambda u, v: "thread" if 0.82 < v < 0.90 else "robe")
cord("brim_edge", [brim(i / 72, 1.0) - V((0, 0.004, 0)) for i in range(72)], 0.0080, "thread", loop=True, out=lambda p: V((0, 1, 0)), weights=HEAD)
# Band in team colour, with a buckle and a feather.
pts = surface("hat_band", lambda u, v: hat(u, lerp(0.055, 0.175, v), 0.005 + 0.002 * math.sin(v * math.pi)), 48, 5, "cloth", closed=True, out=from_axis(0, -0.008), thick=0.005, weights=HEAD, smooth_angle=80)
rim("hat_band", pts, 0.0045, "gold", closed=True, out=from_axis(0, -0.008), weights=HEAD)
bf = hat(0, 0.115, 0.012)
box("hat_buckle", bf, (0.062, 0.058, 0.010), "gold", Matrix.Rotation(rad(-12), 3, "X"), 0.004, weights=HEAD)
lathe("hat_gem", bf + V((0, 0.0, 0.005)), V((0, 0.2, 1)), [(0.018, 0), (0.017, 0.005), (0.010, 0.011), (0, 0.013)], "gem", sides=12, weights=HEAD)
def quill(u, v):
    x = (u - 0.5) * 2
    w = 0.026 * math.sin(math.pi * min(1, 0.12 + v * 0.95)) ** 0.7
    base = V((0.118, 1.80, 0.03)).lerp(V((0.205, 2.03, -0.13)), v) + V((0.035, 0.02, -0.02)) * math.sin(math.pi * v)
    return base + V((0.15, 0.45, 0.88)) * x * w * (1 + 0.12 * math.sin(v * 70)) + V((0.006, 0, 0)) * (1 - abs(x))
surface("hat_feather", quill, 7, 26, "cloth", out=lambda p: V((1, 0, 0)), thick=0.002, weights=HEAD, smooth_angle=70, kind_at=lambda u, v: "white" if v > 0.72 else "cloth")
cord("hat_quill", [quill(0.5, i / 10) + V((0.002, 0, 0)) for i in range(11)], lambda t: lerp(0.0032, 0.001, t), "white", sides=5, weights=HEAD)
# Stitched moon and stars.
def on_hat(u0, v0, size):
    def f(x, y, h):
        r = max(0.02, spine(v0)[2])
        return hat(u0 + x * size / (math.tau * r), v0 + y * size / 0.62, 0.001 + h)
    return f
relief("hat_moon", moon, on_hat(0.07, 0.315, 0.030), 0.0035, "thread", bevel=0.0, step=0.35, weights=HEAD)
for u0, v0, sz in ((0.90, 0.27, 0.019), (0.96, 0.42, 0.015), (0.23, 0.26, 0.017), (0.72, 0.36, 0.020), (0.50, 0.28, 0.022), (0.36, 0.40, 0.017)):
    relief("hat_star", star(5, 1, 0.42), on_hat(u0, v0, sz), 0.0035, "thread", bevel=0.0, step=0.4, weights=HEAD)
# A little gold star on a chain from the tip.
e = V((0.003, 2.003, -0.270))
cord("hat_chain", [e, e + V((0, -0.022, -0.003)), e + V((0, -0.045, 0))], 0.0025, "gold", sides=5, weights=HEAD)
relief("hat_charm", star(5, 0.026, 0.011), lambda x, y, h: e + V((h - 0.003, y - 0.068, x)), 0.006, "gold", bevel=0.001, step=0.01, weights=HEAD)


# --- Staff (grip at the origin, kept upright by the game) --------------------

ST = dict(group="staff")
def shaft(t):           # gently crooked
    return V((0.010 * math.sin(t * 7.0) + 0.006 * math.sin(t * 17), lerp(-0.90, 0.60, t), 0.009 * math.cos(t * 6.0) + 0.005 * math.sin(t * 13)))
def bark(u, v):
    a = u * math.tau
    r = lerp(0.0155, 0.0225, v) * (1 + 0.16 * bell(v - 0.30, 0.02) + 0.22 * bell(v - 0.74, 0.025) + 0.20 * bell(v - 0.93, 0.03))
    r *= 1 + 0.13 * pleat(a * 1.5 + v * 26) + 0.05 * math.sin(a * 4 - v * 30)         # a vine's twist
    return shaft(v) + V((math.sin(a) * r, 0, math.cos(a) * r))
surface("staff_wood", bark, 18, 90, "wood", closed=True, out=lambda p: V((p.x, 0, p.z)), smooth_angle=80, **ST)
off = lambda p: V((p.x, 0, p.z))
def band(y, h, r, kind="gold"):
    c = shaft((y + 0.90) / 1.5)
    lathe("staff_band", c, V((0, 1, 0)), [(r - 0.004, -h), (r, -h * 0.8), (r, -h * 0.35), (r - 0.0025, -h * 0.25), (r - 0.0025, h * 0.25), (r, h * 0.35), (r, h * 0.8), (r - 0.004, h)], kind, sides=18, **ST)
lathe("staff_foot", shaft(0), V((0, 1, 0)), [(0, -0.035), (0.010, -0.030), (0.0185, 0.0), (0.0215, 0.05), (0.0235, 0.055), (0.0215, 0.062)], "gold", sides=16, **ST)
band(-0.16, 0.012, 0.0265); band(0.15, 0.012, 0.0275); band(0.50, 0.018, 0.031)
for i in range(15):     # leather wrapping where he holds it
    y = lerp(-0.14, 0.13, i / 14); c = shaft((y + 0.90) / 1.5)
    cord("staff_wrap", [c + V((math.sin(t) * 0.0225, 0.012 * (t / math.tau - 0.5), math.cos(t) * 0.0225)) for t in [math.tau * k / 14 for k in range(15)]], 0.0085, "leather", flat=0.45, out=off, sides=5, **ST)
# Head: four roots part, curl round the crystal and almost meet again.
neck_ = shaft(1.0)
for i in range(4):
    a = i * 90 + 20
    P = []
    for j in range(22):
        t = j / 21
        r = 0.012 + 0.078 * math.sin(math.pi * min(1.0, t * 0.97)) ** 0.75 + 0.010 * math.sin(t * 20 + i)
        b = around_y(a + 95 * t)
        P.append(V((neck_.x, 0, neck_.z)) * (1 - t) + V((b.x * r, lerp(0.56, 0.92, t) + 0.012 * i * t, b.z * r)))
    cord("staff_root", P, lambda t: lerp(0.0150, 0.0035, t ** 1.3) * (1 + 0.14 * math.sin(t * 34)), "wood", sides=9, **ST)
    k = P[9]; b = (P[9] - V((0, P[9].y, 0))).normalized()
    cord("staff_twig", [k, k + b * 0.020 + V((0, 0.014, 0)), k + b * 0.028 + V((0, 0.040, 0)), k + b * 0.020 + V((0, 0.060, 0))], lambda t: lerp(0.0072, 0.0012, t), "wood", sides=6, **ST)
    cord("staff_wire", [P[j] + V((math.sin(j * 2.1), 0.35, math.cos(j * 2.1))).normalized() * lerp(0.0165, 0.0085, j / 21) for j in range(2, 17)], 0.0026, "gold", sides=5, **ST)
lathe("staff_cup", V((0, 0.640, 0)), V((0, 1, 0)), [(0.012, -0.05), (0.018, -0.02), (0.034, 0.0), (0.040, 0.012), (0.034, 0.012), (0.0, 0.004)], "gold", sides=20, **ST)
# Ribbons and charms tied under the head.
for i, (a, ln, kind) in enumerate(((30, 0.24, "cloth"), (75, 0.19, "cloth"))):
    b = around_y(a); s_ = V((b.z, 0, -b.x)); c0 = shaft(0.935) + b * 0.026
    surface("staff_ribbon", lambda u, v: c0 + b * (0.016 * math.sin(v * 5 + i) + 0.028 * v) + s_ * ((u - 0.5) * lerp(0.014, 0.032, v) + 0.012 * math.sin(v * 6 + i * 2)) + V((0, -v * ln - 0.012 * abs(u - 0.5) * 2 * v, 0)),
            5, 18, kind, out=lambda p: b, thick=0.002, smooth_angle=80, sway=lambda p: 0.5 * smooth(0.5, 0.25, p.y), kind_at=lambda u, v: "thread" if v > 0.90 else "cloth", **ST)
for a, ln in ((200, 0.07), (250, 0.11)):
    b = around_y(a); p = shaft(0.935) + b * 0.030
    cord("staff_cord", [p, p + V((0, -ln / 2, 0)) + b * 0.004, p + V((0, -ln, 0))], 0.0022, "thread", sides=5, **ST)
    lathe("staff_bead", p + V((0, -ln - 0.012, 0)), V((0, 1, 0)), [(0, -0.013), (0.009, -0.006), (0.010, 0.002), (0.005, 0.010), (0.003, 0.013)], "gem" if a == 250 else "gold", sides=10, **ST)

# The crystal is its own piece so it can glow.
CR = dict(group="crystal")
def crystal(at, r, h, turn, lean=V((0, 0, 0))):
    ax = (V((0, 1, 0)) + lean).normalized()
    lathe("crystal", at, ax, [(0, -h), (r * 0.8, -h * 0.45), (r, 0.0), (r * 0.86, h * 0.45), (0, h)], "glass", sides=6, **CR)
crystal(V((0, 0.752, 0)), 0.040, 0.100, 0)
for a, y, r, h in ((40, 0.70, 0.013, 0.042), (160, 0.715, 0.015, 0.050), (285, 0.70, 0.012, 0.038)):
    b = around_y(a)
    crystal(V((b.x * 0.030, y, b.z * 0.030)), r, h, a, b * 0.55)


OUT = os.path.join(ROOT, "assets/models/wizard")
os.makedirs(OUT, exist_ok=True)
made = finish(body, os.path.join(OUT, "wizard"), SIZE, SAMPLES,
       scale={"hat": 1.5, "brim": 1.2, "beard": 1.1, "specs": 1.0, "hair": 0.6, "brooch": 1.6, "buckle": 1.6, "book": 1.3, "gown": 0.8, "crystal": 0.3, "cloak": 0.85, "mantle": 1.15, "stole": 1.25, "sleeve": 0.9, "undersleeve": 0.6, "robe_top": 0.8})
if SIZE >= 2048:
    shelve(body, "Wizard", os.path.join(OUT, "wizard"), made, [("Male_Peasant", ["Feet"], "T_Peasant_BaseColor")],
           {"staff": "r", "crystal": "r"}, (0.051, 0.171, 0.890), HEROES, face=dict(sex="Male", above=1.47, hands=True, brows=None), base="Head, hands, shoes and skeleton by Quaternius.")
