"""Paints the Commanders' portraits: a posed bust of each, dressed with gear built here.
  blender --background --python tools/blender/commanders.py -- barbarian          (one, full quality)
  blender --background --python tools/blender/commanders.py -- all 32             (all, quick draft: samples)
Writes assets/ui/commanders/<name>.png.
"""
import sys, os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from forge import *
import forge
from portrait import *

ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "ui", "commanders")
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
WHICH = args[0] if args else "all"
SAMPLES = int(args[1]) if len(args) > 1 else 160
os.makedirs(OUT, exist_ok=True)


def neck_w(p):
    k = smooth(1.47, 1.58, p.y)
    return {"spine_03": 1 - k, "Head": k}


def shoulder_w(p):
    k = clamp((abs(p.x) - 0.11) / 0.13) * 0.7
    return {"spine_03": 1 - k, ("upperarm_l" if p.x > 0 else "upperarm_r"): k}


def mantle(name, kind, y0, y1, r0, r1, shag=0.0, seed=1, depth=0.84, back=0.0, **kw):
    """A cape-collar over the shoulders, from the neck (y0, r0) out and down (y1, r1)."""
    rnd = random.Random(seed)
    tuft = [rnd.random() for _ in range(64)]
    def f(u, v):
        a = u * math.tau
        x, z = math.sin(a), math.cos(a)
        k = int(u * 63)
        r = lerp(r0, r1, v ** 0.7) + shag * v * (0.6 * tuft[k] + 0.4 * math.sin(a * 23)) + 0.006 * pleat(a * 7) * v
        y = lerp(y0, y1, 0.35 * v + 0.65 * v * v) + 0.03 * abs(x) * v - shag * 1.6 * v * tuft[(k * 7) % 64] * v
        return V((x * r, y, z * r * depth - 0.03 - back * max(0, -z) * v))
    return surface(name, f, 128, 14, kind, closed=True, out=lambda p: V((p.x, 0.25, p.z + 0.03)), thick=0.006, weights=shoulder_w, smooth_angle=80, **kw)


def torso_wrap(name, kind, y0, y1, off=0.008, a0=0, a1=360, closed=True, limit=0.21, kind_at=None, **kw):
    """Cloth or leather fitted round the chest between two heights."""
    return fitted(name, lambda v, a: V((0, lerp(y0, y1, v), -0.015)), around_y, a0, a1, 56, 16, lambda v, a: off, body.inside, kind,
                  closed=closed, limit=lambda v, a: limit / max(abs(math.sin(rad(a))), 0.25), blur=4, weights=chest, smooth_angle=70, **kw)


def top_at(x, z, start=1.58):
    """Height of the body's top surface (shoulders) at x, z."""
    h = body.skin.ray_cast(to_b(V((x, start, z))), to_b(V((0, -1, 0))), 0.5)
    return start - h[3] if h[0] else 1.40


def hug(a, y, gap, cap, side_limit=0.19, xcap=0.135):
    """A point on the body surface round the torso at angle a, height y; above `cap` it climbs over the shoulder top."""
    c = V((0, min(y, cap), -0.015)); d = around_y(a)
    r = min(body.inside(c, d), side_limit / max(abs(math.sin(rad(a))), 0.2))
    p = c + d * (r + gap)
    if y > cap:
        p.x = math.copysign(min(abs(p.x), xcap), p.x)
        p.y = max(p.y, top_at(p.x, p.z) + gap)
    return p


def strap(name, kind, y_mid, rise, width=0.024, lift=0.004, cap=1.38, **kw):
    """A band crossing the body diagonally, over the left shoulder."""
    pts = []
    for i in range(73):
        a = i * 5.0
        pts.append(hug(a, y_mid + rise * math.sin(rad(a)), 0.012 + lift, cap))
    return cord(name, pts, width / 2, kind, loop=True, sides=8, flat=0.35, out=lambda p: V((p.x, 0, p.z + 0.015)), weights=chest, **kw)


def sleeve(name, kind, x0, x1, off=0.008, y=1.456, z=-0.068, **kw):
    return fitted(name, lambda v, a: V((lerp(x0, x1, v), y, z)), around_x, 0, 360, 28, 10, lambda v, a: off, body.inside, kind,
                  closed=True, blur=3, weights=arm, mirror=True, smooth_angle=70, **kw)


# --- The classes --------------------------------------------------------------------------------

def barbarian():
    global body
    body = Body(HEROES, "Superhero_Male_FullBody", "Male_Ranger", ["Legs", "Arms", "Boots"])
    # Shaggy wolf-fur mantle.
    mantle("pelt", "fur", 1.555, 1.39, 0.085, 0.25, shag=0.07, seed=3)
    mantle("pelt_under", "brown", 1.545, 1.41, 0.090, 0.23, shag=0.05, seed=9)
    # Leather harness across the bare chest, with a bone buckle.
    strap("harness", "leather", 1.27, 0.22, width=0.034)
    lathe("harness_boss", V((0.072, 1.335, 0.135)), V((0.2, 0.15, 1)), [(0.024, 0), (0.022, 0.008), (0.012, 0.014), (0, 0.016)], "bone", weights=chest)
    torso_wrap("belt", "leather", 1.00, 1.07, off=0.012)
    # Iron cap with ram-like horns.
    hc = V((0, 1.738, -0.008))
    lathe("helm", hc - V((0, 0.012, 0)), V((0, 1, 0)), [(0.112, 0), (0.112, 0.025), (0.105, 0.05), (0.088, 0.076), (0.062, 0.096), (0.031, 0.107), (0, 0.110)], "steel", sides=36, squash=(1.0, 1.13), weights=HEAD)
    lathe("helm_band", hc - V((0, 0.006, 0)), V((0, 1, 0)), [(0.116, 0), (0.118, 0.012), (0.116, 0.024)], "dark", sides=36, squash=(1.0, 1.13), weights=HEAD)
    for i in range(9):
        a = rad(-60 + i * 15)
        rivet("helm_rivet", hc + V((math.sin(a) * 0.118, 0.006, math.cos(a) * 0.133)), V((math.sin(a), 0, math.cos(a))), r=0.006, kind="steel", weights=HEAD)
    horn = []
    for i in range(25):
        t = i / 24
        horn.append(hc + V((0.098 + 0.15 * t, 0.035 + 0.02 * t + 0.13 * t ** 2.2, 0.01 + 0.05 * t - 0.03 * t ** 3)))
    cord("horn", horn, lambda t: lerp(0.032, 0.003, t ** 0.9), "bone", sides=14, mirror=True, weights=HEAD)
    for k in range(4):
        t = 0.08 + 0.09 * k
        lathe("horn_ring", horn[int(t * 24)], horn[int(t * 24) + 1] - horn[int(t * 24)], [(0.0325 - 0.04 * t, -0.004), (0.035 - 0.04 * t, 0), (0.0325 - 0.04 * t, 0.004)], "dark", sides=14, mirror=True, weights=HEAD)
    # A great axe slung across the back.
    top, bot = V((0.34, 1.80, -0.17)), V((-0.22, 0.98, -0.17))
    cord("axe_haft", [bot.lerp(top, i / 10) for i in range(11)], 0.018, "wood", sides=10, weights={"spine_03": 1.0})
    d = (top - bot).normalized()
    s = d.cross(V((0, 0, 1))).normalized()
    def blade(u, v):
        y = lerp(-0.10, 0.10, u)
        reach = 0.03 + 0.11 * (1 - (y / 0.10) ** 2) ** 0.5 + 0.03 * abs(y) / 0.10
        return top - d * 0.10 + d * y - s * (0.02 + reach * v) + V((0, 0, 0.004 * (1 - v)))
    surface("axe_blade", blade, 18, 6, "steel", thick=0.012, out=lambda p: V((0, 0, 1)), weights={"spine_03": 1.0}, bevel=0.002)
    lathe("axe_cap", top - d * 0.02, d, [(0.022, 0), (0.024, 0.03), (0.0, 0.045)], "dark", weights={"spine_03": 1.0})
    for k in range(6):
        p = bot.lerp(top, 0.25 + k * 0.025)
        lathe("axe_wrap", p, d, [(0.0205, 0), (0.0205, 0.018)], "leather", sides=10, weights={"spine_03": 1.0})
    return dict(sex="Male", tone="Light", hair=[("Hair_Long", "auburn"), ("Hair_Beard", "auburn")], tweak={"neck_01": (-12, 0, 0)},
                tint=(0.75, 0.16, 0.10), backdrop=(0.40, 0.11, 0.06), pose="Idle_Loop", frame=20, turn=24)


def bard():
    global body
    body = Body(HEROES, "Superhero_Female_FullBody", "Female_Ranger", ["Legs", "Arms", "Boots"])
    # A slashed doublet in the class colour, gold-trimmed, with a lace ruff.
    torso_wrap("doublet", "cloth", 0.98, 1.44, off=0.014, rims=0.006, rim_kind="gold")
    for i in range(6):
        y = 1.04 + i * 0.065
        c = V((0, y, -0.015))
        rivet("button", c + V((0, 0, 1)) * (body.inside(c, V((0, 0, 1))) + 0.02), V((0, 0, 1)), r=0.009, weights=chest)
    strap("baldric", "leather", 1.20, 0.17, width=0.05, cap=1.34)
    def ruff(u, v):
        a = u * math.tau
        r = lerp(0.070, 0.112, v) + 0.006 * v * math.sin(a * 30)
        return V((math.sin(a) * r, 1.452 + 0.030 * v + 0.006 * v * math.cos(a * 30), math.cos(a) * r * 0.92 - 0.035))
    surface("ruff", ruff, 176, 5, "lining", closed=True, out=lambda p: V((p.x, 1.0, p.z + 0.03)), thick=0.004, weights=neck_w, smooth_angle=85)
    sleeve("sleeve", "cloth", 0.13, 0.33, off=0.030, y=1.418, z=-0.056, rims=0.006, rim_kind="gold")
    # Cape over one shoulder.
    # Feathered cap, cocked to one side.
    hc = V((0.015, 1.735, -0.012))
    ax = V((-0.22, 1, 0.08)).normalized()
    lathe("cap", hc, ax, [(0.106, 0), (0.114, 0.012), (0.142, 0.032), (0.146, 0.050), (0.120, 0.066), (0.06, 0.076), (0, 0.078)], "cloth", sides=40, squash=(1.0, 1.08), weights=HEAD)
    lathe("cap_band", hc, ax, [(0.108, -0.002), (0.112, 0.008), (0.110, 0.018)], "gold", sides=40, squash=(1.0, 1.08), weights=HEAD)
    root = hc + V((-0.11, 0.05, -0.02))
    def plume(u, v):
        t = u
        spine = root + V((-0.08 * t - 0.05 * t * t, 0.10 * t + 0.06 * math.sin(t * 2.4), -0.18 * t))
        w = 0.030 * math.sin(math.pi * min(1, t * 1.15)) ** 0.6
        return spine + V((0.3, 0.2, 0.0)).normalized() * 0.0 + V((0, 1, 0)).cross(V((0, 0, 1))) * 0 + V((0.0, 0.0, 0.0)) + V((w * (v - 0.5) * 2 * 0.4, w * (v - 0.5) * 2, 0))
    surface("plume", plume, 30, 7, "white", thick=0.003, out=lambda p: V((-1, 0.3, 0)), weights=HEAD, smooth_angle=80)
    cord("plume_quill", [plume(i / 20, 0.5) for i in range(21)], lambda t: lerp(0.003, 0.001, t), "gilt", sides=5, weights=HEAD)
    lathe("cap_gem", hc + V((-0.112, 0.03, 0.01)), V((-1, 0.1, 0.1)), [(0.016, 0), (0.014, 0.006), (0, 0.009)], "gem", weights=HEAD)
    return dict(sex="Female", tone="Light", hair=[("Hair_Long", "brown")], tweak={"neck_01": (-10, 0, 6)},
                tint=(0.05, 0.30, 0.30), backdrop=(0.06, 0.24, 0.24), frame=30, turn=-22, glow=[("cap_gem", (0.2, 0.9, 0.8), 3.0)])


# Hood from the Rogue: sections (z, half width, top) running back from the face.
SEC = [(0.094, 0.084, 1.772), (0.062, 0.103, 1.808), (0.010, 0.116, 1.822), (-0.045, 0.120, 1.820), (-0.100, 0.113, 1.798), (-0.148, 0.092, 1.750), (-0.185, 0.058, 1.672), (-0.215, 0.020, 1.575), (-0.232, 0.002, 1.540)]
def hood(u, v, grow=1.0):
    t = v * (len(SEC) - 1); i = min(len(SEC) - 2, int(t)); t -= i
    z, w, top = (lerp(SEC[i][k], SEC[i + 1][k], t) for k in range(3))
    th = lerp(-152, 152, u); c, s = math.cos(rad(th)), math.sin(rad(th))
    mid = lerp(1.645, 1.545, smooth(0.45, 1.0, v))
    low = lerp(1.455, 1.500, smooth(0.5, 1.0, v))
    y = mid + (top - mid) * max(0, c) ** 0.80 if c > 0 else mid + (mid - low) * c / abs(math.cos(rad(152)))
    peak = 0.060 * max(0, c) ** 2 * (1 - v) ** 3 - 0.022 * max(0, -c) * (1 - v) ** 2 + 0.05 * max(0, c) ** 4 * smooth(0.5, 1.0, v)
    crease = 0.0045 * math.sin(v * 24 + abs(s) * 4) * smooth(0.05, 0.3, v) * (1 - v) + 0.004 * math.sin(th * 0.09 + v * 9) * v
    return V((s * (w * grow + crease + 0.010 * max(0, -c) * (1 - v)), y + crease * max(0, c) + (grow - 1) * 0.1 * max(0, c), z * grow + peak + 0.025))


def warlock():
    global body
    body = Body(HEROES, "Superhero_Female_FullBody", "Female_Ranger", ["Legs", "Arms", "Boots"])
    surface("hood", lambda u, v: hood(u, v, 1.12), 41, 33, "night", out=lambda p: p - V((0, 1.63, -0.04)), thick=0.008, weights=neck_w, smooth_angle=80,
            kind_at=lambda u, v: "cloth" if v < 0.05 else "night")
    cord("hood_edge", [hood(i / 40, 0.0, 1.12) for i in range(41)], 0.006, "gold", out=lambda p: V((0, 0, 1)), weights=neck_w)
    torso_wrap("robe", "robe", 0.98, 1.45, off=0.016, rims=0.006, rim_kind="gold")
    sleeve("sleeve", "robe", 0.13, 0.40, off=0.022, y=1.418, z=-0.056)
    mantle("mantle", "night", 1.50, 1.30, 0.085, 0.25, shag=0.0, seed=2)
    # Pointed shoulder guards of blackened steel.
    for k in range(3):
        a0 = 1.42 + 0.0 * k
        lathe("spike", V((0.17 + 0.03 * k, 1.47 - 0.01 * k, -0.06 + 0.035 * (k - 1))), V((0.35, 1, 0)), [(0.022, 0), (0.016, 0.03), (0.0, 0.085 - 0.015 * abs(k - 1))], "dark", sides=10, mirror=True, weights=shoulder_w)
    # Pact amulet on a chain, and a floating eldritch flame.
    chain = []
    for i in range(49):
        a = i * 7.5
        cz = math.cos(rad(a))
        y = 1.50 - 0.18 * max(0, cz) ** 2.2
        chain.append(hug(a, y, 0.014, 1.36, side_limit=0.10))
    cord("chain", chain, 0.0035, "gold", loop=True, sides=5, weights=chest)
    lathe("amulet_ring", chain[0] + V((0, -0.028, 0.012)), V((0, 0, 1)), [(0.030, -0.005), (0.034, 0), (0.030, 0.006)], "gold", sides=24, weights=chest)
    lathe("amulet", chain[0] + V((0, -0.028, 0.014)), V((0, 0, 1)), [(0.026, -0.004), (0.022, 0.006), (0.010, 0.012), (0, 0.013)], "gem", sides=24, weights=chest)
    orb = V((0.30, 1.36, 0.16))
    lathe("orb", orb, V((0, 1, 0)), [(math.sin(math.pi * i / 12) * 0.034, -0.034 * math.cos(math.pi * i / 12)) for i in range(13)], "gem", sides=24, weights={"spine_03": 1.0})
    for k in range(3):
        ring_ = [orb + Matrix.Rotation(rad(35 + 50 * k), 3, V((1, 0.3, 0)).normalized()) @ V((math.cos(i / 24 * math.tau) * 0.075, 0, math.sin(i / 24 * math.tau) * 0.075)) for i in range(24)]
        cord("orb_ring", ring_, 0.0016, "gem", loop=True, sides=5, weights={"spine_03": 1.0})
    return dict(sex="Female", tone="Dark", hair=[("Hair_Long", "white")], tweak={"neck_01": (-6, 0, 0)},
                tint=(0.42, 0.14, 0.62), backdrop=(0.14, 0.05, 0.22), frame=8, turn=24,
                glow=[("amulet", (0.25, 0.9, 0.3), 2.0), ("orb", (0.25, 0.9, 0.3), 1.1), ("Eyes", (0.4, 1.0, 0.4), 2.0)], lamp=("orb", (0.4, 1.0, 0.4), 1.2))


def fighter():
    global body
    body = Body(HEROES, "Superhero_Male_FullBody", "Male_Ranger", ["Legs", "Arms", "Boots"])
    torso_wrap("gambeson", "cloth", 0.98, 1.50, off=0.014)
    sleeve("sleeve", "cloth", 0.17, 0.42, off=0.016)
    fitted("breast", lambda v, a: V((0, lerp(1.06, 1.44 - 0.08 * smooth(35, 90, abs(a)), v), -0.015)), around_y, -96, 96, 52, 16, lambda v, a: 0.034 + 0.016 * bell(a, 14) * math.sin(math.pi * v),
           body.inside, "steel", limit=lambda v, a: 0.23 / max(abs(math.sin(rad(a))), 0.25), blur=8, rims=0.008, rim_kind="steel", thick=0.006, bevel=0.0015, weights=chest)
    lathe("gorget", V((0, 1.43, -0.035)), V((0, 1, 0)), [(0.135, 0), (0.122, 0.03), (0.098, 0.065), (0.088, 0.10), (0.092, 0.112)], "steel", sides=40, squash=(1.0, 0.92), weights=neck_w)
    lathe("gorget_rim", V((0, 1.43, -0.035)), V((0, 1, 0)), [(0.137, -0.006), (0.141, 0.0), (0.137, 0.006)], "gold", sides=40, squash=(1.0, 0.92), weights=neck_w)
    for k in range(3):
        c = V((0.215 + 0.02 * k, 1.475 - 0.022 * k, -0.065))
        r = 0.125 - 0.012 * k
        lathe("pauldron", c, V((0.45, 1, 0)), [(r, -0.03), (r * 0.96, 0.0), (r * 0.82, 0.035), (r * 0.55, 0.062), (0.0, 0.075)], "steel", sides=32, squash=(1.0, 0.95), mirror=True,
              weights=lambda p: {"upperarm_l": 0.6, "spine_03": 0.4})
    lathe("pauldron_rim", V((0.215, 1.475, -0.065)), V((0.45, 1, 0)), [(0.128, -0.034), (0.131, -0.028), (0.128, -0.022)], "gold", sides=32, squash=(1.0, 0.95), mirror=True,
          weights=lambda p: {"upperarm_l": 0.6, "spine_03": 0.4})
    # A sword hilt over the shoulder.
    top, bot = V((0.27, 1.74, -0.16)), V((-0.22, 1.00, -0.16))
    d = (top - bot).normalized()
    lathe("grip", top - d * 0.20, d, [(0.017, 0), (0.017, 0.15)], "leather", sides=10, weights={"spine_03": 1.0})
    lathe("pommel", top - d * 0.05, d, [(0.0, -0.005), (0.026, 0.01), (0.028, 0.025), (0.0, 0.045)], "gold", sides=16, weights={"spine_03": 1.0})
    g = d.cross(V((0, 0, 1))).normalized()
    cord("guard", [top - d * 0.21 + g * (i / 8 - 0.5) * 0.26 - d * 0.02 * abs(i / 8 - 0.5) ** 2 for i in range(9)], 0.011, "gold", sides=8, weights={"spine_03": 1.0})
    return dict(sex="Male", tone="Light", hair=[("Hair_Buzzed", "brown"), ("Hair_Beard", "brown")], tweak={"neck_01": (-10, 0, 0)},
                tint=(0.12, 0.22, 0.55), backdrop=(0.07, 0.12, 0.28), frame=40, turn=-24)


def monk():
    global body
    body = Body(HEROES, "Superhero_Female_FullBody", "Female_Ranger", ["Legs", "Arms", "Boots"])
    torso_wrap("gi", "lining", 0.98, 1.43, off=0.012)
    strap("sash", "cloth", 1.22, 0.20, width=0.11, lift=0.006)
    torso_wrap("belt", "cloth", 0.98, 1.06, off=0.024)
    sleeve("sleeve", "lining", 0.13, 0.30, off=0.012, y=1.418, z=-0.056)
    beads = []
    for i in range(30):
        a = i * 12.0
        cz = math.cos(rad(a))
        y = 1.50 - 0.20 * max(0, cz) ** 2.0
        p = hug(a, 1.47 - 0.17 * max(0, cz) ** 2.0, 0.018, 1.36, side_limit=0.10, xcap=0.085)
        beads.append(p)
    for i, p in enumerate(beads):
        r = 0.012 if i else 0.020
        lathe("bead", p, V((0, 1, 0)), [(math.sin(math.pi * k / 8) * r, -r * math.cos(math.pi * k / 8)) for k in range(9)], "wood" if i % 6 else "gem", sides=12, weights=chest)
    hb = V((0, 1.688, -0.010))
    lathe("headband", hb, V((0, 1, -0.12)), [(0.104, -0.011), (0.107, 0.0), (0.104, 0.011)], "cloth", sides=40, squash=(1.0, 1.14), weights=HEAD)
    cord("headband_tail", [hb + V((0.02 * math.sin(i * 0.5), -0.01 - 0.03 * i, -0.135 - 0.012 * i)) for i in range(7)], 0.012, "cloth", sides=6, flat=0.3, weights=HEAD)
    cord("tassel", [beads[0] + V((0, -0.02 - 0.012 * k, 0.004)) for k in range(8)], lambda t: lerp(0.010, 0.016, t), "cloth", sides=8, weights=chest)
    return dict(sex="Female", tone="Dark", hair=[("Hair_Buns", "brown")], tweak={"neck_01": (-8, 0, 0)},
                tint=(0.62, 0.20, 0.02), backdrop=(0.36, 0.17, 0.04), frame=50, turn=-20, glow=[("bead", None, 0)])


CLASSES = {"barbarian": barbarian, "bard": bard, "warlock": warlock, "fighter": fighter, "monk": monk}


def build(name):
    forge.PARTS.clear()
    spec = CLASSES[name]()
    for f, kind in spec["hair"]:
        for o in take(body, f, lambda n: n != "Icosphere"):
            o.data.materials.clear()
            o.data.materials.append(material(kind))
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name.startswith("Eyebrows"):
            o.data.materials.clear()
            o.data.materials.append(material(spec.get("brows", spec["hair"][0][1])))
    dress(body, spec["tint"])
    skin(body, spec["sex"], spec["tone"])
    pose(body, spec.get("pose", "Idle_Loop"), spec.get("frame", 12), spec.get("tweak"))
    for prefix, col, power in spec.get("glow", []):
        if col is None:
            continue
        m = glow_material(prefix, col, power)
        for o in bpy.data.objects:
            if o.type == "MESH" and o.name.startswith(prefix):
                o.data.materials.clear()
                o.data.materials.append(m)
    if "lamp" in spec:
        prefix, col, power = spec["lamp"]
        dg = bpy.context.evaluated_depsgraph_get()
        o = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith(prefix))
        e = o.evaluated_get(dg)
        c = sum((e.matrix_world @ v.co for v in e.data.vertices), Vector()) / len(e.data.vertices)
        l = bpy.data.lights.new("lamp", "POINT"); l.energy = power; l.color = col; l.shadow_soft_size = 0.05
        lo = bpy.data.objects.new("lamp", l); bpy.context.scene.collection.objects.link(lo); lo.location = c
    stage(body, os.path.join(OUT, name + ".png"), spec["tint"], spec["backdrop"], turn=spec.get("turn", 22), samples=SAMPLES)


for n in (CLASSES if WHICH == "all" else WHICH.split(",")):
    build(n)
