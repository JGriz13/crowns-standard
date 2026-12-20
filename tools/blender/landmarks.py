"""Builds the battlefield's landmarks: low walls, bridges, standing stones, an altar and a ruined tower.
  blender --background --python tools/blender/landmarks.py            (full quality)
  blender --background --python tools/blender/landmarks.py -- 512 4   (quick draft: texture size, samples)
Writes assets/models/landmarks/landmarks.glb and its textures. Full-quality runs also save the pieces in the
model library; "-- library" does only that, from the files already built. One tile is one metre; every piece
stands on y = 0 with its tile centred on the origin. Stone is baked grey, and the game tints it per land.
"""
import sys, os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from forge import *
import forge

ROOT = os.path.dirname(os.path.dirname(HERE))
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SIZE = int(args[0]) if args and args[0].isdigit() else 2048
SAMPLES = int(args[1]) if len(args) > 1 and args[1].isdigit() else 48
random.seed(4)
OUT = os.path.join(ROOT, "assets/models/landmarks")
SETS = [("Wall_Pier", ["wall_pier"]), ("Wall_Arm", ["wall_arm0"]), ("Wall_Arm_Low", ["wall_arm1"]), ("Wall_Arm_Fallen", ["wall_arm2"]),
        ("Stone_Bridge", ["bridge_deck"]), ("Stone_Bridge_Parapet", ["bridge_rail"]), ("Timber_Bridge", ["plank_deck"]), ("Timber_Bridge_Rail", ["plank_rail"]),
        ("Standing_Stone_1", ["menhir0", "runes0"]), ("Standing_Stone_2", ["menhir1", "runes1"]), ("Standing_Stone_3", ["menhir2", "runes2"]),
        ("Altar", ["altar", "altar_runes"]), ("Watchtower", ["tower"])]
README = """Landmarks
=========
Stonework for a battlefield: walls, bridges, standing stones, an altar and a ruined watchtower.

Landmarks.glb   Every piece, laid out in rows so you can see them all. Drag into Godot, Unity, Unreal or Blender.
Landmarks.blend The same, editable. Recolour all the stone at once in the "Stone colour" node of its material.
Items/          Each piece on its own, ready to place. One unit is one metre and pieces are made for a grid of
                1 m tiles: each stands on the ground (y = 0) centred on its tile.
Textures/       landmarks_color (stone is grey), _mask (white where the stone colour applies), _orm (ambient
                occlusion, roughness, metallic) and _normal (OpenGL style). _team_example has a weathered grey-brown tint applied.

How the pieces fit:
  Wall_Pier       goes in the middle of a wall tile. Add a Wall_Arm for each neighbour the wall continues to;
                  an arm runs from the middle of the tile to its edge along +X, so turn it to face each neighbour.
                  Wall_Arm_Fallen is a broken end. A Wall_Arm_Low has a slightly lower coping.
  Stone_Bridge    one tile of road and arch, crossing along X. Its top is level with the banks; the arch drops
                  about 1 m to the water. Add a Parapet along each outer edge (the piece sits on the +Z side;
                  turn it 180 degrees for the other). Timber_Bridge and its Rail work the same way.
  Standing_Stone  about 1.3 to 1.6 m tall, with carved runes that glow.
  Altar           flat flagstones you can stand on, with a ring of glowing runes.
  Watchtower      fills a 2 x 2 tile square, centred on the corner where the four tiles meet.

Made for Crown's Standard by tools/blender/landmarks.py. Free to reuse.
"""
LIBRARY_ONLY = args[:1] == ["library"]
if LIBRARY_ONLY:
    shelve_set(os.path.join(OUT, "landmarks"), "Landmarks", SETS, (0.36, 0.34, 0.30), (0.35, 0.95, 0.55), README)
    sys.exit(0)
rnd = random.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)
class Rig: pass
body = Rig(); body.arm = bpy.data.objects.new("landmarks", None); bpy.context.scene.collection.objects.link(body.arm)


def stone(name, at, size, group, turn=None, kind="stone", rough=0.10, bevel=0.016):
    """A hand-cut block: every corner knocked a little out of true."""
    h = V(size) / 2; k = min(size) * rough
    vs = []
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                p = V((x * h.x + rnd(-k, k), y * h.y + rnd(-k, k), z * h.z + rnd(-k, k))); vs.append(V(at) + (turn @ p if turn else p))
    part(name, vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], kind, bevel=bevel, segs=2, group=group, smooth_angle=50, solid=True)

def rubble(name, n, group, reach, small=0.04, big=0.10, avoid=0.0):
    for _ in range(n):
        a = rnd(0, math.tau); r = rnd(avoid, reach); s = rnd(small, big)
        stone(name, (math.cos(a) * r, s * 0.3, math.sin(a) * r), (s * rnd(0.9, 1.5), s * rnd(0.6, 1.0), s * rnd(0.8, 1.3)), group, Matrix.Rotation(rnd(0, 6.3), 3, "Y") @ Matrix.Rotation(rnd(-0.4, 0.4), 3, "X"), rough=0.2, bevel=0.010)


# --- Low wall: a pier for the middle of a tile and an arm reaching to one edge -----------------------

for y, s in ((0.07, 0.36), (0.21, 0.33), (0.345, 0.32)):
    stone("pier", (0, y, 0), (s, 0.145, s), "wall_pier", Matrix.Rotation(rnd(-0.06, 0.06), 3, "Y"))
stone("pier_cap", (0, 0.455, 0), (0.39, 0.085, 0.39), "wall_pier", Matrix.Rotation(rnd(-0.05, 0.05), 3, "Y"), bevel=0.024)
for v in range(3):          # three versions of the arm, the last one half fallen
    g = "wall_arm%d" % v
    for row in range(3):
        x = 0.14 - 0.05 * (row % 2); y = 0.065 + row * 0.130
        while x < 0.50:
            w = min(rnd(0.15, 0.24), 0.505 - x)
            if w < 0.07: break
            if not (v == 2 and (row == 2 or (row == 1 and x > 0.28))):
                for z, d in ((0.0, 0.235),) if row % 2 else ((-0.062, 0.12), (0.062, 0.12)):
                    stone("arm", (x + w / 2, y, z + rnd(-0.008, 0.008)), (w - 0.008, 0.124, d), g, Matrix.Rotation(rnd(-0.05, 0.05), 3, "Y"))
            x += w
    if v < 2:
        x = 0.12
        while x < 0.49:
            w = min(rnd(0.10, 0.16), 0.50 - x)
            if w < 0.05: break
            stone("cope", (x + w / 2, 0.435 + rnd(-0.008, 0.012), 0), (w - 0.006, rnd(0.075, 0.105), 0.27), g, Matrix.Rotation(rnd(-0.12, 0.12), 3, "Z"), bevel=0.022)
            x += w
    else:
        for i in range(5):
            s = rnd(0.07, 0.13); stone("fallen", (rnd(0.2, 0.46), s * 0.35, random.choice((-1, 1)) * rnd(0.17, 0.30)), (s * 1.3, s * 0.8, s), g, Matrix.Rotation(rnd(0, 6), 3, "Y") @ Matrix.Rotation(rnd(-0.5, 0.5), 3, "Z"))


# --- Stone bridge: one tile of arch and roadway, crossing along x; parapet for its z = +0.5 side ---------

N = 9
for i in range(N):           # the arch ring
    a0, a1 = math.pi * i / N, math.pi * (i + 1) / N; am = (a0 + a1) / 2; R = 0.40
    for z in (-0.33, 0.0, 0.33):
        stone("arch", (math.cos(am) * (R + 0.055), -0.64 + math.sin(am) * (R + 0.055), z), (0.115, 2 * R * math.sin(math.pi / N / 2) * 1.22, 0.325), "bridge_deck", Matrix.Rotation(am, 3, "Z"), bevel=0.012)
for s in (-1, 1):            # piers and the fill over the haunches
    for y, w in ((-0.95, 0.20), (-0.76, 0.17), (-0.58, 0.14), (-0.42, 0.16), (-0.28, 0.24)):
        for z in (-0.25, 0.25):
            stone("bpier", (s * (0.5 - w / 2), y, z), (w, 0.18, 0.49), "bridge_deck", bevel=0.012)
x = -0.5
while x < 0.49:              # cobbled roadway, a touch proud of the banks
    w = min(rnd(0.14, 0.21), 0.5 - x); z = -0.5
    while z < 0.49:
        d = min(rnd(0.16, 0.27), 0.5 - z)
        if d > 0.04 and w > 0.04: stone("cobble", (x + w / 2, -0.050 + rnd(-0.005, 0.008), z + d / 2), (w - 0.008, 0.13, d - 0.008), "bridge_deck", bevel=0.020)
        z += d
    x += w
for i in range(4):
    x = -0.375 + i * 0.25
    stone("parapet", (x, 0.075, 0.435), (0.243, 0.17, 0.13), "bridge_rail", bevel=0.014)
    stone("parapet", (x + 0.125 * (1 if i < 3 else 0) - (0.0 if i < 3 else 0.0), 0.215, 0.435), (0.243 if i < 3 else 0.12, 0.115, 0.12), "bridge_rail", bevel=0.014)
    stone("coping", (x, 0.305, 0.435), (0.246, 0.075, 0.165), "bridge_rail", bevel=0.020)

# Timber bridge for the marsh, in the same two parts.
for z in (-0.30, 0.30):
    cord("beam", [V((x, -0.145, z + 0.01 * math.sin(x * 9))) for x in (-0.5, -0.2, 0.2, 0.5)], 0.058, "wood", group="plank_deck", sides=8)
for i in range(8):
    stone("plank", (-0.4375 + i * 0.125 + rnd(-0.004, 0.004), -0.048 + rnd(-0.006, 0.006), rnd(-0.015, 0.015)), (0.112, 0.045, rnd(0.97, 1.03)), "plank_deck", Matrix.Rotation(rnd(-0.03, 0.03), 3, "Y"), kind="wood", rough=0.06, bevel=0.006)
for s in (-1, 1):
    cord("pile", [V((s * 0.38, y, z)) for y, z in ((-1.0, -0.38), (-0.5, -0.36), (-0.1, -0.35))], 0.055, "wood", group="plank_deck", sides=8)
    cord("pile", [V((s * 0.38, y, z)) for y, z in ((-1.0, 0.38), (-0.5, 0.36), (-0.1, 0.35))], 0.055, "wood", group="plank_deck", sides=8)
for x in (-0.36, 0.36):
    cord("post", [V((x, -0.20, 0.45)), V((x + 0.008, 0.12, 0.455)), V((x, 0.44, 0.45))], lambda t: 0.038 - 0.008 * t, "wood", group="plank_rail", sides=8)
    cord("lash", [V((x + math.sin(t) * 0.040, 0.355 + 0.012 * math.sin(t * 2), 0.452 + math.cos(t) * 0.040)) for t in [math.tau * i / 12 for i in range(12)]], 0.011, "lining", loop=True, group="plank_rail", sides=5)
sagged = lambda x: 0.355 - 0.055 * (1 - (abs(abs(x) - 0.0) / 0.36) ** 2) if abs(x) < 0.36 else 0.355 - 0.055 * (1 - ((0.64 - abs(x)) / 0.28 - 0.0) ** 2) * 0.35
cord("rope", [V((x, sagged(x), 0.452)) for x in [lerp(-0.5, 0.5, i / 16) for i in range(17)]], 0.014, "lining", group="plank_rail", sides=6)


# --- Standing stones, with runes as a separate glowing piece -------------------------------------------

def menhir(k, height, wide, deep, lean):
    ph = rnd(0, 9)
    def f(u, v):
        a = u * math.tau; c, s = math.cos(a), math.sin(a); q = lambda t: math.copysign(abs(t) ** 0.55, t)
        taper = (1.0 - 0.34 * v ** 1.6) * (math.sqrt(max(0.0, 1 - ((v - 0.88) / 0.12) ** 2)) if v > 0.88 else 1.0)
        r = 1 + 0.07 * math.sin(a * 3 + ph + v * 5) + 0.05 * math.sin(a * 5 - v * 9 + ph) + 0.03 * math.sin(v * 23 + a * 2)
        return V((q(s) * wide * taper * r + lean * v * v, -0.08 + v * height + 0.10 * v * math.sin(a + ph) * (v > 0.5), q(c) * deep * taper * r))
    surface("menhir", f, 28, 26, "stone", closed=True, out=lambda p: V((p.x - lean * 0.5, 0, p.z)), group="menhir%d" % k, smooth_angle=70)
    face = lambda x, y: next((0.5 * (f(0, v).z + f(0, v).z) for v in [(y + 0.08) / height]), 0)
    marks = [[(-0.05, 0.0), (0.0, 0.07), (0.05, 0.0)], [(0, -0.05), (0, 0.06), (0.045, 0.02)], [(-0.04, 0.05), (0.04, 0.0), (-0.04, -0.05)], [(-0.045, -0.04), (0.045, 0.05), (0.045, -0.04), (-0.045, 0.05)], [(0, 0.05), (0.045, 0), (0, -0.05), (-0.045, 0), (0, 0.05)]]
    random.shuffle(marks)
    for i in range(4):
        y = height * (0.34 + 0.145 * i); cx = lean * (y / height) ** 2
        for sg in (1, -1):
            pts = [V((cx + mx * 1.25, y + my * 1.1, 0)) for mx, my in marks[i]]
            fine = [pts[0].lerp(pts[0], 0)] if len(pts) < 2 else [a.lerp(b, t / 4) for a, b in zip(pts, pts[1:]) for t in range(4)] + [pts[-1]]
            hit = []
            for p in fine:
                v = clamp((p.y + 0.08) / height); best = max((f(u / 60 if sg > 0 else 0.5 + u / 60, v) for u in range(-14, 15)), key=lambda q: -abs(q.x - p.x))
                hit.append(V((p.x, p.y, best.z + 0.002 * sg)))
            cord("rune", hit, 0.0085, "gem", group="runes%d" % k, sides=5, flat=0.6, out=lambda p: V((0, 0, 1)))
    for _ in range(5):
        a = rnd(0, 6.3); s = rnd(0.06, 0.13); stone("foot", (math.sin(a) * (wide + 0.06), s * 0.25, math.cos(a) * (deep + 0.07)), (s * 1.3, s * 0.8, s), "menhir%d" % k, Matrix.Rotation(rnd(0, 6), 3, "Y"), rough=0.2)
menhir(0, 1.62, 0.235, 0.150, 0.05); menhir(1, 1.30, 0.255, 0.165, -0.06); menhir(2, 1.46, 0.205, 0.170, 0.02)

# The flat altar in the middle of a circle: flagstones you can stand on.
for ring_, (r0, r1, n) in enumerate(((0.0, 0.20, 1), (0.21, 0.36, 7), (0.37, 0.50, 11))):
    for i in range(n):
        a0, a1 = math.tau * i / n + 0.03 / max(r1, 0.1), math.tau * (i + 1) / n - 0.0
        if n == 1: a0, a1 = 0, math.tau
        steps = 14 if n == 1 else 5
        top = [(math.cos(lerp(a0, a1, t / steps)) * (r1 - 0.006), math.sin(lerp(a0, a1, t / steps)) * (r1 - 0.006)) for t in range(steps + (0 if n == 1 else 1))]
        if n > 1: top += [(math.cos(lerp(a1, a0, t / steps)) * r0, math.sin(lerp(a1, a0, t / steps)) * r0) for t in range(steps + 1)]
        hgt = 0.045 + rnd(-0.008, 0.008); m = len(top)
        part("flag", [V((x, 0.0, z)) for x, z in top] + [V((x, hgt, z)) for x, z in top], [tuple(range(m))[::-1], tuple(range(m, 2 * m))] + [(j, (j + 1) % m, m + (j + 1) % m, m + j) for j in range(m)], "stone", bevel=0.012, group="altar", smooth_angle=50, solid=True)
for k in range(8):
    a = math.tau * k / 8; d = V((math.cos(a), 0, math.sin(a))); s = V((-d.z, 0, d.x)); up = V((0, 0.053, 0))
    cord("aruse", [d * 0.24 + up, d * 0.31 + up + s * 0.025, d * 0.335 + up, d * 0.31 + up - s * 0.025], 0.0075, "gem", loop=True, group="altar_runes", sides=5, flat=0.5, out=lambda p: V((0, 1, 0)))
cord("aring", [V((math.cos(t) * 0.155, 0.053, math.sin(t) * 0.155)) for t in [math.tau * i / 30 for i in range(30)]], 0.0075, "gem", loop=True, group="altar_runes", sides=5, flat=0.5, out=lambda p: V((0, 1, 0)))


# --- Ruined watchtower: fills two tiles by two, broken open on one side --------------------------------------

TR = 0.86
def crest(a): return 1.15 + 0.62 * math.cos(a - 2.3) + 0.16 * math.sin(a * 5) + 0.10 * math.sin(a * 11 + 1)      # height of the broken wall
row = 0; y = 0.0
while y < 2.0:
    hgt = 0.165 if row else 0.20; n = 19; r = TR + (0.05 if row == 0 else 0)
    for i in range(n):
        a = math.tau * (i + 0.5 * (row % 2)) / n
        if y + hgt * 0.6 > crest(a): continue
        if 1 <= row <= 5 and abs(((a - 5.35 + math.pi) % math.tau) - math.pi) < 0.28: continue              # doorway
        if 5 <= row <= 7 and abs(((a - 2.6 + math.pi) % math.tau) - math.pi) < 0.12: continue               # arrow slit
        w = math.tau * r / n
        stone("tower", (math.cos(a) * r, y + hgt / 2, math.sin(a) * r), (0.215, hgt - 0.008, w * rnd(0.955, 0.985)), "tower", Matrix.Rotation(-a, 3, "Y"), rough=0.07, bevel=0.016)
    y += hgt; row += 1
stone("lintel", (math.cos(5.35) * TR, 1.10, math.sin(5.35) * TR), (0.27, 0.14, 0.66), "tower", Matrix.Rotation(-5.35, 3, "Y"), rough=0.06)
for i in range(16):          # flagged floor
    a = i * 2.4; r = 0.16 * math.sqrt(i); stone("floor", (math.cos(a) * r, 0.02, math.sin(a) * r), (rnd(0.22, 0.30), 0.06, rnd(0.20, 0.27)), "tower", Matrix.Rotation(a, 3, "Y"), rough=0.12)
for i in range(7):           # stair stubs winding up the inside
    a = 1.2 + i * 0.30; stone("step", (math.cos(a) * 0.60, 0.16 + i * 0.165, math.sin(a) * 0.60), (0.32, 0.075, 0.20), "tower", Matrix.Rotation(-a, 3, "Y"), rough=0.06)
for a, y0 in ((2.0, 0.98), (2.75, 1.02)):   # charred floor beams
    p = V((math.cos(a) * 0.80, y0, math.sin(a) * 0.80)); q = p + V((-math.cos(a + 0.15) * rnd(0.6, 0.95), rnd(-0.16, 0.05), -math.sin(a + 0.15) * 0.8))
    cord("joist", [p, p.lerp(q, 0.5), q], lambda t: 0.055 - 0.022 * t, "wood", group="tower", sides=7)
for _ in range(26):
    a = rnd(4.2, 6.6) if random.random() < 0.7 else rnd(0, 6.3); r = rnd(0.62, 1.04); s = rnd(0.07, 0.17)
    stone("debris", (math.cos(a) * r, s * 0.32, math.sin(a) * r), (s * 1.4, s * 0.8, s), "tower", Matrix.Rotation(rnd(0, 6), 3, "Y") @ Matrix.Rotation(rnd(-0.5, 0.5), 3, "X"), rough=0.18)


os.makedirs(OUT, exist_ok=True)
finish(body, os.path.join(OUT, "landmarks"), SIZE, SAMPLES, scale={"rune": 0.3, "arune": 0.3, "aring": 0.3, "tower": 0.9, "bpier": 0.6, "arch": 0.7, "menhir": 1.2})
if SIZE >= 2048:
    shelve_set(os.path.join(OUT, "landmarks"), "Landmarks", SETS, (0.36, 0.34, 0.30), (0.35, 0.95, 0.55), README)
