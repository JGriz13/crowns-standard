class_name PipBar
extends Control
## A labelled row of pips for a unit's points: filled pips are points left this round,
## hollow pips are points already spent. Can flash red to say "you're out of these".

var title := ""
var color := Color.WHITE
var value := 0
var capacity := 0
var _warn := 0.0


func _init(p_title: String, p_color: Color) -> void:
	title = p_title
	color = p_color
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(230, 40)


func set_values(p_value: int, p_capacity: int) -> void:
	value = p_value
	capacity = maxi(p_capacity, p_value)
	queue_redraw()


## Pulse red for a moment, e.g. when the player tries to move somewhere it can't reach.
func warn() -> void:
	_warn = 1.0
	set_process(true)


func _process(delta: float) -> void:
	_warn = maxf(0.0, _warn - delta * 0.8)
	queue_redraw()
	if _warn <= 0.0:
		set_process(false)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var c := color.lerp(Color(1, 0.25, 0.2), _warn * (0.5 + 0.5 * sin(_warn * 30.0)))
	draw_string(font, Vector2(0, 15), "%s  %d" % [title, value] if capacity > 0 else title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c)
	var x := 0.0
	var pip := Vector2(12, 12)
	for i in capacity:
		var r := Rect2(Vector2(x, 22), pip)
		if i < value:
			draw_rect(r, c)
		else:
			draw_rect(r, Color(c, 0.35), false, 1.5)
		x += pip.x + 4
		if (i + 1) % 5 == 0:
			x += 4  # small gap every five pips makes counting easy
