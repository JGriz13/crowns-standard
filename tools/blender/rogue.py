"""Builds the Rogue's leathers, hood, cloak and blades. Run from the project folder:
  blender --background --python tools/blender/rogue.py            (full quality)
  blender --background --python tools/blender/rogue.py -- 512 4   (quick draft: texture size, samples)
Writes assets/models/rogue/rogue.glb and its textures.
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
random.seed(5)
forge.APART = ("scarf", "cloak", "hood", "tail", "knee", "sash_tail")

HEROES = os.path.join(ROOT, "assets/models/heroes")
body = Body(HEROES, "Superhero_Female_FullBody", "Female_Ranger", ["Legs", "Arms", "Boots"])
L = dict(mirror=True)
centre = lambda y: V((0, y, -0.015))
out0 = from_axis(0, -0.015)
side = lambda lim: (lambda v, a: lim / max(abs(math.sin(rad(a))), 0.25))
ring = lambda u: (math.sin(u * math.tau), math.cos(u * math.tau))
BELT = {"spine_01": 0.5, "pelvis": 0.5}
SP3 = {"spine_03": 1.0}


# --- Torso -----------------------------------------------------------------

fitted("shirt", lambda v, a: centre(lerp(0.90, 1.455, v)), around_y, 0, 360, 44, 20, lambda v, a: 0.006 + 0.002 * math.sin(v * 40), body.inside, "night",
       closed=True, limit=side(0.160), blur=2, weights=chest)

# Jerkin: two overlapping leather fronts laced down the middle, and a back panel.
def neckline(a): return 1.435 - 0.045 * bell(a, 26) - 0.115 * smooth(48, 92, abs(a))
for s in (1, -1):
    a0, a1 = (7, 100) if s > 0 else (-100, -7)
    pts = fitted("jerkin", lambda v, a: centre(lerp(1.085, neckline(a), v)), around_y, a0, a1, 26, 18,
           lambda v, a: 0.014 + 0.004 * bell(abs(a) - 45, 22) * bell(v - 0.62, 0.2), body.inside, "hide", limit=side(0.158), blur=4, rims=0.0050, rim_kind="leather",
           thick=0.006, bevel=0.0015, weights=chest)
fitted("jerkin_back", lambda v, a: centre(lerp(1.085, 1.445 - 0.12 * smooth(48, 90, abs(a - 180)), v)), around_y, 92, 268, 36, 16, lambda v, a: 0.012, body.inside, "hide",
       limit=side(0.155), blur=5, rims=0.0050, rim_kind="leather", thick=0.006, bevel=0.0015, weights=chest)
skin_at = lambda y, a, gap: centre(y) + around_y(a) * (body.inside(centre(y), around_y(a)) + gap)
# Lacing, with steel eyelets.
for i in range(7):
    y = 1.115 + i * 0.038
    for s in (1, -1):
        e0, e1 = skin_at(y, s * 11, 0.026), skin_at(y + 0.030, -s * 11, 0.026)
        cord("lace", [e0, e0.lerp(e1, 0.5) + V((0, 0, 0.006 + 0.002 * s)), e1], 0.0034, "leather", sides=5, weights=chest)
        rivet("eyelet", e0 - V((0, 0, 0.004)), around_y(s * 11), 0.0062, "steel", weights=chest)
# Quilting seams and studs on the chest.
for s in (1, -1):
    for a in (30, 52, 74):
        path = [skin_at(y, s * a, 0.0215 + 0.004 * bell(a - 45, 22) * bell((y - 1.085) / 0.33 - 0.62, 0.2)) for y in [lerp(1.10, neckline(a) - 0.02, i / 9) for i in range(10)]]
        cord("seam", path, 0.0026, "leather", sides=5, weights=chest)
        for p in path[1::2]:
            rivet("stud", p + around_y(s * a) * 0.001, around_y(s * a), 0.0050, "steel", weights=chest)

# Waist: overlapping leather bands, like a lobster's tail.
for i in range(4):
    y1 = 1.125 - i * 0.030
    pts = fitted("band", lambda v, a: centre(lerp(y1, y1 - 0.042, v)), around_y, 0, 360, 48, 4, lambda v, a: 0.017 + 0.006 * v + 0.002 * i, body.inside, "hide", closed=True, blur=5,
                 rims=0.0038, rim_kind="leather", which=[1], thick=0.005, bevel=0.0012, weights=chest)
    for k in range(10):
        a = k * 36 + 18 * (i % 2)
        rivet("stud", skin_at(y1 - 0.028, a, 0.024 + 0.002 * i), around_y(a), 0.0048, "steel", weights=chest)


# --- Coat tails, belts, sash -------------------------------------------------

hip = lambda y: V((0, y, -0.022))
def tail(a0, a1, y1, flare, point):
    def f(u, v):
        a = lerp(a0, a1, u); e = abs(u - 0.5) * 2
        r = lerp(0.168, 0.206 + flare, v ** 0.8) + 0.008 * math.sin(u * math.pi) * v
        y = lerp(1.015, y1 - point * (1 - e ** 1.5), v)
        return hip(y) + V((math.sin(rad(a)) * r, 0, math.cos(rad(a)) * r * 0.86))
    return f
for n, (a0, a1, y1, fl, pt, inner) in enumerate(((14, 66, 0.80, 0.0, 0.07, False), (58, 118, 0.76, 0.012, 0.06, True), (110, 176, 0.72, 0.004, 0.09, False))):
    f = tail(a0, a1, y1, fl, pt)
    pts = surface("tail%d" % n, f, 15, 15, "hide", out=lambda p: V((p.x, 0, p.z + 0.022)), thick=0.006, bevel=0.0015, weights=legs, sway=lambda p: 0.15 * smooth(0.95, 0.65, p.y), **L)
    rim("tail%d" % n, pts, 0.0048, "leather", out=lambda p: V((p.x, 0, p.z + 0.022)), weights=legs, sway=lambda p: 0.15 * smooth(0.95, 0.65, p.y), **L)
    for v in (0.35, 0.55, 0.75, 0.90):
        for u in (0.12, 0.88):
            p = f(u, v); d = V((p.x, 0, p.z + 0.022)).normalized()
            rivet("tail_stud", p + d * 0.001, d, 0.0052, "steel", weights=legs, sway=lambda p: 0.15 * smooth(0.95, 0.65, p.y), **L)
    if not inner:       # a pressed knotwork diamond
        for sc in (1.0, 0.62):
            q = [f(0.5 + x * sc * 0.26, 0.52 + y * sc * 0.22) + V((0, 0, 0)) for x, y in ((0, -1), (0.5, -0.5), (1, 0), (0.5, 0.5), (0, 1), (-0.5, 0.5), (-1, 0), (-0.5, -0.5))]
            cord("tail_mark", [p + V((p.x, 0, p.z + 0.022)).normalized() * 0.001 for p in q], 0.0028, "leather", loop=True, sides=5, weights=legs, sway=lambda p: 0.15 * smooth(0.95, 0.65, p.y), **L)

def belt(name, y, tilt, turn, r, rx, rz, kind, width, w=BELT):
    """A strap round the hips, sloping by tilt."""
    f = lambda a: hip(y + tilt * math.cos(rad(a - turn))) + V((math.sin(rad(a)) * rx, 0, math.cos(rad(a)) * rz))
    cord(name, [f(i * 9) for i in range(40)], r, kind, loop=True, flat=width, out=lambda p: V((p.x, 0, p.z + 0.022)), weights=w)
    return f
# Team-coloured sash: three twisted rolls, knotted on the left with two tails.
for i in range(3):
    cord("sash", [hip(1.000 + i * 0.015 + 0.007 * math.sin(a * 2 + i * 2)) + V((math.sin(a) * (0.180 + 0.003 * math.sin(a * 5 + i)), 0, math.cos(a) * (0.153 + 0.003 * math.sin(a * 5 + i)))) for a in [math.tau * k / 44 for k in range(44)]],
         lambda t, i=i: 0.0125 + 0.002 * math.sin(t * 60 + i * 2), "cloth", loop=True, sides=8, out=lambda p: V((p.x, 0, p.z + 0.022)), weights=BELT)
knot = hip(1.005) + V((math.sin(rad(38)) * 0.192, 0, math.cos(rad(38)) * 0.165)); kd = around_y(38)
lathe("sash_knot", knot, kd, [(0, -0.02), (0.026, -0.012), (0.030, 0.002), (0.022, 0.018), (0, 0.024)], "cloth", sides=12, weights=BELT)
for i, (ln, sx, w0) in enumerate(((0.43, 0.018, 0.034), (0.34, -0.040, 0.028))):
    sv = V((kd.z, 0, -kd.x))
    def strip(u, v, ln=ln, sx=sx, w0=w0, i=i):
        s = (u - 0.5) * 2
        tear = 0.030 * abs(((u * 3 + i * 0.4) % 1) - 0.5) * 2
        return knot + kd * (0.018 + 0.050 * smooth(0, 0.5, v) + 0.010 * math.sin(s * 3 + v * 5)) + sv * (sx * v + s * w0 * lerp(0.45, 1.0, smooth(0, 0.4, v)) + 0.008 * math.sin(v * 7 + i)) + V((0, -v * ln + tear * v ** 4, 0))
    surface("sash_tail", strip, 13, 26, "cloth", out=lambda p: kd, thick=0.004, weights=legs, smooth_angle=80, sway=lambda p: 0.6 * smooth(1.0, 0.6, p.y), kind_at=lambda u, v: "thread" if 0.80 < v < 0.84 or 0.87 < v < 0.885 else "cloth")

b1 = belt("belt", 0.968, 0.018, 60, 0.0165, 0.190, 0.165, "leather", 0.35)
b2 = belt("belt2", 0.945, -0.030, 40, 0.0135, 0.197, 0.171, "hide", 0.35)
p = b1(0); box("buckle", p + V((0, 0, 0.008)), (0.052, 0.040, 0.006), "steel", None, 0.002, weights=BELT)
box("buckle_hole", p + V((0, 0, 0.0105)), (0.034, 0.022, 0.005), "leather", None, 0.001, weights=BELT)
box("buckle_pin", p + V((0.004, 0, 0.0135)), (0.040, 0.005, 0.004), "steel", None, 0.001, weights=BELT)
def turned(a): return Matrix.Rotation(rad(a), 3, "Y")
def pouch(a, dy, w, h, d, wts):
    q = b1(a) + around_y(a) * (d / 2 + 0.006) + V((0, dy, 0)); T = turned(a)
    box("pouch", q, (w, h, d), "leather", T, 0.008, weights=wts)
    box("pouch_flap", q + V((0, h * 0.26, 0)) + around_y(a) * 0.004, (w * 1.08, h * 0.52, d * 1.02), "hide", T, 0.006, weights=wts)
    rivet("pouch_stud", q + around_y(a) * (d / 2 + 0.004) + V((0, h * 0.08, 0)), around_y(a), 0.007, "gold", weights=wts)
HIPL, HIPR = {"pelvis": 0.75, "thigh_l": 0.25}, {"pelvis": 0.75, "thigh_r": 0.25}
pouch(-40, -0.030, 0.062, 0.066, 0.034, HIPR); pouch(-74, -0.034, 0.070, 0.078, 0.040, HIPR); pouch(95, -0.030, 0.060, 0.066, 0.034, HIPL)
# Poison vials and a ring of lock picks.
for a, kind in ((-18, "potion_g"), (66, "potion_g")):
    q = b2(a) + around_y(a) * 0.020 + V((0, -0.030, 0)); up = V((0, 1, 0)); w = HIPR if a < 0 else HIPL
    lathe("vial", q, up, [(0, -0.034), (0.011, -0.032), (0.0125, -0.02), (0.0125, 0.012), (0.007, 0.020), (0.007, 0.026)], kind, sides=12, weights=w)
    lathe("vial_cap", q, up, [(0.0095, 0.018), (0.0095, 0.032), (0, 0.034)], "leather", sides=10, weights=w)
q = b2(120) + around_y(120) * 0.016
cord("picks_ring", [q + V((0, math.cos(t) * 0.020 - 0.018, 0)) + turned(120) @ V((math.sin(t) * 0.020, 0, 0)) for t in [math.tau * i / 14 for i in range(14)]], 0.0022, "steel", loop=True, sides=5, weights=HIPL)
for i in range(5):
    t = rad(-40 + i * 20); e = q + V((0, -0.038, 0)); d = V((0, -math.cos(t), 0)) + turned(120) @ V((math.sin(t), 0, 0))
    cord("pick", [e, e + d * 0.045, e + d * 0.058 + turned(120) @ V((0.006, 0, 0))], 0.0020, "steel", sides=5, weights=HIPL)
# A coil of rope at the back of the right hip.
for k in range(4):
    q = b2(-122) + around_y(-122) * (0.022 + 0.006 * (k % 2)); T = turned(-122)
    cord("rope", [q + T @ V((math.sin(t) * (0.050 + 0.004 * k), math.cos(t) * (0.062 + 0.004 * k) - 0.050, 0.006 * math.sin(t * 2 + k))) for t in [math.tau * i / 26 for i in range(26)]], 0.0062, "lining", loop=True, sides=6, weights=HIPR)


# --- Bandolier of throwing knives --------------------------------------------

def knife(name, at, d, n, length, w, kind="steel", handle=0.060, **kw):
    """A slim throwing knife: tip along d, flat side facing n."""
    d, n = d.normalized(), n.normalized(); s = n.cross(d).normalized()
    v = [at + s * w, at - s * w, at + n * w * 0.32, at - n * w * 0.32]
    m = at + d * length * 0.62
    v += [m + s * w * 1.15, m - s * w * 1.15, m + n * w * 0.30, m - n * w * 0.30, at + d * length]
    part(name, v, [(0, 2, 6, 4), (2, 1, 5, 6), (1, 3, 7, 5), (3, 0, 4, 7), (4, 6, 8), (6, 5, 8), (5, 7, 8), (7, 4, 8), (0, 3, 1, 2)], kind, smooth_angle=20, **kw)
    cord(name + "_grip", [at, at - d * handle * 0.5, at - d * handle], w * 0.75, "leather", flat=0.7, out=lambda p: n, sides=8, **kw)
    cord(name + "_guard", [at - s * w * 1.5, at, at + s * w * 1.5], w * 0.40, "steel", sides=6, **kw)
    e = at - d * (handle + w * 0.8)
    cord(name + "_ring", [e + s * math.sin(t) * w * 0.9 + d * math.cos(t) * w * 0.9 for t in [math.tau * i / 10 for i in range(10)]], w * 0.26, "steel", loop=True, sides=5, **kw)

hull = Draped(skip=("tail", "sash", "belt", "pouch", "vial", "rope", "pick", "shirt"))
def strap(a):           # left shoulder, across the chest, under the right arm and back up
    y = 1.275 + 0.165 * math.cos(rad(a - 42))
    r = min((hull.around(y, a) - V((0, y, 0))).length, 0.168 / max(abs(math.sin(rad(a))), 0.3))
    return V((0, y, 0)) + around_y(a) * (r + 0.011)
pts = [strap(i * 9) for i in range(40)]
for _ in range(2):
    pts = [(pts[i - 1] + pts[i] * 2 + pts[(i + 1) % 40]) / 4 + V((pts[i].x, 0, pts[i].z)).normalized() * 0.001 for i in range(40)]
cord("bandolier", pts, 0.0215, "leather", loop=True, flat=0.28, sides=8, out=lambda p: V((p.x, 0, p.z + 0.015)), weights=chest)
for a in (22, 2, -18, -38, -58):
    p, q = strap(a), strap(a - 4); n = around_y(a); t = (q - p).normalized()
    d = (V((0, -1, 0)) + t * 0.15).normalized()
    c = p + n * 0.010
    box("loop", c, (0.030, 0.034, 0.010), "hide", turned(a), 0.003, weights=chest)
    knife("throwing", c + n * 0.005 + V((0, 0.020, 0)), d, n, 0.085, 0.0085, handle=0.038, weights=chest)


# --- Shoulders and arms ------------------------------------------------------

arm_c = lambda x: V((x, 1.418, -0.056))
off_arm = lambda p: V((0, p.y - 1.418, p.z + 0.056))
def arm_w(p):
    k = smooth(0.34, 0.43, p.x)
    return {"upperarm_l": 1 - k, "lowerarm_l": k}
UP, FORE = {"upperarm_l": 0.85, "clavicle_l": 0.15}, {"lowerarm_l": 1.0}
armfit = body.outside(0.12)
def lame(name, x0, x1, r0, r1, a0, a1, kind, w, rk="leather", rr=0.0048, droop=0.02, **kw):
    f = lambda u, v: V((lerp(x0, x1, v) - droop * (abs(u - 0.5) * 2) ** 2 * v, 1.418, -0.056)) + around_x(lerp(a0, a1, u)) * (lerp(r0, r1, v) + 0.010 * math.sin(math.pi * v))
    pts = surface(name, f, 22, 7, kind, out=off_arm, thick=0.005, bevel=0.0015, weights=w, **kw)
    rim(name, pts, rr, rk, out=off_arm, weights=w, **kw)
    return f
# Both shoulders: studded leather caps.
f = lame("cap", 0.100, 0.205, 0.066, 0.088, -105, 105, "hide", UP, **L)
for i in range(6):
    a = lerp(-80, 80, i / 5); p = f((a + 105) / 210, 0.82)
    rivet("cap_stud", p, around_x(a), 0.0062, "steel", weights=UP, **L)
lame("cap2", 0.188, 0.240, 0.076, 0.082, -98, 98, "hide", {"upperarm_l": 1.0}, **L)
lame("cap3", 0.224, 0.272, 0.065, 0.070, -92, 92, "hide", {"upperarm_l": 1.0}, **L)
# Left shoulder only: blackened steel over the leather, with a raised crest.
f = lame("steelcap", 0.088, 0.196, 0.078, 0.104, -80, 80, "steel", UP, "gold", 0.0050)
pts = [f(u, 0.5) + around_x(lerp(-80, 80, u)) * (0.002 + 0.016 * math.sin(math.pi * u)) for u in [i / 14 for i in range(15)]]
cord("steelcap_crest", pts, 0.0065, "steel", flat=1.8, out=off_arm, weights=UP)
lame("steelcap2", 0.182, 0.228, 0.092, 0.097, -74, 74, "steel", {"upperarm_l": 1.0}, "gold", 0.0042)
# Straps on the upper arm, elbow pad, bracers.
for x in (0.300, 0.328):
    cord("armstrap", [arm_c(x) + around_x(a) * (armfit(arm_c(x), around_x(a)) + 0.003) for a in range(0, 360, 18)], 0.0085, "leather", loop=True, flat=0.4, out=off_arm, weights={"upperarm_l": 1.0}, **L)
def elbow(u, v):
    a = lerp(-185, 25, u)
    return arm_c(lerp(0.350, 0.438, v)) + around_x(a) * (0.046 + 0.018 * math.sin(math.pi * v) ** 0.8 + 0.010 * bell(a + 90, 40) * math.sin(math.pi * v))
pts = surface("elbow", elbow, 22, 8, "hide", out=off_arm, thick=0.005, bevel=0.0015, weights={"upperarm_l": 0.5, "lowerarm_l": 0.5}, **L)
rim("elbow", pts, 0.0045, "leather", out=off_arm, weights={"upperarm_l": 0.5, "lowerarm_l": 0.5}, **L)
fitted("bracer", lambda v, a: arm_c(lerp(0.452, 0.618, v)), around_x, 0, 360, 30, 9, lambda v, a: 0.011 + 0.006 * (1 - v) ** 3, armfit, "hide", closed=True, blur=5, rims=0.0048, rim_kind="leather", thick=0.005, bevel=0.0015, weights=FORE, **L)
for x in (0.480, 0.530, 0.585):
    cord("bracer_strap", [arm_c(x) + around_x(a) * (armfit(arm_c(x), around_x(a)) + 0.0165) for a in range(0, 360, 18)], 0.0078, "leather", loop=True, flat=0.4, out=off_arm, weights=FORE, **L)
    p = arm_c(x) + around_x(55) * (armfit(arm_c(x), around_x(55)) + 0.020)
    box("bracer_buckle", p, (0.016, 0.020, 0.005), "steel", Matrix.Rotation(rad(55 - 90), 3, "X") , 0.0015, weights=FORE, **L)
# A blackened plate along the outside of each forearm.
def guard(u, v):
    a = lerp(-38, 30, u); x = lerp(0.462, 0.612, v)
    return arm_c(x) + around_x(a) * (armfit(arm_c(x), around_x(a)) + 0.021 + 0.006 * bell(u - 0.5, 0.12))
pts = surface("armguard", guard, 11, 9, "steel", out=off_arm, thick=0.004, bevel=0.0012, weights=FORE, **L)


# --- Legs --------------------------------------------------------------------

legfit = body.outside(0.105)
leg_at = lambda y: V((0.111, y, -0.045))
off_leg = from_axis(0.111, -0.045)
THIGH, CALF, KNEE = {"thigh_l": 1.0}, {"calf_l": 1.0}, {"thigh_l": 0.45, "calf_l": 0.55}
def round_leg(y, tilt, gap, step=15): return [leg_at(y + tilt * math.sin(rad(a))) + around_y(a) * (legfit(leg_at(y + tilt * math.sin(rad(a))), around_y(a)) + gap) for a in range(0, 360, step)]
for y, t in ((0.735, 0.010), (0.665, 0.008)):
    cord("thighstrap", round_leg(y, t, 0.010), 0.0105, "leather", loop=True, flat=0.35, out=off_leg, weights=THIGH, **L)
# Sheathed knife on each thigh.
a = 72; n = around_y(a); c = leg_at(0.735) + n * (legfit(leg_at(0.735), n) + 0.020)
knife("thighknife", c + V((0, 0.018, 0)), V((0, -1, 0)), n, 0.05, 0.011, handle=0.070, weights=THIGH, **L)
part("sheath", [c + turned(a) @ V(q) for q in [(x * w_, y, z * t_) for y, w_, t_ in ((0.012, 0.0175, 0.0095), (-0.10, 0.0145, 0.008), (-0.145, 0.004, 0.005)) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]],
     [(3, 2, 1, 0), (8, 9, 10, 11)] + [(4 * j + k, 4 * j + (k + 1) % 4, 4 * j + 4 + (k + 1) % 4, 4 * j + 4 + k) for j in range(2) for k in range(4)], "hide", bevel=0.002, weights=THIGH, **L)
lathe("sheath_tip", c + V((0, -0.150, 0)), V((0, 1, 0)), [(0, -0.008), (0.007, 0.0), (0.0085, 0.018), (0.006, 0.020)], "steel", sides=8, weights=THIGH, **L)
# Knee guards and shin guards.
def knee(u, v):
    a = lerp(-92, 92, u)
    return leg_at(lerp(0.600, 0.455, v)) + around_y(a) * (0.066 + 0.020 * math.sin(math.pi * v) ** 0.8 + 0.018 * bell(a, 26) * math.sin(math.pi * v) ** 1.4) + V((0, 0, 0.008))
pts = surface("knee", knee, 23, 11, "hide", out=off_leg, thick=0.005, bevel=0.0015, weights=KNEE, **L)
rim("knee", pts, 0.0050, "leather", out=off_leg, weights=KNEE, **L)
kf = lambda u, v: knee(lerp(0.27, 0.73, u), lerp(0.20, 0.80, v)) + around_y(lerp(-42, 42, u)) * 0.006
pts = surface("knee_plate", kf, 13, 9, "steel", out=off_leg, thick=0.004, bevel=0.0015, weights=KNEE, **L)
def shin_top(a): return 0.425 + 0.035 * bell(a, 24)
pts = fitted("shin", lambda v, a: leg_at(lerp(0.135, shin_top(a), v)), around_y, -78, 78, 26, 11, lambda v, a: 0.009 + 0.008 * bell(a, 13), legfit, "hide", blur=5, rims=0.0050, rim_kind="leather", thick=0.005, bevel=0.0015, weights=CALF, **L)
for y in (0.185, 0.275, 0.365):
    cord("shinstrap", round_leg(y, 0.0, 0.015), 0.0088, "leather", loop=True, flat=0.4, out=off_leg, weights=CALF, **L)
    n = around_y(62); box("shin_buckle", leg_at(y) + n * (legfit(leg_at(y), n) + 0.020), (0.022, 0.024, 0.005), "steel", turned(62), 0.0015, weights=CALF, **L)


# --- Hood, mask and scarf ------------------------------------------------------

def neck_w(p):
    k = smooth(1.46, 1.56, p.y)
    return {"spine_03": 1 - k, "Head": k}
SEC = [(0.094, 0.084, 1.772), (0.062, 0.103, 1.808), (0.010, 0.116, 1.822), (-0.045, 0.120, 1.820), (-0.100, 0.113, 1.798), (-0.148, 0.092, 1.750), (-0.185, 0.058, 1.672), (-0.215, 0.020, 1.575), (-0.232, 0.002, 1.540)]
def hood(u, v):
    t = v * (len(SEC) - 1); i = min(len(SEC) - 2, int(t)); t -= i
    z, w, top = (lerp(SEC[i][k], SEC[i + 1][k], t) for k in range(3))
    th = lerp(-152, 152, u); c, s = math.cos(rad(th)), math.sin(rad(th))
    mid = lerp(1.645, 1.545, smooth(0.45, 1.0, v))
    low = lerp(1.455, 1.500, smooth(0.5, 1.0, v))
    y = mid + (top - mid) * max(0, c) ** 0.80 if c > 0 else mid + (mid - low) * c / abs(math.cos(rad(152)))
    peak = 0.040 * max(0, c) ** 2 * (1 - v) ** 3 - 0.022 * max(0, -c) * (1 - v) ** 2
    crease = 0.0045 * math.sin(v * 24 + abs(s) * 4) * smooth(0.05, 0.3, v) * (1 - v) + 0.004 * math.sin(th * 0.09 + v * 9) * v
    return V((s * (w + crease + 0.010 * max(0, -c) * (1 - v)), y + crease * max(0, c), z + peak))
surface("hood", hood, 41, 33, "night", out=lambda p: p - V((0, 1.63, -0.04)), thick=0.007, weights=neck_w, smooth_angle=80, kind_at=lambda u, v: "cloth" if 0.035 < v < 0.095 else "night")
cord("hood_edge", [hood(i / 40, 0.0) for i in range(41)], 0.0062, "night", out=lambda p: V((0, 0, 1)), weights=neck_w)
cord("hood_seam", [hood(0.5, v) + V((0, 0.001, 0)) for v in [lerp(0.10, 0.8, i / 18) for i in range(19)]], 0.0028, "leather", sides=5, out=lambda p: V((0, 1, 0)), weights=neck_w)
# Cowl over the shoulders, with a torn hem.
def cowl_w(p):
    k = clamp((abs(p.x) - 0.10) / 0.12) * 0.6
    return {"spine_03": 1 - k, ("upperarm_l" if p.x > 0 else "upperarm_r"): k}
tear = [random.random() for _ in range(40)]
def rag(u, n): i = u * n; k = int(i); t = i - k; return lerp(tear[k % 40 if k < n else 0], tear[(k + 1) % n % 40], t)
def cowl(u, v):
    x, z = ring(u); a = u * math.tau
    r = lerp(0.078, 0.205, v ** 0.75) + 0.007 * pleat(a * 8) * v
    return V((x * r, lerp(1.500, 1.384 + 0.036 * rag(u, 36), 0.4 * v + 0.6 * v * v) + 0.012 * abs(x) * v, z * r * 0.82 - 0.030 + 0.016 * max(0, z) * v))
surface("cowl", cowl, 108, 12, "night", closed=True, out=lambda p: V((p.x, 0.2, p.z + 0.03)), thick=0.005, weights=cowl_w, smooth_angle=80)

# Mask drawn up over the nose.
def face_fit(c, d):
    a = math.atan2(d.x, d.z)
    e = 1 / math.sqrt((math.sin(a) / 0.074) ** 2 + (math.cos(a) / 0.090) ** 2)
    return max(body.inside(c, d) if c.y > 1.55 else 0, e)
fitted("mask", lambda v, a: V((0, lerp(1.465, 1.632 - 0.030 * smooth(12, 80, abs(a)), v), -0.004)), around_y, -104, 104, 36, 12,
       lambda v, a: 0.007 + 0.0035 * math.sin(v * 22 + abs(a) * 0.05) * (1 - v), face_fit, "cloth", blur=3, thick=0.003, weights=neck_w, smooth_angle=80)
# Scarf: loose coils round the neck and two long torn tails down the back.
for k, (y, r, m, tl) in enumerate(((1.452, 0.104, 0.030, 0.020), (1.488, 0.092, 0.026, -0.014))):
    def coil(u, v, y=y, r=r, m=m, tl=tl, k=k):
        a = u * math.tau; b = v * math.tau
        mm = m * (1 + 0.18 * pleat(b * 2.5 + a * 2 + k) + 0.10 * math.sin(a * 5 + k))
        x, z = math.sin(a), math.cos(a)
        rr = r + math.cos(b) * mm
        return V((x * rr, y + math.sin(b) * mm * 1.05 + tl * z + 0.006 * math.sin(a * 3 + k), z * rr * 0.96 - 0.024))
    surface("scarf%d" % k, coil, 52, 18, "cloth", closed=True, out=lambda p, y=y, r=r: p - V((V((p.x, 0, p.z + 0.024)).normalized().x * r, y, V((p.x, 0, p.z + 0.024)).normalized().z * r - 0.024)), weights={"spine_03": 0.8, "neck_01": 0.2}, smooth_angle=80)
def cloak_w(p):
    v = clamp((1.44 - p.y) / 1.0)
    k = smooth(0.0, 0.5, v); g = smooth(0.55, 1.0, v) * 0.35; s = clamp(0.5 + p.x / 0.4)
    return {"spine_03": 1 - k, "pelvis": k * (1 - g), "thigh_l": k * g * s, "thigh_r": k * g * (1 - s)}
for i, (x0, x1, ln) in enumerate(((0.045, 0.085, 0.74), (-0.030, -0.055, 0.60))):
    def tail_(u, v, x0=x0, x1=x1, ln=ln, i=i):
        s = (u - 0.5) * 2
        notch = 0.055 * rag(u * 0.99 + i * 0.3, 7) * v ** 5
        z = lerp(-0.130, -0.345, smooth(0, 0.8, v) ** 0.8) - 0.018 * math.sin(v * 9 + i * 2) * v
        return V((lerp(x0, x1, v) + s * lerp(0.020, 0.046, smooth(0, 0.5, v)) + 0.014 * math.sin(v * 8 + i), 1.465 - v * ln + notch, z - 0.008 * math.sin(s * 4 + v * 3)))
    surface("scarf_tail", tail_, 15, 36, "cloth", out=lambda p: V((0, 0, -1)), thick=0.004, weights=cloak_w, smooth_angle=80, sway=lambda p: 1.3 * smooth(1.42, 0.8, p.y),
            kind_at=lambda u, v: "thread" if 0.80 < v < 0.825 or 0.85 < v < 0.862 else "cloth")

# Hair escaping the hood.
for s in (-1, 1):
    for i in range(16):
        t = random.random()
        root = V((s * (0.060 + 0.016 * t), 1.735 - 0.020 * t, 0.076 - 0.030 * t))
        p = [root, root + V((s * 0.016, -0.045, 0.026)), root + V((s * 0.018, -0.115, 0.030)), root + V((s * (0.012 + 0.01 * random.random()), -0.180 - 0.03 * random.random(), 0.034 + 0.01 * random.random())), root + V((s * 0.006, -0.225 - 0.05 * random.random(), 0.040))]
        cord("lock", p, lambda k: lerp(0.0050, 0.0010, k ** 2), "auburn", sides=5, flat=0.6, out=lambda p: V((0, 0, 1)), weights=neck_w)


# --- Cloak: charcoal outside, team colour within --------------------------------

def cloak(u, v, inner=0.0):
    s = (u - 0.5) * 2
    w = lerp(0.145, 0.315, v ** 0.8)
    ph = s * 8.5 + 0.7 * math.sin(s * 2.6 + v * 1.6)
    fold = (pleat(ph) * 0.054 - 0.020 + math.sin(s * 22 + v * 2.4) * 0.006) * smooth(0.02, 0.5, v)
    z = lerp(-0.160, -0.335, v ** 0.75) + s * s * lerp(0.06, 0.14, v) - fold + inner
    hem = 0.43 + 0.085 * abs(s) ** 2 + 0.085 * rag(u * 0.995, 38) * smooth(0.6, 1.0, v)
    return V((s * w, lerp(1.440 + 0.012 * (1 - s * s), hem, v), z))
sway_c = lambda p: clamp((1.42 - p.y) / 1.0) ** 2
surface("cloak", cloak, 115, 36, "night", out=lambda p: V((0, 0, -1)), weights=cloak_w, smooth_angle=80, sway=sway_c, kind_at=lambda u, v: "cloth" if 0.018 < min(u, 1 - u) < 0.048 else "night")
surface("cloak_lining", lambda u, v: cloak(u, v, 0.005), 115, 36, "cloth", out=lambda p: V((0, 0, 1)), weights=cloak_w, smooth_angle=80, sway=sway_c)
for i, (u0, v0) in enumerate(((0.30, 0.55), (0.66, 0.72))):     # patches
    cord("cloak_patch", [cloak(u0 + x * 0.045, v0 + y * 0.045) + V((0, 0, -0.002)) for x, y in ((-1, -1), (0, -1.1), (1, -0.9), (1.05, 0), (1, 1), (0, 1.1), (-1, 0.9), (-1.1, 0))], 0.0024, "leather", loop=True, sides=5, weights=cloak_w, sway=sway_c)
for s in (-1, 1):
    lathe("cloak_pin", V((s * 0.098, 1.405, 0.062)), V((s * 0.3, 0.3, 1)), [(0.018, -0.006), (0.018, 0.003), (0.013, 0.007), (0.008, 0.007), (0.006, 0.011), (0, 0.012)], "steel", sides=14, weights=SP3)


# --- Blades (grip at the origin, point up +Y) -----------------------------------

def curved(group, length, bend, belly, width, kind="steel"):
    G = dict(group=group)
    spine_ = lambda v: bend * v * v - belly * math.sin(math.pi * v)
    def blade(u, v):
        taper = (0.72 + 0.50 * math.sin(math.pi * min(1, v * 0.85 + 0.10))) * (1 if v < 0.70 else max(0.0, 1 - ((v - 0.70) / 0.30) ** 1.7))
        shape = [(1.0, 0), (0.45, 0.85), (-0.10, 0.75), (-0.22, 0.50), (-0.62, 0.95), (-0.80, 0.0), (-0.62, -0.95), (-0.22, -0.50), (-0.10, -0.75), (0.45, -0.85)]
        x, z = shape[int(round(u * 10)) % 10]
        return V((spine_(v) + x * width * taper, 0.062 + v * length, z * 0.0062 * max(taper, 0.03)))
    surface(group + "_blade", blade, 10, 30, kind, closed=True, out=lambda p: V((0, 0, p.z)), smooth_angle=22, **G)
    cord(group + "_guard", [V((x, 0.056 + sgn * 0.020 * (x / 0.05) ** 2 * (1 if x > 0 else 0.4), 0)) for sgn in (1,) for x in [lerp(-0.044, 0.056, i / 12) for i in range(13)]], lambda t: 0.0072 + 0.004 * bell(t - 0.45, 0.15) + 0.002 * (bell(t, 0.1) + bell(t - 1, 0.1)), "gold", out=lambda p: V((0, 0, 1)), **G)
    lathe(group + "_collar", V((0, 0.066, 0)), V((0, 1, 0)), [(0.012, -0.008), (0.015, -0.004), (0.014, 0.008), (0.010, 0.012)], "gold", sides=12, squash=(0.6, 1.3), **G)
    lathe(group + "_grip", V((0, 0, 0)), V((0, 1, 0)), [(0.0125 + 0.0020 * (i % 2) + 0.0022 * math.sin(math.pi * i / 18), lerp(-0.070, 0.050, i / 18)) for i in range(19)], "leather", sides=12, squash=(0.8, 1.1), **G)
    lathe(group + "_pommel", V((0, -0.080, 0)), V((0, 1, 0)), [(0, -0.020), (0.010, -0.016), (0.0155, -0.004), (0.0145, 0.006), (0.010, 0.012)], "gold", sides=12, **G)
    lathe(group + "_gem", V((0, -0.100, 0)), V((0, -1, 0)), [(0.0085, -0.004), (0.0075, 0.003), (0, 0.008)], "gem", sides=8, **G)
    # Etched rune line down the flat.
    for s in (-1, 1):
        cord(group + "_etch", [V((spine_(v) - 0.002, 0.062 + v * length, s * 0.0050)) for v in [lerp(0.06, 0.62, i / 12) for i in range(13)]], 0.0018, "gem", sides=5, **G)
curved("dagger", 0.36, 0.060, 0.012, 0.0215)
curved("dirk", 0.30, 0.085, 0.022, 0.0230)


OUT = os.path.join(ROOT, "assets/models/rogue")
os.makedirs(OUT, exist_ok=True)
made = finish(body, os.path.join(OUT, "rogue"), SIZE, SAMPLES,
       scale={"hood": 1.35, "mask": 1.4, "scarf": 1.15, "jerkin": 1.35, "band": 1.0, "dagger": 1.7, "dirk": 1.7, "steelcap": 1.3, "shirt": 0.5, "cloak_lining": 0.75, "throwing": 1.3, "knee": 1.1})
if SIZE >= 2048:
    shelve(body, "Rogue", os.path.join(OUT, "rogue"), made, [("Female_Ranger", ["Legs", "Arms", "Boots"], "T_Ranger_2_BaseColor")],
           {"dagger": "r", "dirk": "l reversed"}, (0.051, 0.171, 0.890), HEROES, face=dict(sex="Female", above=1.42, hands=False, brows=(0.10, 0.03, 0.012)),
           base="Head, trousers, gloves, boots and skeleton by Quaternius.")
