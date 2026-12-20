"""Shared workshop for building character gear in Blender, headless.

Everything is modelled in the game's own coordinates (x = the character's left, y = up,
z = forward, metres, T-pose) and converted when a mesh is made. Parts on one side are modelled
once on the left and mirrored after baking, so both sides share texture space.
"""
import bpy, bmesh, math, os, time
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

V = Vector
rad = math.radians
PARTS = []          # [object, group, mirrored]
APART = ()          # names of parts baked away from the rest, so plates that slide over others keep no smudge
KINDS = ["steel", "gold", "enamel", "leather", "dark", "mail", "cloth", "thread", "hair", "gem", "wood", "gilt",
         "robe", "starry", "lining", "white", "paper", "potion_r", "potion_g", "glass",
         "night", "hide", "auburn",
         "moss", "leaf", "fur", "brown",
         "bark", "bone", "vine", "mossy", "leafg", "leafd", "leafo", "rib", "petal",
         "pelt", "amber", "wet", "gum", "dyed", "glint", "stone"]
CLOTH = {"night", "moss", "cloth", "robe", "starry", "lining", "thread", "paper", "leafg", "leafd", "leafo"}


def to_b(p): return V((p[0], -p[2], p[1]))
def to_g(p): return V((p[0], p[2], -p[1]))
def lerp(a, b, t): return a + (b - a) * t
def clamp(x, a=0.0, b=1.0): return max(a, min(b, x))
def smooth(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)
def bell(x, w): return math.exp(-(x / w) ** 2)


# --- The body to fit -------------------------------------------------------

class Body:
    def __init__(self, hero_dir, body, outfit, keep):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.join(hero_dir, body + ".gltf"))
        self.arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        self.mesh = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))
        old = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(hero_dir, outfit + ".gltf"))
        new = [o for o in bpy.data.objects if o not in old]
        worn = [o for o in new if o.type == "MESH" and any(o.name.split(".")[0].endswith(k) for k in keep)]
        print("fitting over", [o.name for o in worn])
        self.skin = self._tree([self.mesh])
        self.clothes = self._tree([self.mesh] + worn)
        for o in new:
            bpy.data.objects.remove(o, do_unlink=True)

    def _tree(self, objs):
        vs, fs = [], []
        for o in objs:
            n = len(vs)
            vs += [o.matrix_world @ v.co for v in o.data.vertices]
            fs += [tuple(i + n for i in p.vertices) for p in o.data.polygons]
        return BVHTree.FromPolygons(vs, fs)

    def inside(self, c, d):
        """Distance to the skin, looking outward from within."""
        h = self.skin.ray_cast(to_b(c), to_b(d).normalized(), 0.5)
        return h[3] if h[0] else 0.12

    def outside(self, reach):
        """Distance to the clothes, looking inward from `reach` away."""
        def f(c, d):
            d = d.normalized()
            h = self.clothes.ray_cast(to_b(c + d * reach), to_b(-d), reach)
            return reach - h[3] if h[0] else 0.03
        return f


# --- Making parts ----------------------------------------------------------

def material(kind):
    return bpy.data.materials.get(kind) or bpy.data.materials.new(kind)


def part(name, verts, faces, kind, weights=None, group="body", mirror=False, thick=0.0, bevel=0.0,
         sway=None, face_kind=None, smooth_angle=40, segs=1, solid=False):
    """verts in game coordinates. weights: dict, or function of position. sway: function of position."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([to_b(v) for v in verts], [], faces)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    kinds = [kind] if face_kind is None else [kind] + sorted({k for k in face_kind if k != kind})
    for k in kinds * 2:          # the second set marks the hidden inner side of thick plates
        me.materials.append(material(k))
    if face_kind:
        for p, k in zip(me.polygons, face_kind):
            p.material_index = kinds.index(k)
    if thick:
        m = ob.modifiers.new("s", "SOLIDIFY"); m.thickness = thick; m.offset = -1; m.use_even_offset = False; m.material_offset = len(kinds)
    if bevel:
        m = ob.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = segs; m.limit_method = "ANGLE"; m.angle_limit = math.radians(50)
    dg = bpy.context.evaluated_depsgraph_get()
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), depsgraph=dg)
    ob.modifiers.clear()
    ob.data = done
    bm = bmesh.new(); bm.from_mesh(done)
    if thick or solid:      # solid: a closed shape whose faces may wind either way
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    for e in bm.edges:
        e.smooth = len(e.link_faces) != 2 or e.calc_face_angle(0) < math.radians(smooth_angle)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(done); bm.free()
    ob["kinds"] = len(kinds)
    groups = {}
    col = done.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for v in done.vertices:
        p = to_g(v.co)
        s = sway(p) if sway else 0.0
        col.data[v.index].color = (s, s, s, 1)
        w = weights(p) if callable(weights) else (weights or {})
        for b, k in w.items():
            if k > 0.002:
                if b not in groups:
                    groups[b] = ob.vertex_groups.new(name=b)
                groups[b].add([v.index], k, "REPLACE")
    bpy.context.scene.collection.objects.unlink(ob)     # a near-empty scene keeps each part quick
    tag = next((a for a in APART if name.startswith(a)), "")
    PARTS.append([ob, (group, tag), mirror])
    return ob


def grid_faces(nu, nv, closed):
    """Faces for nv rows of nu points."""
    out = []
    for j in range(nv - 1):
        for i in range(nu if closed else nu - 1):
            k = (i + 1) % nu
            out.append((j * nu + i, j * nu + k, (j + 1) * nu + k, (j + 1) * nu + i))
    return out


def surface(name, fn, nu, nv, kind, closed=False, out=None, kind_at=None, **kw):
    """fn(u, v) -> point. out: function giving the outward direction at a point, to orient faces."""
    pts = [[fn(i / (nu if closed else nu - 1), j / (nv - 1)) for i in range(nu)] for j in range(nv)]
    flat = [p for r in pts for p in r]
    faces = grid_faces(nu, nv, closed)
    if out:
        s = 0.0
        for f in faces:
            a, b, c, d = (flat[i] for i in f)
            s += (c - a).cross(d - b).dot(out((a + b + c + d) / 4))
        if s < 0:
            faces = [tuple(reversed(f)) for f in faces]
    fk = None
    if kind_at:
        fk = []
        for j in range(nv - 1):
            for i in range(nu if closed else nu - 1):
                fk.append(kind_at((i + 0.5) / (nu if closed else nu - 1), (j + 0.5) / (nv - 1)))
    part(name, flat, faces, kind, face_kind=fk, **kw)
    return pts


def perimeter(pts, closed=False):
    """The border loop(s) of a grid of points."""
    if closed:
        return [pts[0], pts[-1]]
    return [pts[0] + [r[-1] for r in pts[1:-1]] + pts[-1][::-1] + [r[0] for r in pts[1:-1]][::-1]]


def cord(name, path, radius, kind, loop=False, sides=6, flat=1.0, out=None, **kw):
    """A tube along a path. radius: number or function of 0..1. flat squashes it towards `out`."""
    n = len(path)
    verts, prev = [], None
    for i, p in enumerate(path):
        a = path[(i - 1) % n] if loop or i > 0 else p
        b = path[(i + 1) % n] if loop or i < n - 1 else p
        t = (b - a).normalized()
        o = out(p) if out else (prev if prev else (V((0, 0, 1)) if abs(t.z) < 0.8 else V((1, 0, 0))))
        o = (o - t * o.dot(t))
        o = o.normalized() if o.length > 1e-5 else V((0, 1, 0))
        prev = o
        s = t.cross(o)
        r = radius(i / max(1, n - 1)) if callable(radius) else radius
        for k in range(sides):
            c = math.tau * k / sides
            verts.append(p + o * math.cos(c) * r * flat + s * math.sin(c) * r)
    faces = []
    for j in range(n if loop else n - 1):
        for k in range(sides):
            m, q = (k + 1) % sides, (j + 1) % n
            faces.append((j * sides + k, j * sides + m, q * sides + m, q * sides + k))
    if not loop:
        faces.append(tuple(range(sides))[::-1])
        faces.append(tuple((n - 1) * sides + k for k in range(sides)))
    return part(name, verts, faces, kind, smooth_angle=60, **kw)


def rim(name, pts, radius, kind="gold", closed=False, out=None, which=None, **kw):
    for i, l in enumerate(perimeter(pts, closed)):
        if which is None or i in which:
            cord("%s_rim%d" % (name, i), l, radius, kind, loop=True, out=out, flat=0.75, **kw)


def lathe(name, at, axis, profile, kind, sides=20, squash=None, **kw):
    """Spin (radius, height) pairs about `axis` through `at`."""
    ax = axis.normalized()
    e = V((0, 1, 0)) if abs(ax.y) < 0.9 else V((0, 0, 1))
    e = (e - ax * e.dot(ax)).normalized()
    f = ax.cross(e)
    k = squash or (1, 1)
    verts = [at + ax * h + (e * math.cos(math.tau * i / sides) * k[0] + f * math.sin(math.tau * i / sides) * k[1]) * max(r, 1e-4) for r, h in profile for i in range(sides)]
    faces = grid_faces(sides, len(profile), True)
    return part(name, verts, faces, kind, smooth_angle=35, **kw)


def rivet(name, at, d, r=0.005, kind="gold", **kw):
    return lathe(name, at, d, [(r, 0), (r * 0.85, r * 0.5), (r * 0.45, r * 0.8), (0, r * 0.9)], kind, sides=8, **kw)


def relief(name, outline, place, height, kind, bevel=0.002, step=0.02, **kw):
    """A flat shape (2D outline) raised from a surface. place(x, y, h) -> point."""
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x, y, 0)) for x, y in outline])
    bm.normal_update()          # a concave outline triangulates wrongly without it
    bmesh.ops.triangulate(bm, faces=bm.faces)
    lo, hi = min(p[0] for p in outline), max(p[0] for p in outline)
    x = lo + step
    while x < hi:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(x, 0, 0), plane_no=(1, 0, 0))
        x += step
    bm.normal_update()
    up = sum(f.normal.z for f in bm.faces) > 0
    bm.verts.index_update()
    verts = [place(v.co.x, v.co.y, height) for v in bm.verts]
    faces = [tuple(v.index for v in (f.verts if up else reversed(f.verts))) for f in bm.faces]
    bm.free()
    return part(name, verts, faces, kind, thick=height * 1.6, bevel=bevel, **kw)


def fitted(name, centre, direction, a0, a1, na, nv, off, fit, kind, closed=False, limit=None, blur=5, rims=0.0, rim_kind="gold", which=None, **kw):
    """Armour plate that wraps the body: measure, smooth away the anatomy, push outward.
    centre(v, a), direction(a), off(v, a) with a in degrees."""
    cols = na if closed else na + 1
    ang = [a0 + (a1 - a0) * i / na for i in range(cols)]
    R = []
    for j in range(nv):
        v = j / (nv - 1)
        R.append([fit(centre(v, a), direction(a)) for a in ang])
    first = [r[:] for r in R]
    for _ in range(blur):
        N = []
        for j in range(nv):
            row = []
            for i in range(cols):
                l = R[j][(i - 1) % cols] if closed else R[j][max(i - 1, 0)]
                r = R[j][(i + 1) % cols] if closed else R[j][min(i + 1, cols - 1)]
                m = (l + r + R[max(j - 1, 0)][i] + R[min(j + 1, nv - 1)][i] + 2 * R[j][i]) / 6
                row.append(max(m, first[j][i] * 0.97))
            N.append(row)
        R = N
    pts = []
    for j in range(nv):
        v = j / (nv - 1)
        row = []
        for i, a in enumerate(ang):
            r = R[j][i] + off(v, a)
            if limit:
                r = min(r, limit(v, a))
            row.append(centre(v, a) + direction(a) * r)
        pts.append(row)
    mid = sum((p for r in pts for p in r), V()) / (nv * cols)
    centres = [centre(j / (nv - 1), a) for j in range(nv) for a in ang]
    def away(p):
        c = min(centres, key=lambda q: (q - p).length_squared) if len(centres) < 4000 else mid
        return p - c
    flat = [p for r in pts for p in r]
    faces = grid_faces(cols, nv, closed)
    s = 0.0
    for f in faces:
        a, b, c, d = (flat[i] for i in f)
        j, i = divmod(f[0], cols)
        s += (c - a).cross(d - b).dot(direction(ang[i]))
    if s < 0:
        faces = [tuple(reversed(f)) for f in faces]
    part(name, flat, faces, kind, **kw)
    if rims:
        rk = {k: kw[k] for k in ("weights", "group", "mirror") if k in kw}
        rim(name, pts, rims, rim_kind, closed, out=away, which=which, **rk)
    return pts


def box(name, at, size, kind, turn=None, bevel=0.004, **kw):
    """A block; turn is a Matrix in game coordinates."""
    h = V(size) / 2
    vs = [V((x * h.x, y * h.y, z * h.z)) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    vs = [V(at) + (turn @ v if turn else v) for v in vs]
    return part(name, vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], kind, bevel=bevel, segs=2, **kw)


def turned(a):
    """Rotation that faces outward at this angle round the body."""
    return Matrix.Rotation(rad(a), 3, "Y")


def spline(points, n):
    """A smooth curve through the points, as n positions."""
    m, out = len(points) - 1, []
    for k in range(n):
        t = k / (n - 1) * m; i = min(m - 1, int(t)); t -= i
        a, b, c, d = (points[max(0, min(m, i + j))] for j in (-1, 0, 1, 2))
        out.append((b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3) * 0.5)
    return out


class Leaves:
    """Many leaves gathered into one part, so hundreds cost no more than one."""
    def __init__(self, name, kind):
        self.name, self.kind, self.vs, self.fs, self.ribs = name, kind, [], [], []

    def add(self, root, along, normal, length, width, droop=0.15):
        d = along.normalized(); s = normal.cross(d)
        s = s.normalized() if s.length > 1e-4 else V((1, 0, 0))
        n = d.cross(s)
        k = len(self.vs); rows = 7
        for j in range(rows):
            t = j / (rows - 1)
            w = width * math.sin(math.pi * min(1.0, 0.10 + t * 0.90) ** 0.75) * (1 - 0.25 * t) + 0.0006
            mid = root + d * length * t + n * length * (0.06 * math.sin(math.pi * t) - droop * t * t)
            for x in (-1, -0.5, 0, 0.5, 1):         # folded along the midrib, edges slightly raised
                self.vs.append(mid + s * x * w + n * w * (0.34 * abs(x) ** 1.4 + 0.05 * math.sin(j * 2.4 + x * 2)))
        self.fs += [tuple(k + q for q in f) for f in grid_faces(5, rows, False)]
        if length > 0.055 and self.kind.startswith("leaf"):         # a pale midrib with side veins
            mid = [self.vs[k + 5 * j + 2] + n * 0.0012 for j in range(rows)]
            w = width * 0.055
            for j in range(rows - 2):
                self.ribs.append([mid[j] - s * w, mid[j] + s * w, mid[j + 1] + s * w * 0.8, mid[j + 1] - s * w * 0.8])
            for j in (1, 2, 3, 4):
                for e in (0, 4):
                    q = mid[j].lerp(self.vs[k + 5 * (j + 1) + e] + n * 0.0016, 0.72)
                    self.ribs.append([mid[j], mid[j] + d * w * 1.6, q + d * w * 0.5, q])

    def done(self, **kw):
        if self.vs:
            part(self.name, self.vs, self.fs, self.kind, smooth_angle=80, **kw)
        if self.ribs:
            part(self.name + "_rib", [p for r in self.ribs for p in r], [tuple(range(i * 4, i * 4 + 4)) for i in range(len(self.ribs))], "rib", **kw)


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


class Draped:
    """The parts made so far, seen from outside: where things laid on top should rest."""
    def __init__(self, skip=()):
        vs, fs = [], []
        for ob, _, _ in PARTS:
            if ob.name.startswith(tuple(skip) or ("\0",)):
                continue
            n = len(vs)
            vs += [v.co.copy() for v in ob.data.vertices]
            fs += [tuple(i + n for i in p.vertices) for p in ob.data.polygons]
        self.tree = BVHTree.FromPolygons(vs, fs)

    def hit(self, origin, d, miss=None):
        h = self.tree.ray_cast(to_b(origin), to_b(d).normalized(), 3.0)
        return to_g(h[0]) if h[0] else miss

    def front(self, x, y, side=1):
        p = self.hit(V((x, y, side * 1.5)), V((0, 0, -side)))
        return p.z if p else 0.1 * side

    def around(self, y, a):
        d = V((math.sin(math.radians(a)), 0, math.cos(math.radians(a))))
        p = self.hit(V((0, y, 0)) + d * 1.5, -d)
        return p if p else V((0, y, 0)) + d * 0.2


def pleat(x):
    """Cloth folds: broad rounded ridges with tight valleys between them, 0..1."""
    return 1 - abs(math.sin(x)) ** 0.75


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


# The crown of the realm, as an outline.
def crown(w, h):
    pts = [(-0.5, 0), (0.5, 0), (0.5, 0.2), (0.62, 0.78), (0.28, 0.42), (0, 1.0), (-0.28, 0.42), (-0.62, 0.78), (-0.5, 0.2)]
    return [(x * w, y * h) for x, y in pts]


# --- Surfaces (procedural, then baked) -------------------------------------

class Nodes:
    def __init__(self, mat):
        mat.use_nodes = True
        self.t = mat.node_tree
        self.t.nodes.clear()
        self.emit = self.t.nodes.new("ShaderNodeEmission")
        self.bsdf = self.t.nodes.new("ShaderNodeBsdfDiffuse")
        self.out = self.t.nodes.new("ShaderNodeOutputMaterial")

    def n(self, kind, inputs=None, out=0, **props):
        x = self.t.nodes.new("ShaderNode" + kind)
        for k, v in props.items():
            setattr(x, k, v)
        for k, v in (inputs or {}).items():
            self.set(x.inputs[k], v)
        return x.outputs[out]

    def set(self, sock, v):
        if isinstance(v, bpy.types.NodeSocket):
            self.t.links.new(v, sock)
        elif isinstance(v, tuple) and len(v) == 3 and sock.type == "RGBA":
            sock.default_value = v + (1,)
        else:
            sock.default_value = v

    def m(self, op, a, b=0.0, c=0.0):
        return self.n("Math", {0: a, 1: b, 2: c}, operation=op)

    def ramp(self, x, a, b, lo=0.0, hi=1.0):
        return self.n("MapRange", {"Value": x, "From Min": a, "From Max": b, "To Min": lo, "To Max": hi})

    def mix(self, k, a, b):
        x = self.t.nodes.new("ShaderNodeMix"); x.data_type = "RGBA"
        self.set(x.inputs[0], k); self.set(x.inputs[6], a); self.set(x.inputs[7], b)
        return x.outputs[2]

    def noise(self, vec, scale, detail=5.0):
        return self.n("TexNoise", {"Vector": vec, "Scale": scale, "Detail": detail})


def build_material(kind):
    """Returns sockets for each bake pass, keyed color / orm / mask / normal."""
    N = Nodes(material(kind))
    pos = N.n("NewGeometry", out=0)
    nrm = N.n("NewGeometry", out=1)
    ao = N.n("AmbientOcclusion", {"Distance": 0.05}, out=1, samples=12)
    tight = N.n("AmbientOcclusion", {"Distance": 0.012}, out=1, samples=12)
    bev = N.n("Bevel", {"Radius": 0.004}, samples=8)
    bent = N.m("SUBTRACT", 1.0, N.n("VectorMath", {0: bev, 1: nrm}, out=1, operation="DOT_PRODUCT"))
    big = N.ramp(N.noise(pos, 11.0), 0.3, 0.7)
    fine = N.ramp(N.noise(pos, 70.0), 0.3, 0.7)
    edge = N.m("MULTIPLY", N.ramp(bent, 0.008, 0.09), N.ramp(tight, 0.6, 0.9))
    edge = N.m("MULTIPLY", edge, N.ramp(big, 0.0, 0.5, 0.45, 1.0))
    grime = N.m("MULTIPLY", N.ramp(tight, 0.75, 0.25), N.ramp(fine, 0.0, 0.6, 0.5, 1.0))
    streak = N.n("VectorMath", {0: pos, 1: (260.0, 60.0, 14.0)}, operation="MULTIPLY")
    scratch = N.ramp(N.noise(streak, 1.0, 2.0), 0.62, 0.72)
    metal, mask, bump, depth = 0.0, 0.0, fine, 0.0004
    X = N.n("SeparateXYZ", {0: pos}, out=0); Y = N.n("SeparateXYZ", {0: pos}, out=1); Z = N.n("SeparateXYZ", {0: pos}, out=2)
    if kind == "steel":
        c = N.mix(big, (0.56, 0.58, 0.63), (0.74, 0.76, 0.80))
        c = N.mix(N.m("MULTIPLY", scratch, 0.5), c, (0.82, 0.83, 0.85))
        c = N.mix(grime, c, (0.07, 0.06, 0.055))
        c = N.mix(edge, c, (0.93, 0.94, 0.95))
        rough = N.m("ADD", N.ramp(big, 0, 1, 0.27, 0.42), N.m("MULTIPLY", grime, 0.35))
        metal = N.ramp(grime, 0, 1, 1.0, 0.5)
        depth = 0.0003
    elif kind == "gilt":      # feathers: gold kept bright where they overlap
        c = N.mix(N.ramp(ao, 0.1, 0.6), (0.55, 0.30, 0.08), N.mix(big, (0.90, 0.60, 0.22), (1.0, 0.76, 0.36)))
        c = N.mix(edge, c, (1.0, 0.88, 0.55))
        rough, metal = 0.34, 0.9
    elif kind == "gold":
        c = N.mix(big, (0.86, 0.55, 0.18), (1.0, 0.73, 0.32))
        c = N.mix(grime, c, (0.12, 0.05, 0.015))
        c = N.mix(edge, c, (1.0, 0.84, 0.48))
        rough = N.m("ADD", N.ramp(fine, 0, 1, 0.26, 0.38), N.m("MULTIPLY", grime, 0.35))
        metal = N.ramp(grime, 0, 1, 1.0, 0.6)
    elif kind == "enamel":
        worn = N.m("MAXIMUM", N.ramp(edge, 0.45, 0.6), N.m("MULTIPLY", scratch, N.ramp(big, 0.6, 0.8)))
        c = N.mix(big, (0.50, 0.50, 0.50), (0.66, 0.66, 0.66))
        c = N.mix(grime, c, (0.10, 0.10, 0.10))
        c = N.mix(worn, c, (0.8, 0.8, 0.82))
        rough = N.ramp(big, 0, 1, 0.28, 0.42)
        metal = N.ramp(worn, 0, 1, 0.25, 1.0)
        mask = N.m("SUBTRACT", 1.0, worn)
        depth = 0.0002
    elif kind == "leather":
        c = N.mix(big, (0.10, 0.045, 0.02), (0.20, 0.095, 0.042))
        c = N.mix(edge, c, (0.36, 0.2, 0.1))
        c = N.mix(grime, c, (0.02, 0.01, 0.006))
        rough = N.ramp(fine, 0, 1, 0.5, 0.75)
        depth = 0.0012
    elif kind in ("hide", "leaf"):      # black leather, or green-dyed, rubbed brown along the edges
        c = N.mix(big, *(((0.020, 0.017, 0.016), (0.052, 0.042, 0.036)) if kind == "hide" else ((0.040, 0.052, 0.018), (0.095, 0.100, 0.036))))
        c = N.mix(N.m("MULTIPLY", scratch, 0.35), c, (0.13, 0.09, 0.06))
        c = N.mix(edge, c, (0.24, 0.15, 0.085))
        c = N.mix(grime, c, (0.005, 0.004, 0.004))
        rough = N.ramp(fine, 0, 1, 0.38, 0.62)
        depth = 0.0012
    elif kind in ("leafg", "leafd", "leafo"):     # living leaves: fresh, dark, autumn
        lo, hi, dark = {"leafg": ((0.060, 0.130, 0.018), (0.150, 0.240, 0.040), (0.012, 0.030, 0.006)), "leafd": ((0.036, 0.098, 0.024), (0.090, 0.175, 0.042), (0.012, 0.034, 0.009)),
                        "leafo": ((0.30, 0.095, 0.015), (0.56, 0.26, 0.045), (0.07, 0.018, 0.005))}[kind]
        c = N.mix(big, lo, hi)
        c = N.mix(N.ramp(fine, 0.55, 0.85, 0.0, 0.5), c, hi)
        c = N.mix(N.ramp(ao, 0.55, 0.05), c, dark)
        rough = N.ramp(fine, 0, 1, 0.55, 0.75)
        depth = 0.0012
    elif kind == "pelt":      # skin under fur, coloured by the mesh's "Paint" attribute
        paint = N.n("Attribute", out=0, attribute_name="Paint")
        hair = N.noise(N.n("VectorMath", {0: pos, 1: (900.0, 75.0, 700.0)}, operation="MULTIPLY"), 1.0, 3.0)
        c = N.mix(N.ramp(hair, 0.3, 0.7), N.mix(1.0, paint, (0, 0, 0)), paint)
        c = N.mix(N.ramp(hair, 0.25, 0.65, 0.66, 1.0), (0.01, 0.009, 0.008), paint)
        c = N.mix(N.ramp(ao, 0.7, 0.1, 0.0, 0.8), c, (0.012, 0.010, 0.009))
        rough = 0.9
        bump, depth, bev = hair, 0.0005, nrm
    elif kind == "amber":     # eyes
        c, rough = N.mix(fine, (0.50, 0.20, 0.015), (0.95, 0.52, 0.06)), 0.05
    elif kind == "wet":       # nose, lips, claws
        c, rough = N.mix(fine, (0.006, 0.006, 0.007), (0.026, 0.024, 0.025)), 0.28
        depth = 0.0006
    elif kind == "glint":     # the light in an eye
        c, rough = (0.9, 0.9, 0.88), 0.2
    elif kind == "gum":
        c, rough = N.mix(big, (0.22, 0.045, 0.045), (0.42, 0.11, 0.105)), 0.35
    elif kind == "dyed":      # leather in team colour
        c = N.mix(big, (0.26, 0.26, 0.26), (0.46, 0.46, 0.46))
        c = N.mix(grime, c, (0.06, 0.06, 0.06))
        c = N.mix(edge, c, (0.75, 0.75, 0.75))
        rough, mask = N.ramp(fine, 0, 1, 0.42, 0.65), 1.0
        depth = 0.0010
    elif kind == "rib":       # leaf veins
        c, rough = (0.25, 0.32, 0.09), 0.6
    elif kind == "petal":     # flowers in team colour, paler at the edge
        c = N.mix(big, (0.62, 0.62, 0.62), (0.85, 0.85, 0.85))
        c = N.mix(N.ramp(ao, 0.6, 0.1), c, (0.25, 0.25, 0.25))
        rough, mask = 0.6, 1.0
    elif kind == "vine":
        c = N.mix(big, (0.050, 0.075, 0.018), (0.110, 0.130, 0.035))
        c = N.mix(grime, c, (0.012, 0.014, 0.005))
        rough = 0.6
    elif kind == "bone":      # antler: pale at the tips and edges, brown in the grooves
        grain = N.noise(N.n("VectorMath", {0: pos, 1: (170.0, 170.0, 22.0)}, operation="MULTIPLY"), 1.0, 3.0)
        c = N.mix(N.ramp(grain, 0.35, 0.65), (0.25, 0.155, 0.080), (0.66, 0.54, 0.38))
        c = N.mix(N.ramp(ao, 0.7, 0.2), c, (0.09, 0.05, 0.025))
        rough = 0.55
        bump, depth = grain, 0.0015
    elif kind == "bark":      # furrowed bark with moss in the hollows
        grain = N.noise(N.n("VectorMath", {0: pos, 1: (95.0, 95.0, 14.0)}, operation="MULTIPLY"), 1.0, 6.0)
        furrow = N.ramp(grain, 0.32, 0.62)
        c = N.mix(furrow, (0.030, 0.017, 0.009), (0.170, 0.105, 0.058))
        c = N.mix(N.m("MULTIPLY", N.ramp(big, 0.55, 0.85), N.ramp(furrow, 0.9, 0.2)), c, (0.070, 0.110, 0.020))
        c = N.mix(edge, c, (0.30, 0.20, 0.12))
        rough = 0.85
        bump, depth = furrow, 0.006
    elif kind == "stone":     # weathered masonry, tinted by the land it stands in
        pit = N.ramp(N.noise(pos, 34.0, 6.0), 0.36, 0.60)
        c = N.mix(big, (0.34, 0.34, 0.34), (0.56, 0.56, 0.56))
        c = N.mix(N.ramp(fine, 0.45, 0.9, 0.0, 0.45), c, (0.72, 0.72, 0.72))
        c = N.mix(N.ramp(pit, 0.5, 0.0, 0.0, 0.6), c, (0.15, 0.15, 0.15))
        c = N.mix(N.ramp(ao, 0.8, 0.15, 0.0, 0.85), c, (0.07, 0.07, 0.07))
        c = N.mix(N.m("MULTIPLY", edge, 0.6), c, (0.82, 0.82, 0.82))
        rough, mask = 0.92, 1.0
        bump, depth = pit, 0.006
    elif kind == "wood":
        grain = N.noise(N.n("VectorMath", {0: pos, 1: (60.0, 60.0, 5.0)}, operation="MULTIPLY"), 1.0)
        c = N.mix(N.ramp(grain, 0.3, 0.7), (0.07, 0.035, 0.016), (0.2, 0.11, 0.05))
        rough = 0.75
        bump, depth = grain, 0.002
    elif kind == "dark":
        c = (0.006, 0.006, 0.008)
        rough = 0.9
    elif kind == "mail":
        # Rows of linked rings, each row shifted half a ring.
        k = math.tau / 0.016
        u = N.m("MULTIPLY", N.m("ADD", X, N.m("MULTIPLY", Y, 0.8)), k)
        w = N.m("MULTIPLY", Z, k)
        ring = N.m("ABSOLUTE", N.m("ADD", N.m("SINE", N.m("ADD", u, w)), N.m("SINE", N.m("SUBTRACT", u, w))))
        ring = N.ramp(ring, 0.1, 1.3)
        c = N.mix(ring, (0.035, 0.035, 0.04), (0.42, 0.43, 0.46))
        rough = N.ramp(ring, 0, 1, 0.7, 0.36)
        metal = N.ramp(ring, 0, 0.4, 0.2, 1.0)
        bump, depth = ring, 0.004
    elif kind in ("cloth", "robe", "starry", "lining", "night", "moss"):
        lo, hi, dark, worn = {
            "cloth": ((0.34, 0.34, 0.34), (0.46, 0.46, 0.46), (0.13, 0.13, 0.13), (0.7, 0.7, 0.7)),       # tinted by team
            "robe": ((0.022, 0.010, 0.080), (0.045, 0.022, 0.140), (0.006, 0.003, 0.022), (0.13, 0.08, 0.30)),
            "starry": ((0.022, 0.010, 0.080), (0.045, 0.022, 0.140), (0.006, 0.003, 0.022), (0.13, 0.08, 0.30)),
            "moss": ((0.026, 0.046, 0.016), (0.058, 0.090, 0.032), (0.007, 0.012, 0.005), (0.16, 0.19, 0.09)),
            "night": ((0.016, 0.016, 0.021), (0.034, 0.033, 0.041), (0.004, 0.004, 0.006), (0.10, 0.10, 0.12)),
            "lining": ((0.30, 0.25, 0.17), (0.46, 0.39, 0.28), (0.09, 0.07, 0.045), (0.6, 0.53, 0.4))}[kind]
        weave = N.m("ADD", N.m("SINE", N.m("MULTIPLY", Z, 1500.0)), N.m("SINE", N.m("MULTIPLY", X, 1500.0)))
        c = N.mix(big, lo, hi)
        c = N.mix(N.ramp(ao, 0.9, 0.3), c, dark)
        c = N.mix(N.m("MULTIPLY", edge, 0.5), c, worn)
        rough, mask = 0.88, 1.0 if kind == "cloth" else 0.0
        if kind == "starry":      # four-pointed stars embroidered around the body
            turn = N.m("MULTIPLY", N.m("ARCTAN2", X, Y), 0.30)
            flat = N.n("CombineXYZ", {0: turn, 1: Z, 2: 0.0})
            star = N.t.nodes.new("ShaderNodeTexVoronoi")
            star.voronoi_dimensions = "2D"; star.distance = "MINKOWSKI"
            N.set(star.inputs["Vector"], flat); N.set(star.inputs["Scale"], 10.0); N.set(star.inputs["Exponent"], 0.5); N.set(star.inputs["Randomness"], 0.75)
            k = N.ramp(star.outputs[0], 0.30, 0.24)
            c = N.mix(k, c, (0.85, 0.60, 0.25))
            rough, metal = N.ramp(k, 0, 1, 0.88, 0.42), N.m("MULTIPLY", k, 0.6)
        bump, depth = N.m("ADD", N.m("MULTIPLY", weave, 0.25), fine), 0.0005
    elif kind == "thread":
        stitch = N.m("SINE", N.m("MULTIPLY", N.m("ADD", N.m("ADD", X, Y), Z), 520.0))
        c = N.mix(N.ramp(stitch, -1, 1), (0.42, 0.22, 0.05), (0.85, 0.58, 0.22))
        rough, metal = 0.45, 0.65
        bump, depth = stitch, 0.0008
    elif kind == "hair":
        c = N.mix(big, (0.30, 0.30, 0.30), (0.62, 0.62, 0.62))
        c = N.mix(N.ramp(ao, 0.8, 0.2), c, (0.07, 0.07, 0.07))
        rough, mask = 0.6, 1.0
    elif kind in ("white", "auburn", "brown", "fur", "mossy"):     # hair
        lo, hi, dark = {"white": ((0.50, 0.50, 0.52), (0.78, 0.78, 0.80), (0.20, 0.19, 0.20)), "mossy": ((0.045, 0.085, 0.012), (0.13, 0.20, 0.035), (0.010, 0.020, 0.004)), "brown": ((0.030, 0.015, 0.008), (0.080, 0.042, 0.022), (0.008, 0.004, 0.002)), "fur": ((0.085, 0.055, 0.034), (0.27, 0.19, 0.125), (0.020, 0.012, 0.008)), "auburn": ((0.10, 0.028, 0.012), (0.24, 0.075, 0.030), (0.02, 0.006, 0.004))}[kind]
        c = N.mix(big, lo, hi)
        c = N.mix(N.ramp(ao, 0.75, 0.15), c, dark)
        rough = 0.65
    elif kind == "paper":
        lines = N.ramp(N.m("SINE", N.m("MULTIPLY", N.m("ADD", N.m("ADD", X, Y), Z), 1800.0)), -1, 1)
        c = N.mix(lines, (0.38, 0.30, 0.18), (0.68, 0.58, 0.40))
        c = N.mix(grime, c, (0.12, 0.08, 0.04))
        rough = 0.85
        bump = lines
    elif kind in ("potion_r", "potion_g", "glass"):
        c = {"potion_r": (0.75, 0.03, 0.05), "potion_g": (0.08, 0.65, 0.16), "glass": (0.45, 0.55, 0.58)}[kind]
        rough = 0.08
    else:  # gem
        c = (0.75, 0.75, 0.75)
        rough, mask, metal = 0.06, 1.0, 0.1
    orm = N.n("CombineXYZ", {0: ao, 1: rough, 2: metal})
    b = N.n("Bump", {"Height": bump, "Distance": depth, "Normal": bev})
    N.set(N.bsdf.inputs["Normal"], b)
    return N, {"color": c, "orm": orm, "mask": mask}


def bake(objs, out, size, samples=32):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for t in ("OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = t
            prefs.get_devices()
            for d in prefs.devices:
                d.use = d.type == t
            sc.cycles.device = "GPU"
            break
        except TypeError:
            pass
    sc.cycles.samples = samples
    sc.render.bake.margin = 12
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    built = {k: build_material(k) for k in KINDS if k in bpy.data.materials}
    for what in ("color", "orm", "mask", "normal"):
        img = bpy.data.images.new(what, size, size, alpha=False, float_buffer=False)
        img.colorspace_settings.name = "sRGB" if what == "color" else "Non-Color"
        for N, socks in built.values():
            tex = N.t.nodes.new("ShaderNodeTexImage")
            tex.image = img
            N.t.nodes.active = tex
            if what == "normal":
                N.t.links.new(N.bsdf.outputs[0], N.out.inputs[0])
            else:
                for l in list(N.emit.inputs[0].links):
                    N.t.links.remove(l)
                v = socks[what]
                if isinstance(v, (int, float)):
                    v = (v, v, v)
                N.set(N.emit.inputs[0], v)
                N.t.links.new(N.emit.outputs[0], N.out.inputs[0])
        if what == "normal":
            bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
        else:
            bpy.ops.object.bake(type="EMIT")
        img.filepath_raw = "%s_%s.png" % (out, what)
        img.file_format = "PNG"
        img.save()
        print("baked %s at %.0fs" % (what, time.process_time()))


# --- Finishing -------------------------------------------------------------

def select(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def join(objs):
    select(objs)
    if len(objs) > 1:
        bpy.ops.object.join()
    return bpy.context.view_layer.objects.active


def settle():
    """Leave and re-enter edit mode so each UV step is written back before the next one reads it."""
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.mode_set(mode="EDIT")


def overlap(me, n=768):
    """Percentage of used texels claimed by more than one face."""
    import numpy as np
    count = np.zeros((n, n), np.uint8)
    uv = np.zeros(len(me.loops) * 2, np.float32)
    me.uv_layers[0].data.foreach_get("uv", uv)
    for a, b, c in uv.reshape(-1, 3, 2) * n:
        x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)), 0).astype(int)
        x1, y1 = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)), n).astype(int)
        d = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(d) < 1e-9 or x1 <= x0 or y1 <= y0:
            continue
        px, py = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        u = ((px - a[0]) * (c[1] - a[1]) - (py - a[1]) * (c[0] - a[0])) / d
        v = ((b[0] - a[0]) * (py - a[1]) - (b[1] - a[1]) * (px - a[0])) / d
        count[y0:y1, x0:x1] += (u > 1e-4) & (v > 1e-4) & (u + v < 0.9999)
    return 100.0 * (count > 1).sum() / max(1, (count > 0).sum())


def finish(body, out, size=2048, samples=32, scale=None):
    """Unwrap everything into one atlas, bake, mirror, join by group and export out.glb."""
    scale = scale or {}
    scene = bpy.context.scene.collection
    sets = list(dict.fromkeys((g, m) for _, g, m in PARTS))
    spread = [0.0 if g == ("body", "") else 3.0 * (i + 1) for i, (g, _) in enumerate(sets)]   # loose items sit clear of the body while baking
    for ob, group, mirror in PARTS:
        scene.objects.link(ob)
        i = sets.index((group, mirror))
        n = len(ob.data.polygons)
        k = next((s for n_, s in scale.items() if ob.name.startswith(n_)), 1.0)
        ob.data.attributes.new("texel", "FLOAT", "FACE").data.foreach_set("value", [k * (0.3 if f.material_index >= ob["kinds"] and not ob.data.materials[0].name in CLOTH else 1.0) for f in ob.data.polygons])
        ob.data.attributes.new("set", "INT", "FACE").data.foreach_set("value", [i] * n)
        if spread[i]:
            for v in ob.data.vertices:
                v.co.x += spread[i]
    # One object: baking starts up once per object, and unwrapping several together overlaps them.
    whole = join([p[0] for p in PARTS])
    me = whole.data
    me.uv_layers.new(name="UVMap")
    select([whole])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0, correct_aspect=True)
    settle()
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    uv, tx = me.uv_layers[0].data, me.attributes["texel"].data
    for f in me.polygons:
        k = tx[f.index].value
        for l in f.loop_indices:
            uv[l].uv *= k
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin_method="FRACTION", margin=0.001, rotate=True, scale=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    print("unwrapped at %.0fs, %.1f%% of the texture is doubly used" % (time.process_time(), overlap(me)))
    if size:
        bake([whole], out, size, samples)
    keep = [body.arm]
    for group in dict.fromkeys(g[0] for g, _ in sets):
        obs = []
        for i, (g, mirror) in enumerate(sets):
            if g[0] != group:
                continue
            for flip in ([False, True] if mirror else [False]):
                c = whole.copy(); c.data = me.copy()
                scene.objects.link(c)
                bm = bmesh.new(); bm.from_mesh(c.data)
                tag = bm.faces.layers.int["set"]
                bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[tag] != i], context="FACES")
                for v in bm.verts:
                    v.co.x = (v.co.x - spread[i]) * (-1 if flip else 1)
                if flip:
                    bmesh.ops.reverse_faces(bm, faces=bm.faces)
                bm.to_mesh(c.data); bm.free()
                if flip:
                    for vg in c.vertex_groups:
                        if vg.name.endswith("_l"):
                            vg.name = vg.name[:-2] + "_swap"
                        elif vg.name.endswith("_r"):
                            vg.name = vg.name[:-2] + "_l"
                    for vg in c.vertex_groups:
                        if vg.name.endswith("_swap"):
                            vg.name = vg.name[:-5] + "_r"
                obs.append(c)
        o = join(obs)
        o.name = o.data.name = group
        for n in ("set", "texel"):
            o.data.attributes.remove(o.data.attributes[n])
        o.data.materials.clear()          # the game supplies one material for the whole atlas
        o.data.materials.append(None)
        o.data.polygons.foreach_set("material_index", [0] * len(o.data.polygons))
        if group == "body":
            o.parent = body.arm
            o.modifiers.new("arm", "ARMATURE").object = body.arm
        keep.append(o)
        print("%s: %d triangles" % (group, len(o.data.polygons)))
    whole.hide_set(True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in keep:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out + ".glb", export_format="GLB", use_selection=True, export_animations=False,
                              export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_yup=True)
    return {o.name: o for o in keep[1:]}


# --- The model library: complete characters, ready for any project -----------

LIBRARY = os.environ.get("MODEL_LIBRARY", r"D:\Claude Projects\Model Library")

README = """{name}
{line}
{name}.glb              Whole character, rigged, in a T-pose, holding its gear. Drag into Godot, Unity, Unreal or Blender.
{name}.blend            The same, editable in Blender. Change the team colour in the "Team colour" node of the Gear material.
Items/                  Each held item on its own, grip at the origin.
Textures/               {slug}_color  base colour; team-coloured areas are grey
                        {slug}_mask   white where the team colour goes: final = color * team * 1.9
                        {slug}_orm    red = ambient occlusion, green = roughness, blue = metallic
                        {slug}_normal tangent-space normals, OpenGL style (+Y)
                        {slug}_{tint}   colour map with the team colour already applied (used in the .glb)

The skeleton is the Universal Base Character rig, so every clip in ../Animations plays on it.
Size: about 1.8 m tall, one unit = one metre, facing +Z in glTF.

Gear made for Crown's Standard. {base}
Quaternius' work is CC0 (public domain): free for any use, credit appreciated. quaternius.com
"""


TINT = "team_example"


def gear_materials(home, slug, team):
    """The baked textures in home/Textures as two materials: team colour worked in, and adjustable."""
    import numpy as np
    load = lambda m, cs: (lambda i: (setattr(i.colorspace_settings, "name", cs), i)[1])(bpy.data.images.load(os.path.join(home, "Textures", "%s_%s.png" % (slug, m))))
    col, orm, mask, nor = load("color", "sRGB"), load("orm", "Non-Color"), load("mask", "Non-Color"), load("normal", "Non-Color")
    # Colour map with the team colour worked in. Pixels come as stored (sRGB), so convert around the multiply.
    n = col.size[0] * col.size[1] * 4
    a, k = np.empty(n, np.float32), np.empty(n, np.float32)
    col.pixels.foreach_get(a); mask.pixels.foreach_get(k)
    a, k = a.reshape(-1, 4), k.reshape(-1, 4)[:, :1]
    lin = np.where(a[:, :3] <= 0.04045, a[:, :3] / 12.92, ((a[:, :3] + 0.055) / 1.055) ** 2.4)
    lin = lin * (1 - k) + np.clip(lin * np.array(team, np.float32) * 1.9, 0, 1) * k
    a[:, :3] = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)
    tinted = bpy.data.images.new(TINT, col.size[0], col.size[1], alpha=False)
    tinted.pixels.foreach_set(a.ravel())
    tinted.filepath_raw = os.path.join(home, "Textures", "%s_%s.png" % (slug, TINT)); tinted.file_format = "PNG"; tinted.save()

    def surface_material(title, live):
        m = bpy.data.materials.new(title); m.use_nodes = True
        t = m.node_tree; L = t.links.new
        bs = next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED")
        img = lambda i: (lambda x: (setattr(x, "image", i), x)[1])(t.nodes.new("ShaderNodeTexImage"))
        if live:          # team colour can be changed
            rgb = t.nodes.new("ShaderNodeRGB"); rgb.label = rgb.name = "Team colour"; rgb.outputs[0].default_value = tuple(team) + (1,)
            up = t.nodes.new("ShaderNodeVectorMath"); up.operation = "SCALE"; up.inputs["Scale"].default_value = 1.9; L(rgb.outputs[0], up.inputs[0])
            mul = t.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"
            L(img(mask).outputs[0], mul.inputs[0]); L(img(col).outputs[0], mul.inputs[6]); L(up.outputs[0], mul.inputs[7])
            L(mul.outputs[2], bs.inputs["Base Color"])
        else:
            L(img(tinted).outputs[0], bs.inputs["Base Color"])
        sep = t.nodes.new("ShaderNodeSeparateColor"); L(img(orm).outputs[0], sep.inputs[0])
        L(sep.outputs[1], bs.inputs["Roughness"]); L(sep.outputs[2], bs.inputs["Metallic"])
        nm = t.nodes.new("ShaderNodeNormalMap"); L(img(nor).outputs[0], nm.inputs["Color"]); L(nm.outputs[0], bs.inputs["Normal"])
        return m
    return surface_material("Gear", False), surface_material("Gear (team colour)", True)


def clean_and_save(path):
    for i in list(bpy.data.images):
        if i.users == 0:
            bpy.data.images.remove(i)
    for m in [x for x in bpy.data.materials if x.name in KINDS]:
        bpy.data.materials.remove(m)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=path, compress=True)


def shelve(body, name, out, made, worn, hold, team, hero_dir, face=None, glow=(0.38, 0.13, 1.0), base=""):
    """Assemble the finished character and save it, textures and all, in the library.
    worn: [(outfit, [parts], texture or None)]. hold: {group: "r" | "l" | "shield"}, with " reversed" for a blade held point down or " aim" for a crossbow.
    face: dict(sex, above, hands, brows) keeps the base character's head above a height, and its hands (or, given a distance, its arms from there out); brows is a colour or None."""
    import shutil
    slug = os.path.basename(out)
    home = os.path.join(LIBRARY, name)
    for d in ("Items", "Textures"):
        os.makedirs(os.path.join(home, d), exist_ok=True)
    for m in ("color", "orm", "mask", "normal"):
        shutil.copy2("%s_%s.png" % (out, m), os.path.join(home, "Textures"))
    gear, live = gear_materials(home, slug, team)
    shine = bpy.data.materials.new("Glow"); shine.use_nodes = True
    g = next(x for x in shine.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    g.inputs["Base Color"].default_value = g.inputs["Emission Color"].default_value = tuple(glow) + (1,)
    g.inputs["Emission Strength"].default_value = 3.0

    # Everything not part of the result goes: the raw joined mesh, leftovers from the body file.
    for o in list(bpy.data.objects):
        if o is not body.arm and o not in made.values():
            bpy.data.objects.remove(o, do_unlink=True)
    everything = [body.arm]
    tip = lambda b: to_g(body.arm.data.bones[b].head_local)
    for group, o in made.items():
        o.data.materials.clear()
        o.data.materials.append(shine if group == "crystal" else gear)
        everything.append(o)
        if group == "body":
            o.name = "Gear"
            continue
        select([o])
        bpy.ops.export_scene.gltf(filepath=os.path.join(home, "Items", "%s.glb" % group.capitalize()), export_format="GLB", use_selection=True, export_animations=False, export_yup=True, export_image_format="JPEG", export_jpeg_quality=92)
        how = hold.get(group)
        if how == "shield":
            e, w = tip("lowerarm_l"), tip("hand_l")
            at, bone = e.lerp(w, 0.6) + V((0, 0.06, 0.02)), "lowerarm_l"
            ax = (V((-1, 0, 0)), V((0, 0, 1)), V((0, 1, 0)))
        else:
            how, _, way = how.partition(" ")
            bone = "hand_" + how
            at = sum((tip(b + how) for b in ("index_01_", "middle_01_", "ring_01_", "pinky_01_")), V()) / 4 - V((0, 0.032, 0))
            out_ = V((1.0 if how == "l" else -1.0, 0, 0)); up_ = V((0, 0, -1 if way == "reversed" else 1))
            ax = (out_, up_, out_.cross(up_)) if way != "aim" else (up_.cross(-out_), up_, -out_)
        for v in o.data.vertices:
            q = to_g(v.co)
            v.co = to_b(at + ax[0] * q.x + ax[1] * q.y + ax[2] * q.z)
        o.name = group.capitalize()
        o.vertex_groups.clear()
        o.vertex_groups.new(name=bone).add(range(len(o.data.vertices)), 1.0, "REPLACE")
        o.parent = body.arm
        o.modifiers.new("arm", "ARMATURE").object = body.arm

    def take(file, test, texture=None):
        old = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(hero_dir, file + ".gltf"))
        for o in [x for x in bpy.data.objects if x not in old]:
            if o.type == "MESH" and test(o.name.split(".")[0]):
                o.parent = body.arm
                for m in o.modifiers:
                    if m.type == "ARMATURE":
                        m.object = body.arm
                if texture:
                    m = o.data.materials[0] = o.data.materials[0].copy()
                    for x in m.node_tree.nodes:
                        if x.type == "TEX_IMAGE" and "BaseColor" in x.image.name:
                            x.image = bpy.data.images.load(os.path.join(hero_dir, texture + ".png"))
                everything.append(o)
                yield o
        for o in [x for x in bpy.data.objects if x not in old and x not in everything]:
            bpy.data.objects.remove(o, do_unlink=True)
    for outfit, parts, texture in worn:
        list(take(outfit, lambda n, parts=parts: any(n.endswith("_" + p) for p in parts), texture))
    if face:
        for o in list(take("Superhero_%s_FullBody" % face["sex"], lambda n: n != "Icosphere")):
            if o.name.lower().startswith("superhero"):
                o.name = "Head and hands" if face["hands"] else "Head"
                bm = bmesh.new(); bm.from_mesh(o.data)
                bmesh.ops.delete(bm, geom=[v for v in bm.verts if not (v.co.z > face["above"] and abs(v.co.x) < 0.13) and not (face["hands"] and v.co.z > 1.2 and abs(v.co.x) > (0.58 if face["hands"] is True else face["hands"]))], context="VERTS")
                bm.to_mesh(o.data); bm.free()
                for x in o.data.materials[0].node_tree.nodes:
                    if x.type == "TEX_IMAGE" and x.image.colorspace_settings.name == "sRGB":
                        x.image = bpy.data.images.load(os.path.join(hero_dir, "T_Superhero_%s_%s.png" % (face["sex"], face.get("tone", "Light"))))
            elif o.name.startswith("Eyebrows"):
                if face["brows"]:
                    m = bpy.data.materials.new("Eyebrows"); m.use_nodes = True
                    next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = tuple(face["brows"]) + (1,)
                    o.data.materials[0] = m
                else:
                    everything.remove(o)
                    bpy.data.objects.remove(o, do_unlink=True)
    everything = [o for o in bpy.data.objects if o.type in ("MESH", "ARMATURE")]
    select(everything)
    bpy.ops.export_scene.gltf(filepath=os.path.join(home, name + ".glb"), export_format="GLB", use_selection=True, export_animations=False, export_yup=True, export_image_format="JPEG", export_jpeg_quality=92)
    for o in made.values():
        if o.data.materials[0] == gear:
            o.data.materials[0] = live
    clean_and_save(os.path.join(home, name + ".blend"))
    open(os.path.join(home, "README.txt"), "w").write(README.format(name=name, line="=" * len(name), slug=slug, tint=TINT, base=base))
    anim = os.path.join(LIBRARY, "Animations")
    if not os.path.exists(anim):
        os.makedirs(anim)
        for f in ("UAL1_Standard.glb", "UAL2_Standard.glb", "LICENSE.txt"):
            shutil.copy2(os.path.join(hero_dir, f), anim)
    print("shelved in", home)


def shelve_set(out, name, sets, tint, glow, readme, spacing=3.2):
    """Put a set of separate pieces (out.glb and its baked textures) in the library.
    sets: [(item name, [mesh names])]; meshes whose names contain "runes" glow."""
    import shutil
    slug = os.path.basename(out)
    home = os.path.join(LIBRARY, name)
    for d in ("Items", "Textures"):
        os.makedirs(os.path.join(home, d), exist_ok=True)
    for m in ("color", "orm", "mask", "normal"):
        shutil.copy2("%s_%s.png" % (out, m), os.path.join(home, "Textures"))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=out + ".glb")
    meshes = {o.name.split(".")[0]: o for o in bpy.data.objects if o.type == "MESH"}
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    plain, live = gear_materials(home, slug, tint)
    for m, title in ((plain, "Stone"), (live, "Stone (colour adjustable)")):
        m.name = title
        for x in m.node_tree.nodes:
            if x.name == "Team colour":
                x.name = x.label = "Stone colour"
    shine = bpy.data.materials.new("Runes"); shine.use_nodes = True
    g = next(x for x in shine.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    g.inputs["Base Color"].default_value = g.inputs["Emission Color"].default_value = tuple(glow) + (1,)
    g.inputs["Emission Strength"].default_value = 4.0
    items = []
    for i, (item, parts) in enumerate(sets):
        obs = []
        for p in parts:
            o = meshes[p]
            o.data.materials.clear()
            o.data.materials.append(shine if "runes" in p else plain)
            obs.append(o)
        o = join(obs)
        o.name = o.data.name = item
        o.location = (0, 0, 0)
        select([o])
        bpy.ops.export_scene.gltf(filepath=os.path.join(home, "Items", item + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=92)
        o.location = ((i % 5) * spacing, -(i // 5) * spacing, 0)      # laid out in rows, facing the viewer
        items.append(o)
    select(items)
    bpy.ops.export_scene.gltf(filepath=os.path.join(home, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=92)
    for o in items:
        for i, m in enumerate(o.data.materials):
            if m == plain:
                o.data.materials[i] = live
    clean_and_save(os.path.join(home, name + ".blend"))
    open(os.path.join(home, "README.txt"), "w").write(readme)
    print("shelved in", home)
