class_name UnitBar
extends Control
## Screen-space health plate that follows a unit: team-coloured frame, HP fill that shifts
## green -> amber -> red, a cyan segment for Arcane Shield, and the name and statuses above it.
## Drawn in 2D so it stays crisp and readable at every zoom level.

const W := 64.0
const H := 9.0

var team_color := Color.WHITE
var unit_name := ""
var hp := 1
var max_hp := 1
var shield := 0
var statuses := PackedStringArray()
var dimmed := false
var active := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(W + 4, 34)
	pivot_offset = size / 2.0


func set_values(p_hp: int, p_max: int, p_shield: int, p_statuses: PackedStringArray) -> void:
	hp = p_hp
	max_hp = p_max
	shield = p_shield
	statuses = p_statuses
	queue_redraw()


func set_look(p_dimmed: bool, p_active: bool) -> void:
	if p_dimmed != dimmed or p_active != active:
		dimmed = p_dimmed
		active = p_active
		modulate = Color(1, 1, 1, 0.55) if dimmed else Color.WHITE
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var top := 18.0
	var frame := Rect2(1, top, W + 2, H + 2)
	draw_rect(frame.grow(1), Color(0, 0, 0, 0.75))
	draw_rect(frame, team_color.lightened(0.25) if active else team_color.darkened(0.1))
	var inner := Rect2(2, top + 1, W, H)
	draw_rect(inner, Color(0.08, 0.08, 0.1))
	var f := clampf(float(hp) / max_hp, 0.0, 1.0)
	var fill := Color(0.35, 0.85, 0.35).lerp(Color(0.95, 0.75, 0.2), clampf((0.6 - f) / 0.3, 0, 1))
	fill = fill.lerp(Color(0.9, 0.2, 0.15), clampf((0.3 - f) / 0.3, 0, 1))
	draw_rect(Rect2(inner.position, Vector2(W * f, H)), fill)
	if shield > 0:
		var sw := minf(W, W * float(shield) / max_hp)
		draw_rect(Rect2(inner.position + Vector2(0, H - 3), Vector2(sw, 3)), Color(0.45, 0.85, 1.0))
	# Tick marks every 5 HP make damage easy to count at a glance.
	var step := 5
	var t := step
	while t < max_hp:
		var x := inner.position.x + W * float(t) / max_hp
		draw_line(Vector2(x, top + 1), Vector2(x, top + 1 + H), Color(0, 0, 0, 0.45), 1.0)
		t += step
	var label := "%s  %d" % [unit_name, hp]
	if dimmed:
		label += "  (done)"
	elif active:
		label = "> %s <" % label
	var fs := 12
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2((size.x - tw) / 2.0, top - 4)
	draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85))
	draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if not statuses.is_empty():
		var st := ", ".join(statuses)
		var sw2 := font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var p2 := Vector2((size.x - sw2) / 2.0, top + H + 14)
		draw_string_outline(font, p2, st, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0, 0, 0, 0.85))
		draw_string(font, p2, st, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.9, 0.55))
