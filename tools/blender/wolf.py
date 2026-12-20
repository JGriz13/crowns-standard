"""Builds the wolf: a new body, face, fur and collar on the old CC0 wolf skeleton, plus new clips.
  blender --background --python tools/blender/wolf.py            (full quality)
  blender --background --python tools/blender/wolf.py -- 512 4   (quick draft: texture size, samples)
Writes assets/models/wolf/wolf.glb (body, coat, animations) and its textures.
Full-quality runs also save a complete, reusable copy in the model library.

The wolf is laid out in the skeleton's own units: X forward, Y to its left, Z up, about 10 long.
W() turns those into the game coordinates (metres) the rest of the toolkit uses.
"""
import sys, os, math, random, shutil
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from forge import *
import forge
import numpy as np

ROOT = os.path.dirname(os.path.dirname(HERE))
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SIZE = int(args[0]) if args else 2048
SAMPLES = int(args[1]) if len(args) > 1 else 48
random.seed(8)
forge.APART = ("jaw",)
rnd = random.uniform
S, MID = 0.165, 0.365          # metres per skeleton unit; the body's centre line

PIVOT = V((3.05, 0, 4.12))
def warp(q):                   # a bigger head than the old wolf had, blended in along the neck
    return PIVOT + (q - PIVOT) * (1 + 0.24 * smooth(2.75, 3.35, q.x)) if q.x > 2.75 else q
def unwarp(q):
    r = q
    for _ in range(6 if q.x > 2.7 else 0): r = r + (q - warp(r))
    return r
def W(x, y, z):                # y measured from the centre line
    q = warp(V((x, y, z))); return V((q.y * S, q.z * S, q.x * S))
def unW0(p): return V((p.z / S, p.x / S, p.y / S))
def unW(p): return unwarp(unW0(p))                                 # game -> wolf units

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.join(ROOT, "assets/models/wolf/Wolf.fbx"))
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
for o in [o for o in bpy.data.objects if o.type == "MESH"]:
    bpy.data.objects.remove(o, do_unlink=True)
class Rig: pass
body = Rig(); body.arm = arm


# --- How the body follows the bones -----------------------------------------------

SEGS = [("Bone", (-2.9, 0, 3.15), (-1.6, 0, 3.0), 0.58), ("Bone.001", (-1.1, 0, 2.95), (1.35, 0, 2.85), 0.75), ("Bone.002", (1.75, 0, 3.15), (2.75, 0, 3.9), 0.48), ("Bone.003", (3.15, 0, 4.2), (4.4, 0, 3.95), 0.34),
        ("Bone.004", (-3.05, 0, 3.05), (-3.45, 0, 2.73), 0.14), ("Bone.005", (-3.5, 0, 2.66), (-3.95, 0, 2.1), 0.14), ("Bone.006", (-4.0, 0, 2.05), (-4.58, 0, 1.71), 0.14), ("Bone.007", (-4.65, 0, 1.68), (-5.6, 0, 1.45), 0.12)]
for s, f, r in ((1, (17, 18, 19), (8, 9, 10)), (-1, (14, 15, 16), (11, 12, 13))):
    n = lambda k: "Bone.%03d" % k
    SEGS += [(n(f[0]), (1.02, s * 0.62, 2.35), (1.22, s * 0.70, 1.12), 0.20), (n(f[1]), (1.24, s * 0.70, 0.95), (1.22, s * 0.70, 0.28), 0.12), (n(f[2]), (1.38, s * 0.70, 0.10), (1.70, s * 0.70, 0.10), 0.12),
             (n(r[0]), (-2.35, s * 0.48, 2.45), (-2.55, s * 0.56, 1.45), 0.28), (n(r[1]), (-2.95, s * 0.56, 1.05), (-3.20, s * 0.56, 0.28), 0.13), (n(r[2]), (-3.0, s * 0.56, 0.10), (-2.72, s * 0.56, 0.10), 0.12)]
SEGS = [(n, V(a), V(b), r) for n, a, b, r in SEGS]

def skin(p, only=None):
    q = unW(p); out = {}
    for n, a, b, r in SEGS:
        if only and n not in only: continue
        ab = b - a; t = clamp((q - a).dot(ab) / ab.length_squared)
        d = max(0.0, (q - a - ab * t).length - r)
        out[n] = math.exp(-(d / 0.20) ** 2) + 1e-9 / (1 + d)
    top = sorted(out.items(), key=lambda t: -t[1])[:4]; tot = sum(v for _, v in top)
    return {n: v / tot for n, v in top}
HEAD_W, NECK_W, JAW = {"Bone.003": 1.0}, {"Bone.002": 1.0}, {"Jaw": 1.0}


# --- The markings of a grey wolf -----------------------------------------------------

def mixc(a, b, t): return tuple(lerp(x, y, t) for x, y in zip(a, b))
DARK, GREY, TAN, CREAM, WHITE = (0.050, 0.048, 0.050), (0.185, 0.175, 0.168), (0.228, 0.196, 0.162), (0.430, 0.402, 0.360), (0.620, 0.590, 0.545)
NOSE = V((4.290, 0, 4.090))
def EYE(s): return V((3.775, s * 0.212, 4.285))
def ridge(x):            # height of the back along the body
    k = [(-5.5, 1.6), (-4.5, 1.85), (-3.6, 2.9), (-2.6, 3.65), (-1.2, 3.62), (0.4, 3.70), (1.4, 3.95), (2.1, 4.10), (2.8, 4.50), (3.4, 4.65), (5, 4.4)]
    for (a, u), (b, w) in zip(k, k[1:]):
        if x <= b: return lerp(u, w, clamp((x - a) / (b - a)))
    return 4.4
def pelt(q, noise=0.0):
    x, y, z = q.x, abs(q.y), q.z
    if x > 3.05:          # head: the pale mask and dark crown of a grey wolf
        if x > 3.55 and z < 3.885 and y < 0.11: return (0.085, 0.022, 0.022)                                   # roof of the mouth
        c = mixc(mixc(GREY, TAN, 0.40), DARK, 0.62 * smooth(4.28, 4.56, z + noise * 0.05) * smooth(3.95, 3.35, x))
        c = mixc(c, mixc(GREY, TAN, 0.7), 0.75 * smooth(3.62, 3.80, x) * smooth(0.17, 0.10, y))                 # bridge of the nose
        c = mixc(c, WHITE, smooth(4.175, 4.07, z + (x - 3.70) * 0.06 + noise * 0.03) * smooth(3.22, 3.40, x + noise * 0.05))   # cheeks, lips and chin
        c = mixc(c, WHITE, smooth(4.02, 3.90, z))
        c = mixc(c, CREAM, 0.80 * bell((q - V((3.62, math.copysign(0.150, q.y), 4.455))).length, 0.080))        # pale spots over the eyes
        d = (q - EYE(1 if q.y >= 0 else -1)).length
        c = mixc(c, DARK, 0.80 * smooth(0.135, 0.075, d))                                                      # dark round the eyes
        c = mixc(c, DARK, 0.45 * bell(z - 4.17 + (x - 3.8) * 0.35, 0.028) * smooth(3.74, 3.80, x) * smooth(4.02, 3.92, x) * smooth(0.09, 0.14, y))      # tear line
        return mixc(c, DARK, 0.75 * smooth(0.135, 0.085, (q - NOSE).length))
    if x < -3.0 and z < ridge(x) + 0.5 and y < 0.45 and z > 1.2 and x < -3.35 + 0.25 * (z - 2.6):           # tail: dark above, pale below, black tip
        c = mixc(GREY, DARK, smooth(-4.9, -5.5, x))
        return mixc(c, DARK, 0.6 * smooth(ridge(x) - 0.22, ridge(x) + 0.1, z + noise * 0.2))
    d = ridge(x) - z + noise * 0.28
    c = mixc(DARK, GREY, smooth(0.12, 0.72, d))
    c = mixc(c, TAN, 0.65 * smooth(0.75, 1.2, d))
    c = mixc(c, CREAM, smooth(1.15, 1.85, d))
    if x > 1.6: c = mixc(c, WHITE, smooth(2.9, 2.2, z - (x - 1.6) * 0.9))                                         # pale throat and chest
    if z < 1.9: c = mixc(c, mixc(CREAM, TAN, 0.35 * smooth(0.2, 0.05, abs(y - 0.6) * 0 + abs(z - 1.1) * 0.2)), smooth(2.0, 1.5, z))
    return c

def painted(ob, fn):
    col = ob.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in ob.data.vertices:
        col.data[v.index].color = fn(unW(to_g(v.co))) + (1,)


# --- Body: lofted masses, melted together ------------------------------------------------

def loft(rows, name, n=20):
    """rows: (x, z, half height, half width, y) along a limb; sections stand square to the path."""
    vs, fs = [], []
    P = [V((r[0], r[4] if len(r) > 4 else 0.0, r[1])) for r in rows]
    for i, r in enumerate(rows):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        sd = V((0, 1, 0)); up = t.cross(sd).normalized()
        if up.length < 0.1: up = V((1, 0, 0))
        sd = up.cross(t).normalized()
        for k in range(n):
            a = math.tau * k / n
            vs.append(P[i] + up * math.cos(a) * r[2] + sd * math.sin(a) * r[3])
    fs = grid_faces(n, len(rows), True) + [tuple(range(n))[::-1], tuple((len(rows) - 1) * n + k for k in range(n))]
    return vs, fs
def ball(c, r): return loft([(c[0] + r[0] * math.sin(t), c[2], max(0.01, r[2] * math.cos(t)), max(0.01, r[1] * math.cos(t)), c[1]) for t in [lerp(-1.5, 1.5, i / 10) for i in range(11)]], "ball", 16)
def thick_spline(rows, n):
    P = spline([V((r[0], r[1], 0)) for r in rows], n); Q = spline([V((r[2], r[3], r[4] if len(r) > 4 else 0)) for r in rows], n)
    return [(p.x, p.y, q.x, q.y, q.z) for p, q in zip(P, Q)]

masses = [loft(thick_spline([(-3.10, 3.10, 0.30, 0.28), (-2.75, 3.04, 0.56, 0.46), (-2.1, 3.02, 0.66, 0.54), (-1.2, 2.99, 0.60, 0.50), (-0.4, 2.92, 0.70, 0.54), (0.4, 2.80, 0.86, 0.60), (1.05, 2.78, 0.96, 0.62), (1.6, 2.92, 0.94, 0.58),
                             (2.05, 3.22, 0.76, 0.48), (2.45, 3.62, 0.60, 0.40), (2.85, 3.96, 0.50, 0.36), (3.15, 4.14, 0.42, 0.34)], 44), "torso"),
          ball((3.32, 0, 4.22), (0.50, 0.385, 0.400)), ball((3.10, 0.0, 4.08), (0.42, 0.40, 0.42)),
          loft(thick_spline([(3.40, 4.21, 0.35, 0.34), (3.62, 4.14, 0.285, 0.270), (3.82, 4.080, 0.222, 0.210), (4.02, 4.050, 0.190, 0.178), (4.17, 4.045, 0.162, 0.154), (4.27, 4.055, 0.104, 0.112)], 14), "muzzle"),
          loft([(-2.95, 3.12, 0.22, 0.20), (-3.45, 2.73, 0.17, 0.16), (-3.95, 2.12, 0.15, 0.14), (-4.58, 1.72, 0.13, 0.12), (-5.30, 1.53, 0.06, 0.06)], "tail")]
for s in (1, -1):
    masses += [ball((3.58, s * 0.150, 4.375), (0.22, 0.110, 0.095)), ball((3.36, s * 0.27, 4.06), (0.32, 0.15, 0.24)),          # brows, cheeks
        loft(thick_spline([(0.92, 3.15, 0.50, 0.16, s * 0.48), (0.98, 2.70, 0.46, 0.20, s * 0.56), (0.92, 2.20, 0.34, 0.195, s * 0.63), (1.02, 1.75, 0.225, 0.165, s * 0.68), (1.14, 1.35, 0.150, 0.130, s * 0.70),
                           (1.20, 1.00, 0.140, 0.130, s * 0.70), (1.20, 0.65, 0.110, 0.108, s * 0.70), (1.26, 0.32, 0.130, 0.130, s * 0.70), (1.36, 0.12, 0.130, 0.140, s * 0.70)], 30), "front"),
        loft(thick_spline([(-2.35, 3.00, 0.62, 0.20, s * 0.34), (-2.30, 2.55, 0.62, 0.26, s * 0.44), (-2.22, 2.05, 0.46, 0.235, s * 0.52), (-2.42, 1.62, 0.28, 0.180, s * 0.56), (-2.82, 1.25, 0.175, 0.125, s * 0.56),
                           (-3.08, 1.00, 0.150, 0.110, s * 0.56), (-3.14, 0.65, 0.110, 0.100, s * 0.56), (-3.14, 0.32, 0.125, 0.125, s * 0.56), (-3.05, 0.12, 0.120, 0.135, s * 0.56)], 34), "rear")]
    for fx, fy in ((1.46, 0.70), (-2.94, 0.56)):
        for k, (dy, dx) in enumerate(((-0.108, -0.03), (-0.038, 0.045), (0.038, 0.045), (0.108, -0.03))):
            masses.append(ball((fx + dx, s * fy + dy, 0.095), (0.155, 0.052, 0.085)))
        masses.append(ball((fx - 0.14, s * fy, 0.10), (0.17, 0.125, 0.09)))
vs, fs = [], []
for v, f in masses:
    fs += [tuple(i + len(vs) for i in g) for g in f]; vs += v
me = bpy.data.meshes.new("wolf"); me.from_pydata([to_b(W(*v)) for v in vs], [], fs)
ob = bpy.data.objects.new("wolf", me); bpy.context.scene.collection.objects.link(ob)
m = ob.modifiers.new("melt", "REMESH"); m.mode = "VOXEL"; m.voxel_size = 0.034 * S; m.adaptivity = 0
m = ob.modifiers.new("soft", "SMOOTH"); m.factor = 0.5; m.iterations = 9
dg = bpy.context.evaluated_depsgraph_get(); fine = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), depsgraph=dg)
FINE = BVHTree.FromPolygons([v.co.copy() for v in fine.vertices], [tuple(p.vertices) for p in fine.polygons])
m = ob.modifiers.new("fewer", "DECIMATE"); m.ratio = 0.16
dg = bpy.context.evaluated_depsgraph_get(); low = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), depsgraph=dg)
bpy.data.objects.remove(ob, do_unlink=True)
print("body:", len(fine.polygons), "->", len(low.polygons))
hide = part("hide_body", [to_g(v.co) for v in low.vertices], [tuple(p.vertices) for p in low.polygons], "pelt", weights=skin, smooth_angle=80)
painted(hide, pelt)
def surface_at(q, d):         # nearest skin point towards the body from outside, in wolf units
    h = FINE.ray_cast(to_b(W(*q)), to_b(W(*d)).normalized(), 3.0)
    return (unW(to_g(h[0])), unW(to_g(h[1])).normalized()) if h[0] else (V(q), V(d) * -1)


# --- Face ---------------------------------------------------------------------------------

EARS = []
for s in (1, -1):
    n = V((0.60, s * 0.78, 0.17)).normalized(); c, _ = surface_at(tuple(EYE(s) + n * 1.2), tuple(-n)); c = c - n * 0.026
    e, nn = W(*c), W(*n).normalized()
    R = 0.092
    ball_ = lambda r: (r * S, (math.sqrt(max(0.0, R * R - r * r)) - 0.038) * S)
    lathe("eye_white", e, nn, [ball_(r) for r in (0.084, 0.074, 0.066)], "wet", sides=20, weights=HEAD_W)
    lathe("eye_iris", e, nn, [ball_(r) for r in (0.066, 0.054, 0.040, 0.025)], "amber", sides=20, weights=HEAD_W)
    lathe("eye_pupil", e, nn, [ball_(r) for r in (0.025, 0.013, 0.0)], "wet", sides=16, weights=HEAD_W)
    # Slanted almond lids: the inner corner low and towards the nose, the outer one high.
    inner = V((1, -s * 0.60, -0.42)); inner = (inner - n * inner.dot(n)).normalized(); up_ = n.cross(inner).normalized()
    if up_.z < 0: up_ = -up_
    lid = lambda t, k: c + inner * math.cos(t) * 0.098 * (1.14 if math.cos(t) > 0 else 1.0) + up_ * math.sin(t) * (0.035 if math.sin(t) > 0 else 0.046) * k
    on_ball = lambda q, g: c + n * -0.038 + ((q - c) + n * math.sqrt(max(0.0005, (R + g) ** 2 - min((q - c).length, R) ** 2))).normalized() * (R + g)
    cord("eye_rim", [W(*(on_ball(lid(math.tau * i / 22, 1.0), 0.004))) for i in range(22)], 0.0135 * S, "wet", loop=True, sides=6, flat=0.7, out=lambda p: nn, weights=HEAD_W)
    for sg in (1, -1):       # lids: dark skin from the rim outwards, under the fur
        g = [[on_ball(c + (lid(t, 1.0) - c) * lerp(1.0, 1.75, j / 3), 0.005 + 0.003 * j) for t in [sg * math.pi * i / 12 for i in range(13)]] for j in range(4)]
        o = part("eye_lid", [W(*q) for r in g for q in r], grid_faces(13, 4, False), "pelt", weights=HEAD_W, smooth_angle=80); painted(o, lambda q: (0.030, 0.026, 0.026))
    gl = on_ball(c + inner * 0.020 + up_ * 0.024, 0.0020)
    lathe("eye_glint", W(*gl), nn, [(0.0065 * S, 0), (0.004 * S, 0.002 * S), (0, 0.003 * S)], "glint", sides=8, weights=HEAD_W)
    # Ears: thick triangles with rounded tips, set deep in the fur and turned slightly outwards.
    def ear(u, v, inner=0.0, s=s):
        a = lerp(-1.30, 1.30, u); w = 0.215 * (1 - v ** 2.1) ** 0.80 + 0.006
        p = V((3.13, s * 0.215, 4.36)).lerp(V((3.15, s * 0.350, 4.90)), v)
        across = math.sin(a) * w; deep = (math.cos(a) - 0.35) * w * 0.62
        return p + V((-deep * 0.94 + inner - 0.30 * across * s * 0 + 0.045 * math.sin(v * 2.6), across * 0.94 + s * deep * -0.30, 0)) + V((0.28 * across * -s, 0, 0))
    EW = {"Ear_l" if s > 0 else "Ear_r": 1.0}
    o = part("ear", [W(*ear(i / 14, j / 10)) for j in range(11) for i in range(15)], grid_faces(15, 11, False), "pelt", thick=0.030 * S, weights=EW, smooth_angle=80)
    painted(o, lambda q: mixc(mixc(GREY, TAN, 0.6), DARK, smooth(4.70, 4.90, q.z)))
    o = part("ear_inner", [W(*ear(lerp(0.10, 0.90, i / 8), lerp(0.0, 0.90, j / 7), 0.022)) for j in range(8) for i in range(9)], grid_faces(9, 8, False), "pelt", weights=EW, smooth_angle=80)
    painted(o, lambda q: mixc((0.26, 0.185, 0.155), (0.10, 0.070, 0.060), smooth(4.50, 4.85, q.z)))
    EARS.append((s, ear, EW))
# Nose pad with nostrils.
def nose(u, v):
    a = u * math.tau; b = lerp(-1.40, 1.50, v); r = math.cos(b); up_ = math.cos(a)
    return W(*(NOSE + V((math.sin(b) * 0.066 + 0.012 * up_ * r, math.sin(a) * r * (0.092 + 0.012 * up_), up_ * r * (0.052 if up_ > 0 else 0.066)))))
surface("nose", nose, 20, 10, "wet", closed=True, out=lambda p: p - W(*NOSE), weights=HEAD_W, smooth_angle=80)
for s in (1, -1):
    cord("nostril", [W(*(NOSE + V(q))) for q in ((0.064, s * 0.026, -0.006), (0.058, s * 0.048, 0.010), (0.036, s * 0.076, 0.004), (0.014, s * 0.088, -0.014))], lambda t: lerp(0.016, 0.007, t) * S, "dark", sides=6, weights=HEAD_W)
# Mouth: closed, the jaw tucks up inside the lips. Open, it shows gums, teeth and a tongue.
MW = lambda x: lerp(0.185, 0.088, clamp((x - 3.45) / 0.78) ** 1.1)                  # half width of the mouth
def jaw(u, v):
    a = u * math.tau; x = lerp(3.36, 4.14, v); h = lerp(0.180, 0.092, v) * (1 if v < 0.9 else 0.72)
    w = MW(x) * (1 if v < 0.9 else 0.80)
    return W(x, math.sin(a) * w, 3.920 + (math.cos(a) * h if math.cos(a) < 0 else math.cos(a) * h * 0.04))
JG = [[jaw(i / 20, j / 12) for i in range(20)] for j in range(13)]
o = part("jaw", [q for r in JG for q in r], grid_faces(20, 13, True) + [tuple(range(20))[::-1], tuple(240 + k for k in range(20))], "pelt", weights=JAW, smooth_angle=80, solid=True)
painted(o, lambda q: (0.085, 0.022, 0.022) if q.z > 3.905 and abs(q.y) < MW(q.x) * 0.9 else mixc(WHITE, CREAM, 0.5))
for s in (1, -1):
    cord("lip", [W(x, s * MW(x) * 1.02, 3.898) for x in [lerp(3.46, 4.17, i / 10) for i in range(11)]], 0.013 * S, "wet", sides=6, weights=HEAD_W)
    cord("jaw_lip", [W(x, s * MW(x) * 0.97, 3.912) for x in [lerp(3.46, 4.08, i / 10) for i in range(11)]], 0.011 * S, "wet", sides=6, weights=JAW)
    for x, ln, r in ((4.12, 0.100, 0.024), (4.03, 0.052, 0.016), (3.96, 0.052, 0.017), (3.87, 0.060, 0.019), (3.77, 0.072, 0.023), (3.66, 0.060, 0.021)):
        y = s * MW(x) * 0.80
        lathe("tooth", W(x, y, 3.895), W(0.10, -s * 0.06, -1), [(r * S, 0), (r * 0.8 * S, ln * 0.45 * S), (0, ln * S)], "bone", sides=6, weights=HEAD_W)
        lathe("tooth", W(x - 0.055 + (0.015 if ln > 0.09 else 0), y * 0.94, 3.915), W(0.08, s * 0.05, 1), [(r * 0.9 * S, 0), (r * 0.7 * S, ln * 0.40 * S), (0, ln * 0.85 * S)], "bone", sides=6, weights=JAW)
for i in range(6):
    y = lerp(-0.052, 0.052, i / 5)
    lathe("tooth", W(4.200 - abs(y) * 0.5, y, 3.900), W(0.1, 0, -1), [(0.010 * S, 0), (0.008 * S, 0.026 * S), (0, 0.040 * S)], "bone", sides=5, weights=HEAD_W)
    lathe("tooth", W(4.105 - abs(y) * 0.5, y * 0.9, 3.912), W(0.1, 0, 1), [(0.009 * S, 0), (0.007 * S, 0.022 * S), (0, 0.036 * S)], "bone", sides=5, weights=JAW)
surface("tongue", lambda u, v: W(lerp(3.42, 4.08, v), (u - 0.5) * 2 * 0.092 * (1 - v ** 5 * 0.7), 3.936 + 0.018 * math.sin(v * 3) - 0.016 * bell(u - 0.5, 0.12)), 9, 12, "gum", out=lambda p: V((0, 1, 0)), thick=0.018 * S, weights=JAW, smooth_angle=80)
# Claws.
CW = {1: ("Bone.019", "Bone.010"), -1: ("Bone.016", "Bone.013")}
for s in (1, -1):
    for (fx, fy), bone in zip(((1.46, 0.70), (-2.94, 0.56)), CW[s]):
        for dy, dx in ((-0.108, -0.03), (-0.038, 0.045), (0.038, 0.045), (0.108, -0.03)):
            x, y = fx + dx + 0.135, s * fy + dy
            cord("claw", [W(x, y, 0.105), W(x + 0.055, y, 0.085), W(x + 0.095, y, 0.030)], lambda t: lerp(0.023, 0.004, t) * S, "wet", sides=6, weights={bone: 1.0})


# --- Collar in team colour --------------------------------------------------------------------

CC, CT = V((2.33, 0, 3.52)), V((0.74, 0, 0.67)).normalized()      # centre and axis of the neck there
CU = V((-CT.z, 0, CT.x))                                            # towards the nape
def collar(a, t, grow=0.0):
    """Angle round the neck (0 = nape, 180 = throat), distance along it."""
    d = CU * math.cos(rad(a)) + V((0, 1, 0)) * math.sin(rad(a))
    r = 1 / math.sqrt((math.cos(rad(a)) / (0.74 if math.cos(rad(a)) > 0 else 0.70)) ** 2 + (math.sin(rad(a)) / 0.57) ** 2)
    return CC + CT * t + d * (r + grow)
gout = lambda p: p - W(*CC)
ringc = lambda t, g: [W(*collar(a, t, g)) for a in range(0, 360, 8)]
part("collar", [W(*collar(i * 8, lerp(-0.150, 0.150, j / 4), 0.018 * math.sin(math.pi * j / 4))) for j in range(5) for i in range(45)], grid_faces(45, 5, True), "dyed", thick=0.045 * S, bevel=0.010 * S, weights=NECK_W, smooth_angle=50)
for t in (-0.150, 0.150):
    cord("collar_edge", ringc(t, 0.004), 0.030 * S, "gold", loop=True, sides=8, weights=NECK_W)
for i in range(18):
    a = i * 20 + 10
    if abs(a - 180) < 25: continue
    p = collar(a, 0, 0.018); d = W(*(p - CC)).normalized()
    lathe("collar_stud", W(*p), d, [(0.048 * S, 0), (0.044 * S, 0.026 * S), (0.018 * S, 0.075 * S), (0, 0.088 * S)], "steel", sides=10, weights=NECK_W)
# A medal with the crown, under the throat.
p = collar(180, 0.0, 0.03); mc = p + V((0.10, 0, -0.18)); md = V((0.92, 0, -0.38)).normalized()
cord("medal_ring", [W(*(p + V((0.03, 0, -0.02)) + V((math.cos(t) * 0.05, 0, math.sin(t) * 0.06)))) for t in [math.tau * i / 12 for i in range(12)]], 0.013 * S, "gold", loop=True, sides=6, weights=NECK_W)
lathe("medal", W(*mc), W(*md).normalized(), [(0, -0.018 * S), (0.150 * S, -0.018 * S), (0.165 * S, 0), (0.150 * S, 0.018 * S), (0.128 * S, 0.018 * S), (0.122 * S, 0.008 * S), (0, 0.008 * S)], "gold", sides=22, weights=NECK_W)
mu = V((0.38, 0, 0.92)).normalized()
relief("medal_crown", [(x, y - 0.055) for x, y in crown(0.130, 0.125)], lambda x, y, h: W(*mc) + W(0, -x, 0) + W(*(mu * y)) + W(*md) * (0.010 + h / S), 0.024 * S, "steel", bevel=0.002 * S, step=0.04, weights=NECK_W)
# A kerchief knotted over the shoulders, so the team shows from above.
def cloth_(u, v):
    a = lerp(-100, 100, u); s_ = abs(u - 0.5) * 2
    t = -0.14 - v * lerp(0.92, 0.10, s_ ** 1.2)
    c = CC + CT * t * 0.92 + V((-0.12 * v, 0, -0.10 * v)); d = CU * math.cos(rad(a)) + V((0, 1, 0)) * math.sin(rad(a))
    far = c + d * 2.2; hit, _ = surface_at(tuple(far), tuple(-d))
    return hit + d * (0.190 + 0.050 * v + 0.030 * math.sin(u * 22) * v)
grid = [[cloth_(i / 32, j / 12) for i in range(33)] for j in range(13)]
for _ in range(3):
    grid = [[(grid[j][max(i - 1, 0)] + grid[j][min(i + 1, 32)] + grid[max(j - 1, 0)][i] + grid[min(j + 1, 12)][i] + grid[j][i] * 2) / 6 if 0 < j < 12 and 0 < i < 32 else grid[j][i] for i in range(33)] for j in range(13)]
fk = ["thread" if 0.80 < (j + 0.5) / 12 < 0.90 else "cloth" for j in range(12) for i in range(32)]
part("kerchief", [W(*p) for r in grid for p in r], grid_faces(33, 13, False), "cloth", face_kind=fk, thick=0.022 * S, smooth_angle=80, weights=lambda p: skin(p, ("Bone.001", "Bone.002")))


# --- Fur: thousands of tufts, coloured from the markings ------------------------------------------

def flow(q):
    """Which way the fur lies."""
    x, y, z = q; s = 1 if y >= 0 else -1
    if x > 3.0:
        back = V((-1.0, s * 0.10, 0.02))
        back = back.lerp(V((-0.80, s * 0.12, 0.42)), smooth(4.26, 4.42, z) * smooth(3.95, 3.70, x))            # up over the forehead
        back = back.lerp(V((-0.72, s * 0.42, -0.50)), smooth(4.16, 4.00, z) * smooth(3.78, 3.45, x))           # out and down the cheeks
        return back.lerp(V((-0.85, s * 0.05, -0.50)), smooth(4.02, 3.92, z) * smooth(3.70, 3.85, x))           # over the lips
    if x < -3.15 and abs(y) < 0.42 and z > 1.35: return V((-0.75, 0, -0.62)) if x > -4.2 else V((-1, 0, -0.30))
    if z < 1.75: return V((-0.25, 0, -1))
    if x > 1.5: return V((-0.60, s * 0.15, -0.85))
    return V((-1.0, 0, lerp(-0.65, -0.10, smooth(2.4, 3.5, z))))
def length(q):
    x, y, z = q.x, abs(q.y), q.z
    if z < 0.16: return 0.0
    if x > 3.0:
        if (q - NOSE).length < 0.092 or (x > 3.55 and z < 3.89 and y < 0.13): return 0.0
        l = lerp(0.150, 0.070, smooth(3.55, 4.10, x))
        l += 0.34 * smooth(3.66, 3.28, x) * smooth(4.32, 4.02, z) + 0.12 * smooth(3.45, 3.10, x)               # cheek ruff
        d = (q - EYE(1 if q.y >= 0 else -1)).length
        return 0.0 if d < 0.090 else l * lerp(0.40, 1.0, smooth(0.086, 0.21, d))
    if x < -3.15 and y < 0.42 and z > 1.3: return 0.52 + 0.16 * bell(x + 4.3, 0.7)
    if z < 1.75:
        l = 0.08 + 0.05 * smooth(0.2, 0.6, z) + 0.10 * smooth(1.0, 1.7, z)
        return l + (0.16 if x < -2.2 and z > 1.15 else 0)
    l = 0.34
    l += 0.30 * smooth(1.1, 2.0, x)                                   # ruff
    l += 0.14 * smooth(0.45, 0.10, ridge(x) - z) * smooth(-1.0, 1.2, x)      # hackles
    l += 0.12 * smooth(2.5, 2.0, z)                                   # belly and chest fringe
    return l
from mathutils.kdtree import KDTree
under = KDTree(33 * 13)
for i, p in enumerate(p for r in grid for p in r): under.insert(p, i)
under.balance()
vs, fs, cols, nrm, uvs, wts = [], [], [], [], [], []
def tuft(p, n, f, ln, wd, lift, w, col, shade=1.0, sink=0.020, root=0.62):
    """One lock of fur: a narrow strip of three quads, from root p along f, standing off the skin by lift."""
    sd = n.cross(f).normalized(); base = len(vs)
    for j in range(4):
        t = j / 3
        c = p - n * sink + f * ln * t + n * ln * lift * math.sin(t * 2.0) * 0.9 + V((0, 0, -ln * 0.10 * t * t)); ww = wd * (1 - 0.45 * t)
        for x in (-1, 1):
            vs.append(W(*(c + sd * x * ww))); uvs.append((0.5 + 0.5 * x, t)); wts.append(w)
            cols.append(tuple(q * shade * lerp(root, 1.10, t ** 0.8) for q in col) + (1,)); nrm.append(W(*(n + f * 0.25 * t + sd * x * 0.35)).normalized())
    fs.extend((base + 2 * j, base + 2 * j + 1, base + 2 * j + 3, base + 2 * j + 2) for j in range(3))
def lie(f, n, jitter):
    f = f - n * f.dot(n); f = f.normalized() if f.length > 1e-3 else V((-1, 0, 0))
    return (f + V((rnd(-1, 1), rnd(-1, 1), rnd(-1, 1))) * jitter).normalized()

fine.calc_loop_triangles()
co = np.array([unW(to_g(v.co)) for v in fine.vertices]); nr = np.array([unW0(to_g(v.normal)).normalized() for v in fine.vertices])
idx = np.array([t.vertices for t in fine.loop_triangles]); A = co[idx]
area = np.linalg.norm(np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]), axis=1)
rng = np.random.default_rng(4); mid = A.mean(1); L0 = np.array([length(V(m)) for m in mid])
def roots(count, dens):
    for k in rng.choice(len(idx), count, p=dens / dens.sum()):
        a, b = rng.random(2)
        if a + b > 1: a, b = 1 - a, 1 - b
        yield V(A[k][0] * (1 - a - b) + A[k][1] * a + A[k][2] * b), V(nr[idx[k]].mean(0)).normalized()
body_d = np.where((L0 > 0) & (mid[:, 0] < 3.10), area / np.clip(L0, 0.07, 0.5), 0)
face_d = np.where((L0 > 0) & (mid[:, 0] >= 3.02), area / np.clip(L0, 0.06, 0.5) ** 1.5, 0)
for p, n in roots(13500, body_d):
    ln = length(p) * rnd(0.75, 1.2)
    along = (p - CC).dot(CT)                                           # flattened where the collar sits
    press = smooth(0.24, 0.12, abs(along)) if p.x > 1.5 else 0
    if p.x > 1.5 and along > 0.12: ln = min(ln, max(0.05, along - 0.04))      # fur in front stops at the collar
    if press > 0.95 or ln < 0.04: continue
    ln *= 1 - 0.55 * press
    if under.find(p)[2] < 0.185 and n.z > -0.2: press = max(press, 0.9); ln *= 0.7
    f = lie(flow(p), n, 0.16)
    tuft(p, n, f, ln, clamp(ln * 0.27, 0.032, 0.115) * rnd(0.85, 1.2), rnd(0.10, 0.26) * (1 - 0.8 * press), skin(W(*p)), pelt(p + f * ln * 0.6, rnd(-0.32, 0.32)), rnd(0.90, 1.10), sink=min(0.020, ln * 0.10))
for p, n in roots(7500, face_d):
    ln = length(p) * rnd(0.80, 1.20)
    if ln < 0.02: continue
    f = lie(flow(p), n, 0.10)
    tuft(p, n, f, ln, clamp(ln * 0.26, 0.016, 0.075) * rnd(0.85, 1.2), rnd(0.16, 0.30), HEAD_W if p.x > 3.2 else skin(W(*p)), pelt(p + f * ln * 0.4, rnd(-0.6, 0.6)), rnd(0.90, 1.10), sink=ln * 0.05, root=0.74)
for _ in range(900):         # chin and lower jaw
    v, u = rnd(0.02, 0.97), rnd(0.23, 0.77); i, j = u * 20, v * 12
    q = [unW(jaw(u + du, v + dv)) for du, dv in ((0, 0), (0.02, 0), (0, 0.02))]; n = (q[1] - q[0]).cross(q[2] - q[0]).normalized()
    if n.dot(q[0] - V((q[0].x, 0, 3.92))) < 0: n = -n
    ln = lerp(0.20, 0.075, v) * rnd(0.8, 1.2)
    tuft(q[0], n, lie(V((-1, 0.12 * (1 if q[0].y > 0 else -1), -0.12)), n, 0.10), ln, clamp(ln * 0.26, 0.017, 0.05), rnd(0.14, 0.26), JAW, mixc(WHITE, CREAM, rnd(0.1, 0.5)), rnd(0.92, 1.08), sink=ln * 0.05, root=0.74)
for s, ear, EW in EARS:
    for k in range(620):     # short fur on the backs and rims, long pale fluff inside
        u, v = rnd(0.0, 1.0), rnd(0.0, 0.97) ** 0.9
        q, a, b = ear(u, v), ear(min(u + 0.03, 1.03), v), ear(u, min(v + 0.03, 1.0)); n = (a - q).cross(b - q).normalized()
        if n.x > 0: n = -n
        tipd = (ear(0.5, 1.0) - q).normalized(); f = lie((b - q).normalized() * 0.8 + tipd * 0.5, n, 0.08); ln = rnd(0.065, 0.105)
        tuft(q + n * 0.031, n, f, ln, 0.022, rnd(0.14, 0.26), EW, mixc(mixc(GREY, TAN, 0.55), DARK, smooth(4.66, 4.88, q.z + rnd(-0.05, 0.05))), rnd(0.9, 1.1), sink=0.002, root=0.74)
    for k in range(90):
        side_ = random.choice((-1, 1)); u = 0.5 + side_ * rnd(0.12, 0.46); v = rnd(0.0, 0.55); q = ear(u, v, 0.024)
        f = (ear(0.5, min(1, v + 0.45), 0.10) - q).normalized()
        tuft(q, V((0.9, s * 0.35, 0.1)).normalized(), f, rnd(0.14, 0.24) * (1 - 0.45 * v), 0.026, 0.25, EW, mixc(CREAM, WHITE, rnd(0, 0.8)), rnd(0.85, 1.05), sink=0.0, root=0.70)
cm = bpy.data.meshes.new("coat"); cm.from_pydata([to_b(v) for v in vs], [], fs)
cm.uv_layers.new(name="UVMap"); cm.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
for l in cm.loops: cm.uv_layers[0].data[l.index].uv = uvs[l.vertex_index]
cm.color_attributes[0].data.foreach_set("color", [c for q in cols for c in q])
cm.polygons.foreach_set("use_smooth", [True] * len(cm.polygons))
cm.normals_split_custom_set_from_vertices([to_b(n) for n in nrm])
coat = bpy.data.objects.new("coat", cm)
gr = {}
for i, w in enumerate(wts):
    for b, k in w.items():
        if k > 0.01:
            if b not in gr: gr[b] = coat.vertex_groups.new(name=b)
            gr[b].add([i], k, "REPLACE")
print("coat:", len(fs), "quads")

OUT = os.path.join(ROOT, "assets/models/wolf")
# Strand mask: each strip of the coat is split into tapering hairs.
TS = 256
img = np.zeros((TS, TS, 4), np.float32); img[..., :3] = 1
u = (np.arange(TS) + 0.5) / TS; yy = u[:, None]
for h in range(26):       # hairs drawn together into a pointed lock
    c0 = (h + 0.5) / 26 * 2 - 1
    top = (1 - 0.55 * abs(c0) ** 1.3) * rng.uniform(0.72, 1.0); wid = rng.uniform(0.017, 0.030)
    d = np.abs(u[None, :] - (0.5 + 0.47 * c0 * (1 - 0.62 * yy ** 1.4) + rng.uniform(-0.04, 0.04) * yy ** 2)); w_ = wid * np.clip(1 - (yy / top) ** 2.5, 0, 1)
    on = np.clip((w_ - d) * 110, 0, 1); tone = rng.uniform(0.52, 1.0)
    img[..., 3] = np.maximum(img[..., 3], on)
    img[..., :3] = np.where((on > 0.4)[..., None], tone, img[..., :3])
im = bpy.data.images.new("strands", TS, TS, alpha=True); im.alpha_mode = "STRAIGHT"; im.pixels.foreach_set(img.ravel()); im.filepath_raw = os.path.join(OUT, "wolf_strands.png"); im.file_format = "PNG"; im.save()


# --- Skeleton extras and new clips -----------------------------------------------------------------

bpy.context.scene.collection.objects.link(coat) if coat.name not in bpy.context.scene.collection.objects else None
select([arm]); bpy.ops.object.mode_set(mode="EDIT")
inv = arm.matrix_world.inverted()
for n, a, b in (("Jaw", (3.45, 0, 3.95), (4.30, 0, 3.84)), ("Ear_l", (3.12, 0.245, 4.46), (3.12, 0.365, 4.9)), ("Ear_r", (3.12, -0.245, 4.46), (3.12, -0.365, 4.9))):
    a, b = warp(V(a)), warp(V(b))
    e = arm.data.edit_bones.new(n); e.head = inv @ V((a[0], a[1] + MID, a[2])); e.tail = inv @ V((b[0], b[1] + MID, b[2])); e.parent = arm.data.edit_bones["Bone.003"]
bpy.ops.object.mode_set(mode="OBJECT")
scn = bpy.context.scene; scn.render.fps = 24
acts = {a.name.split("|")[-1]: a for a in bpy.data.actions}
if not arm.animation_data: arm.animation_data_create()
def use(a):
    arm.animation_data.action = a
    if hasattr(arm.animation_data, "action_slot") and a.slots: arm.animation_data.action_slot = a.slots[0]
use(acts["Idle"]); scn.frame_set(1); bpy.context.view_layer.update()
STAND = {b.name: b.matrix_basis.copy() for b in arm.pose.bones}
order = []
def walk(b): order.append(b.name); [walk(c) for c in b.children]
[walk(b) for b in arm.pose.bones if not b.parent]
def clip(name, keys):
    """keys: [(frame, {bone: (roll, pitch, yaw) in degrees about the wolf's own axes}, (dx, dz))]. Pitch up is positive."""
    a = bpy.data.actions.new(name); arm.animation_data.action = a
    for fr, turns, move in keys:
        for n in order: arm.pose.bones[n].matrix_basis = STAND[n].copy()
        bpy.context.view_layer.update()
        for n in order:
            t = turns.get(n)
            if t is None and not (n == "Bone" and move != (0, 0)): continue
            pb = arm.pose.bones[n]; M = arm.matrix_world @ pb.matrix; h = M.to_translation(); r, p, y = t or (0, 0, 0)
            R = Matrix.Rotation(rad(y), 4, "Z") @ Matrix.Rotation(rad(-p), 4, "Y") @ Matrix.Rotation(rad(r), 4, "X")
            mv = Matrix.Translation(V((move[0], 0, move[1]))) if n == "Bone" else Matrix.Identity(4)
            pb.matrix = arm.matrix_world.inverted() @ (mv @ Matrix.Translation(h) @ R @ Matrix.Translation(-h) @ M); bpy.context.view_layer.update()
        for n in order:
            pb = arm.pose.bones[n]; pb.rotation_mode = "QUATERNION"
            pb.keyframe_insert("rotation_quaternion", frame=fr); pb.keyframe_insert("location", frame=fr); pb.keyframe_insert("scale", frame=fr)
    acts[name] = a
NK, HD, SPN, FL, FR, FL2, FR2, RL, RR, RL2, RR2, T1, T2, T3 = "Bone.002", "Bone.003", "Bone.001", "Bone.017", "Bone.014", "Bone.018", "Bone.015", "Bone.008", "Bone.011", "Bone.009", "Bone.012", "Bone.004", "Bone.005", "Bone.006"
E = ("Ear_l", "Ear_r")
def ears(p): return {e: (0, p, 0) for e in E}
clip("Bite", [(1, {}, (0, 0)),
    (5, {"Bone": (0, -5, 0), NK: (0, 16, 0), HD: (0, -6, 0), "Jaw": (0, -8, 0), RL: (0, 10, 0), RR: (0, 10, 0), FL: (0, -8, 0), FR: (0, -8, 0), T1: (0, 14, 0), **ears(26)}, (-0.45, -0.30)),
    (9, {"Bone": (0, 13, 0), NK: (0, -10, 0), HD: (0, 10, 0), "Jaw": (0, -40, 0), FL: (0, 48, 0), FR: (0, 38, 0), FL2: (0, -42, 0), FR2: (0, -34, 0), RL: (0, -26, 0), RR: (0, -22, 0), T1: (0, 24, 0), **ears(32)}, (0.60, 0.40)),
    (12, {"Bone": (0, 3, 0), NK: (0, -24, 0), HD: (8, -4, 8), "Jaw": (0, 3, 0), FL: (0, 22, 0), FR: (0, 14, 0), FL2: (0, -14, 0), FR2: (0, -8, 0), RL: (0, -14, 0), RR: (0, -10, 0), T1: (0, 18, 0), **ears(32)}, (0.70, 0.05)),
    (15, {NK: (0, -16, 0), HD: (-10, 0, -14), "Jaw": (0, 0, 0), **ears(26)}, (0.30, 0)), (18, {NK: (0, -8, 0), HD: (8, 0, 10), **ears(14)}, (0.10, 0)), (24, {}, (0, 0))])
clip("Howl", [(1, {}, (0, 0)), (12, {SPN: (0, 2, 0), NK: (0, 20, 0), HD: (0, 24, 0), "Jaw": (0, -14, 0), T1: (0, -8, 0), **ears(26)}, (0, 0)), (20, {SPN: (0, 3, 0), NK: (0, 27, 0), HD: (0, 34, 0), "Jaw": (0, -24, 0), T1: (0, -10, 0), **ears(32)}, (0, 0)),
    (34, {SPN: (0, 3, 0), NK: (0, 29, 3), HD: (0, 36, 3), "Jaw": (0, -22, 0), T1: (0, -12, 0), **ears(32)}, (0, 0)), (46, {SPN: (0, 3, 0), NK: (0, 27, -3), HD: (0, 34, -3), "Jaw": (0, -26, 0), T1: (0, -10, 0), **ears(32)}, (0, 0)), (60, {}, (0, 0))])
clip("Hurt", [(1, {}, (0, 0)), (4, {"Bone": (6, -3, 0), NK: (0, -10, 16), HD: (10, 8, 12), "Jaw": (0, -20, 0), T1: (0, -22, 0), RL: (0, 6, 0), RR: (0, 6, 0), **ears(34)}, (-0.30, -0.15)), (13, {}, (0, 0))])
clip("Death", [(1, {}, (0, 0)), (5, {"Bone": (-8, -4, 0), NK: (0, 12, -10), HD: (0, 10, 0), "Jaw": (0, -22, 0), **ears(30)}, (-0.2, -0.1)),
    (12, {"Bone": (-48, -2, 0), NK: (0, -16, 6), HD: (0, -8, 0), "Jaw": (0, -12, 0), FL: (0, 20, 0), FR: (0, -14, 0), RL: (0, 10, 0), RR: (0, -12, 0), T1: (0, -18, 0)}, (0, -1.25)),
    (18, {"Bone": (-92, 0, 0), NK: (0, -20, -12), HD: (0, -6, -10), "Jaw": (0, -9, 0), FL: (0, 26, 0), FR: (0, 8, 0), RL: (0, -14, 0), RR: (0, -4, 0), T1: (0, -10, 10)}, (0, -2.62)),
    (21, {"Bone": (-86, 0, 0), NK: (0, -20, -6), HD: (0, -6, -4), "Jaw": (0, -9, 0), FL: (0, 24, 0), FR: (0, 8, 0), RL: (0, -12, 0), RR: (0, -4, 0), T1: (0, -10, 6)}, (0, -2.55)),
    (25, {"Bone": (-90, 0, 0), NK: (0, -20, -14), HD: (0, -6, -12), "Jaw": (0, -10, 0), FL: (0, 25, 0), FR: (0, 8, 0), RL: (0, -13, 0), RR: (0, -4, 0), T1: (0, -10, 14)}, (0, -2.60))])


# --- Bake the body, then place everything on the skeleton ----------------------------------------------

coll = bpy.context.scene.collection
coll.objects.unlink(coat)
made = finish(body, os.path.join(OUT, "wolf"), SIZE, SAMPLES, scale={"eye": 2.0, "hide_body": 0.75, "ear": 1.2, "collar": 1.3, "medal": 1.8, "tooth": 0.8, "nose": 1.6, "jaw": 1.2})
coll.objects.link(coat)
gear = made["body"]
if "Paint" in gear.data.attributes: gear.data.attributes.remove(gear.data.attributes["Paint"])
coat.parent = arm; coat.modifiers.new("arm", "ARMATURE").object = arm
for o in (gear, coat):
    o.matrix_parent_inverse = arm.matrix_world.inverted()
    keep = None
    if o is coat: keep = [V(c.vector) for c in o.data.corner_normals]
    for v in o.data.vertices:
        q = unW0(to_g(v.co)); v.co = V((q.x, q.y + MID, q.z))
    if keep: o.data.normals_split_custom_set([V((n.x * 0 - n.y, n.x, n.z)).normalized() for n in keep])
root = bpy.data.objects.new("Wolf", None); coll.objects.link(root)
arm.parent = root; root.scale = (S, S, S); root.rotation_euler = (0, 0, -math.pi / 2); root.location = (-MID * S, -0.55 * S, 0)
for o in list(bpy.data.objects):
    if o not in (root, arm, gear, coat): bpy.data.objects.remove(o, do_unlink=True)
for a in list(bpy.data.actions):
    key = next((k for k, v in acts.items() if v == a), None)
    if key not in ("Idle", "Walking", "Bite", "Howl", "Hurt", "Death"): bpy.data.actions.remove(a)
    else: a.name = key; a.use_fake_user = True
use(acts["Idle"]); scn.frame_set(1)
def export(path, mats):
    select([root, arm, gear, coat])
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_optimize_animation_size=True,
                              export_materials="EXPORT" if mats else "NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_yup=True, export_image_format="AUTO")
coat.data.materials.clear(); coat.data.materials.append(None)
export(os.path.join(OUT, "wolf.glb"), False)

if SIZE >= 2048:
    home = os.path.join(forge.LIBRARY, "Wolf"); os.makedirs(os.path.join(home, "Textures"), exist_ok=True)
    for n in ("color", "orm", "mask", "normal"): shutil.copy2(os.path.join(OUT, "wolf_%s.png" % n), os.path.join(home, "Textures"))
    tinted, live = gear_materials(home, "wolf", (0.051, 0.171, 0.890))
    # Many programs ignore vertex colours, so here the fur gets an ordinary texture: 64 tiles, each the
    # strand mask in one of the coat's 64 commonest shades.
    C = np.array(cols).reshape(-1, 8, 4)[:, 4:, :3].mean(1); pal = C[rng.choice(len(C), 64, replace=False)]
    for _ in range(12):
        lab = np.argmin(((C[:, None] - pal[None]) ** 2).sum(2), 1)
        pal = np.array([C[lab == k].mean(0) if (lab == k).any() else pal[k] for k in range(64)])
    big = np.zeros((TS * 8, TS * 8, 4), np.float32)
    for k in range(64):
        j, i = divmod(k, 8)
        lin = (img[..., :3] ** 2.2) * pal[k] * np.linspace(1.45, 2.0, TS)[:, None, None]
        tile = np.concatenate([np.clip(lin, 0, 1) ** (1 / 2.2), img[..., 3:]], 2); tile[:2] = tile[2]; tile[-3:, :, 3] = 0; tile[:, :2, 3] = 0; tile[:, -2:, 3] = 0
        big[j * TS:(j + 1) * TS, i * TS:(i + 1) * TS] = tile
    fi = bpy.data.images.new("fur", TS * 8, TS * 8, alpha=True); fi.alpha_mode = "STRAIGHT"; fi.pixels.foreach_set(big.ravel())
    fi.filepath_raw = os.path.join(home, "Textures", "wolf_fur.png"); fi.file_format = "PNG"; fi.save()
    for l in coat.data.loops:
        j, i = divmod(int(lab[l.vertex_index // 8]), 8); u0, v0 = uvs[l.vertex_index]
        coat.data.uv_layers[0].data[l.index].uv = ((i + 0.01 + 0.98 * u0) / 8, (j + 0.01 + 0.97 * v0) / 8)
    coat.data.color_attributes.remove(coat.data.color_attributes[0])
    fur = bpy.data.materials.new("Coat"); fur.use_nodes = True; t = fur.node_tree; bs = next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED")
    tx = t.nodes.new("ShaderNodeTexImage"); tx.image = bpy.data.images.load(os.path.join(home, "Textures", "wolf_fur.png")); t.links.new(tx.outputs[0], bs.inputs["Base Color"])
    cut = t.nodes.new("ShaderNodeMath"); cut.operation = "GREATER_THAN"; cut.inputs[1].default_value = 0.4; t.links.new(tx.outputs[1], cut.inputs[0]); t.links.new(cut.outputs[0], bs.inputs["Alpha"])
    bs.inputs["Roughness"].default_value = 0.9; fur.use_backface_culling = False
    gear.data.materials.clear(); gear.data.materials.append(tinted); coat.data.materials.clear(); coat.data.materials.append(fur)
    gear.name, coat.name = "Body", "Coat"
    export(os.path.join(home, "Wolf.glb"), True)
    gear.data.materials[0] = live
    clean_and_save(os.path.join(home, "Wolf.blend"))
    open(os.path.join(home, "README.txt"), "w").write("""Wolf
====
Wolf.glb      Rigged and animated, textures included: Idle, Walking, Bite, Howl, Hurt, Death.
Wolf.blend    The same, editable. Change the team colour in the "Team colour" node of the Gear material.
Textures/     wolf_color / _mask / _orm / _normal cover the body, face and collar: final colour = color * team * 1.9 where
              the mask is white. wolf_fur is the coat, with transparency.

Size: about 1.65 m from nose to tail, one unit = one metre, facing +Z in glTF. It has its own skeleton, so the
clips in ../Animations don't fit it.

Body, fur, collar and the Bite, Howl, Hurt and Death clips made for Crown's Standard.
Skeleton and the Idle and Walking clips by Quaternius (Animal Pack Vol.2), CC0. quaternius.com
""")
    print("shelved in", home)
