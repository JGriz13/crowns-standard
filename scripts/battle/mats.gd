class_name Mats
extends RefCounted
## Shared, cached materials for placeholder geometry.

static var _cache := {}


static func color(c: Color, glow := false) -> StandardMaterial3D:
	var key := "s%s%s" % [c.to_html(), glow]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.5
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cache[key] = m
	return m


## Flat unshaded overlay used for tile highlights. Pass cached=false if you will animate it.
static func overlay(c: Color, cached := true, on_top := false) -> StandardMaterial3D:
	var key := "o%s%s" % [c.to_html(), on_top]
	if cached and _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	if on_top:
		# Draw through fog clouds and zone overlays so aiming previews are never hidden.
		m.no_depth_test = true
		m.render_priority = 5
	if cached:
		_cache[key] = m
	return m
