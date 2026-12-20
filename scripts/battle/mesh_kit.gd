class_name MeshKit
extends RefCounted
## Geometry tools for dressing characters: cutting pieces out of skinned meshes (heads, plate
## armour) and building new ones (robes, capes, helmets, weapons) that bend with the skeleton.
##
## Coordinates are the character's rest pose: T-pose, facing +Z, feet at y = 0, about 1.82 tall,
## the character's left at +X.

## Cut out the part of a skinned mesh on the positive side of every plane.
## inflate pushes the surface outward (armour over a body). With rim > 0 the cut edges fold inward
## by that much as a second surface, which gives armour visible thickness and a trim to gild.
static func cut(src: Mesh, planes: Array[Plane], inflate := 0.0, rim := 0.0, surface := 0) -> ArrayMesh:
	var a := src.surface_get_arrays(surface)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var tan: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = PackedInt32Array(a[Mesh.ARRAY_BONES])
	var weights: PackedFloat32Array = PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS])
	var nb := bones.size() / pos.size()
	var out := _Builder.new(nb)
	var edge := _Builder.new(nb)
	for i in range(0, idx.size(), 3):
		# Each polygon corner: [vertex, vertex to blend towards, blend amount, lies on a cut]
		var poly: Array = [[idx[i], idx[i], 0.0, false], [idx[i + 1], idx[i + 1], 0.0, false], [idx[i + 2], idx[i + 2], 0.0, false]]
		var pts: Array = [pos[idx[i]], pos[idx[i + 1]], pos[idx[i + 2]]]
		for p in planes:
			var np := []
			var nv := []
			for k in pts.size():
				var j := (k + 1) % pts.size()
				var da := p.distance_to(pts[k])
				var db := p.distance_to(pts[j])
				if da >= 0.0:
					np.append(pts[k])
					nv.append(poly[k])
				if (da >= 0.0) != (db >= 0.0):
					var t := da / (da - db)
					np.append((pts[k] as Vector3).lerp(pts[j], t))
					nv.append([poly[k][0] if t < 0.5 else poly[j][0], poly[j][0] if t < 0.5 else poly[k][0], t if t < 0.5 else 1.0 - t, true])
			pts = np
			poly = nv
			if pts.size() < 3:
				break
		if pts.size() < 3:
			continue
		var ids := []
		for k in pts.size():
			var v: int = poly[k][0]
			var w: int = poly[k][1]
			var t: float = poly[k][2]
			var n := nrm[v].lerp(nrm[w], t).normalized()
			ids.append([pts[k] + n * inflate, n, uv[v].lerp(uv[w], t), v])
		for k in range(1, pts.size() - 1):
			for q: Array in [ids[0], ids[k], ids[k + 1]]:
				out.add(q[0], q[1], q[2], bones.slice(q[3] * nb, q[3] * nb + nb), weights.slice(q[3] * nb, q[3] * nb + nb),
					tan.slice(q[3] * 4, q[3] * 4 + 4) if not tan.is_empty() else PackedFloat32Array())
		if rim > 0.0:
			for k in pts.size():
				var j := (k + 1) % pts.size()
				if not (poly[k][3] and poly[j][3]):
					continue
				var on_same := false
				for p in planes:
					if absf(p.distance_to(pts[k])) < 0.0005 and absf(p.distance_to(pts[j])) < 0.0005:
						on_same = true
				if not on_same:
					continue
				var A: Array = ids[k]
				var B: Array = ids[j]
				var up: Vector3 = (A[1] + B[1]).normalized()
				# A raised band: up over the outside, then down into the gap.
				var a1: Vector3 = A[0] + A[1] * rim * 0.35
				var b1: Vector3 = B[0] + B[1] * rim * 0.35
				var a2: Vector3 = A[0] - A[1] * rim
				var b2: Vector3 = B[0] - B[1] * rim
				for q: Array in [[a1, A], [a2, A], [b2, B], [a1, A], [b2, B], [b1, B]]:
					edge.add(q[0], up, Vector2(q[0].x, q[0].y), bones.slice(q[1][3] * nb, q[1][3] * nb + nb), weights.slice(q[1][3] * nb, q[1][3] * nb + nb), PackedFloat32Array())
	var m := ArrayMesh.new()
	out.commit(m)
	edge.commit(m)
	return m


## Round off a faceted skinned mesh: weld its normals, then split every triangle in four
## `levels` times, curving the new points outward (Phong tessellation). Rest positions, scaled to
## 0..1 across the bounds, go into UV and UV2 for shaders to paint with.
static func smoothed(src: Mesh, levels: int) -> ArrayMesh:
	var a := src.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bones := PackedInt32Array(a[Mesh.ARRAY_BONES])
	var weights := PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS])
	var nb := bones.size() / pos.size()
	# Weld vertices that share a position.
	var ids := {}
	var P: Array[Vector3] = []
	var W: Array[Dictionary] = []
	var tri := PackedInt32Array()
	for i in idx:
		var key := pos[i].snappedf(0.00001)
		if not ids.has(key):
			ids[key] = P.size()
			P.append(pos[i])
			var w := {}
			for k in nb:
				if weights[i * nb + k] > 0.0:
					w[bones[i * nb + k]] = weights[i * nb + k]
			W.append(w)
		tri.append(ids[key])
	for level in levels + 1:
		var N: Array[Vector3] = []
		N.resize(P.size())
		N.fill(Vector3.ZERO)
		for t in range(0, tri.size(), 3):
			var f := (P[tri[t + 2]] - P[tri[t]]).cross(P[tri[t + 1]] - P[tri[t]])
			for k in 3:
				N[tri[t + k]] += f
		for i in N.size():
			N[i] = N[i].normalized()
		if level == levels:
			return _skinned(P, N, W, tri, src.get_aabb(), nb)
		var mids := {}
		var out := PackedInt32Array()
		for t in range(0, tri.size(), 3):
			var m := []
			for k in 3:
				var i := tri[t + k]
				var j := tri[t + (k + 1) % 3]
				var key := Vector2i(mini(i, j), maxi(i, j))
				if not mids.has(key):
					mids[key] = P.size()
					var p := (P[i] + P[j]) / 2.0
					var bulge := (p - N[i] * (p - P[i]).dot(N[i]) + p - N[j] * (p - P[j]).dot(N[j])) / 2.0
					P.append(p.lerp(bulge, 0.65))
					var w := {}
					for b in W[i]:
						w[b] = w.get(b, 0.0) + W[i][b] / 2.0
					for b in W[j]:
						w[b] = w.get(b, 0.0) + W[j][b] / 2.0
					W.append(w)
				m.append(mids[key])
			out.append_array([tri[t], m[0], m[2], m[0], tri[t + 1], m[1], m[2], m[1], tri[t + 2], m[0], m[1], m[2]])
		tri = out
	return null


static func _skinned(P: Array[Vector3], N: Array[Vector3], W: Array[Dictionary], tri: PackedInt32Array, box: AABB, nb: int) -> ArrayMesh:
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in P.size():
		var r := (P[i] - box.position) / box.size
		uv.append(Vector2(r.x, r.y))
		uv2.append(Vector2(r.z, 0))
		var keys := W[i].keys()
		keys.sort_custom(func(x: int, y: int) -> bool: return W[i][x] > W[i][y])
		var sum := 0.0
		for k in mini(nb, keys.size()):
			sum += W[i][keys[k]]
		for k in nb:
			bones.append(keys[k] if k < keys.size() else 0)
			weights.append(W[i][keys[k]] / sum if k < keys.size() else 0.0)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array(P)
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array(N)
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = weights
	a[Mesh.ARRAY_INDEX] = tri
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, _flags(nb))
	return m


static func bind(skin: Skin, bone: String) -> int:
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == bone:
			return i
	return 0


static func _flags(nb: int) -> int:
	return Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if nb == 8 else 0


# --- New surfaces ---------------------------------------------------------

## A grid surface. at(u, v) -> position, both 0..1. weigh(position, u, v) -> {bone name: weight};
## leave it out for rigid props that aren't skinned.
static func sheet(cols: int, rows: int, at: Callable, skin: Skin = null, weigh := Callable()) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows + 1:
		for c in cols + 1:
			var u := float(c) / cols
			var v := float(r) / rows
			var p: Vector3 = at.call(u, v)
			st.set_uv(Vector2(u, v))
			if skin != null:
				var w: Dictionary = weigh.call(p, u, v)
				var bi := PackedInt32Array()
				var wt := PackedFloat32Array()
				for k: String in w:
					if bi.size() < 4:
						bi.append(bind(skin, k))
						wt.append(w[k])
				while bi.size() < 4:
					bi.append(0)
					wt.append(0.0)
				st.set_bones(bi)
				st.set_weights(wt)
			st.add_vertex(p)
	var n := cols + 1
	for r in rows:
		for c in cols:
			var i := r * n + c
			for k in [i, i + 1, i + n, i + 1, i + n + 1, i + n]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## Spin a profile of (radius, height) points around Y. squash scales depth, bump(angle, v) adds
## to the radius, bend(point, v) reshapes the finished position.
static func lathe(profile: Array, segs := 24, squash := 1.0, bump := Callable(), bend := Callable(),
		skin: Skin = null, weigh := Callable()) -> ArrayMesh:
	return sheet(segs, (profile.size() - 1) * 3, func(u: float, v: float) -> Vector3:
		var k := v * (profile.size() - 1)
		var i := mini(int(k), profile.size() - 2)
		var pr: Vector2 = (profile[i] as Vector2).lerp(profile[i + 1], k - i)
		var ang := -u * TAU
		var rad: float = pr.x + (bump.call(ang, v) if bump.is_valid() else 0.0)
		var p := Vector3(sin(ang) * rad, pr.y, cos(ang) * rad * squash)
		return bend.call(p, v) if bend.is_valid() else p, skin, weigh)


## A round tube through points, with a radius at each.
static func tube(points: Array, radii: Array, segs := 8) -> ArrayMesh:
	return sheet(segs, points.size() - 1, func(u: float, v: float) -> Vector3:
		var i := int(round(v * (points.size() - 1)))
		var dir: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP).normalized()
		return points[i] + side.rotated(dir, -u * TAU) * radii[i])


class _Builder:
	var nb: int
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector2Array()
	var g := PackedFloat32Array()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()

	func _init(bones_per_vertex: int) -> void:
		nb = bones_per_vertex

	func add(pos: Vector3, nrm: Vector3, uv: Vector2, bones: PackedInt32Array, weights: PackedFloat32Array, tangent: PackedFloat32Array) -> void:
		p.append(pos)
		n.append(nrm)
		t.append(uv)
		g.append_array(tangent)
		b.append_array(bones)
		w.append_array(weights)

	func commit(m: ArrayMesh) -> void:
		if p.is_empty():
			return
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = t
		if g.size() == p.size() * 4:
			a[Mesh.ARRAY_TANGENT] = g
		a[Mesh.ARRAY_BONES] = b
		a[Mesh.ARRAY_WEIGHTS] = w
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, MeshKit._flags(nb))
