class_name Hud
extends CanvasLayer
## Battle HUD, built in code: turn bar, command points, unit panel, log, hover info, overlays.

signal end_turn_pressed
signal ability_pressed(id: String)
signal shift_points(to_movement: bool)
signal archetype_chosen(id: String)
signal mode_chosen(mode: String)
signal restart_pressed
signal roster_pressed(unit_index: int)

var _turn_label: Label
var _mp_pips: PipBar
var _ap_pips: PipBar
var _to_mp: Button
var _to_ap: Button
var _end_btn: Button
var _end_pulse := false
var _t := 0.0
var _banner: Label
var _roster: VBoxContainer
var _unit_panel: PanelContainer
var _unit_info: Label
var _abilities: VBoxContainer
var _log: RichTextLabel
var _hover_panel: PanelContainer
var _hover: Label
var _overlay: ColorRect
var _overlay_box: VBoxContainer


var _bars_layer: Control


func _ready() -> void:
	# Unit health plates go in their own layer underneath every panel.
	_bars_layer = Control.new()
	_bars_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bars_layer)
	_bars_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top_bar()
	_build_banner()
	_build_roster()
	_build_unit_panel()
	_build_log()
	_build_hover()
	_build_help()
	_build_overlay()


# --- Public API -----------------------------------------------------------

func update_turn(round_num: int, status: String, color: Color, commander: String, mp: int, ap: int,
		mp_cap := 0, ap_cap := 0) -> void:
	_turn_label.text = "Round %d  -  %s\n%s" % [round_num, status, commander]
	_turn_label.modulate = color.lightened(0.35)
	_mp_pips.set_values(mp, mp_cap)
	_ap_pips.set_values(ap, ap_cap)
	_to_mp.disabled = ap <= 0
	_to_ap.disabled = mp <= 0


## The End button says what it will do: hold an untouched unit, or finish the current one.
## pulse=true makes it throb when the active unit has nothing useful left to do.
func set_end_button(label: String, enabled: bool, pulse: bool) -> void:
	_end_btn.text = label
	_end_btn.disabled = not enabled
	_end_pulse = pulse and enabled
	if not _end_pulse:
		_end_btn.modulate = Color.WHITE


func warn_movement() -> void:
	_mp_pips.warn()


## A short message across the top of the board ("Your move", "Round 3", "Crimson is acting").
func show_banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.modulate = Color(color.lightened(0.3), 1.0)
	var tw := _banner.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)


## entries: Array of {name, hp, max_hp, team_color, state ("ready"|"active"|"done"), clickable}
func update_roster(teams: Array) -> void:
	for c in _roster.get_children():
		c.queue_free()
	for side: Dictionary in teams:
		var head := Label.new()
		head.text = side["title"]
		head.modulate = side["color"].lightened(0.3)
		head.add_theme_font_size_override("font_size", 14)
		_roster.add_child(head)
		for e: Dictionary in side["units"]:
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 13)
			var tag: String = {"ready": "READY", "active": "ACTIVE", "done": "done"}[e["state"]]
			b.text = "%-9s %2d/%-2d  %s" % [e["name"], e["hp"], e["max_hp"], tag]
			match e["state"]:
				"active":
					b.modulate = Color(1.0, 0.85, 0.35)
				"done":
					b.modulate = Color(1, 1, 1, 0.45)
			# Rows you can't pick right now are display-only (not greyed out, which would read as "done").
			if e["clickable"]:
				var idx: int = e["index"]
				b.pressed.connect(func(): roster_pressed.emit(idx))
				b.tooltip_text = "Select this unit"
			else:
				b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_roster.add_child(b)


func _process(delta: float) -> void:
	_t += delta
	if _end_pulse and _end_btn:
		_end_btn.modulate = Color(1.0, 0.85, 0.4).lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 6.0))


## abilities: Array of {id, label, tooltip, enabled, active}. Empty info hides the panel.
func show_unit(info: String, abilities: Array) -> void:
	_unit_panel.visible = info != ""
	if info == "":
		return
	_unit_info.text = info
	for c in _abilities.get_children():
		c.queue_free()
	for i in abilities.size():
		var a: Dictionary = abilities[i]
		var id: String = a["id"]
		var b := _button("%d   %s" % [i + 1, a["label"]], func(): ability_pressed.emit(id))
		b.tooltip_text = a["tooltip"]
		b.disabled = not a["enabled"]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if a["active"]:
			b.modulate = Color(1.0, 0.85, 0.4)
		_abilities.add_child(b)


func add_unit_bar(unit_name: String, color: Color) -> UnitBar:
	var b := UnitBar.new()
	b.unit_name = unit_name
	b.team_color = color
	_bars_layer.add_child(b)
	return b


func add_log(msg: String) -> void:
	_log.append_text(msg + "\n")


func set_hover(text: String) -> void:
	_hover.text = text
	_hover_panel.visible = text != ""


func show_mode_select() -> void:
	_open_overlay("Crown's Standard", Color(0.9, 0.85, 0.6))
	for opt: Array in [["ai_tactical", "Play vs AI  (Tactical)
The computer reads threats, focuses fire and keeps fragile units out of reach."],
			["ai_greedy", "Play vs AI  (Easy)
The computer grabs whatever looks best right now."],
			["hotseat", "Two Players
Take turns on this computer."]]:
		var mode: String = opt[0]
		var b := _button(opt[1], func(): mode_chosen.emit(mode))
		b.custom_minimum_size = Vector2(560, 64)
		_overlay_box.add_child(b)


func show_setup(team_name: String, color: Color) -> void:
	_open_overlay("%s: choose your Commander" % team_name, color)
	for id: String in Catalog.ARCHETYPES:
		var a: Dictionary = Catalog.ARCHETYPES[id]
		var b := _button("%s\n%s" % [a["name"], a["desc"]], func(): archetype_chosen.emit(id))
		b.custom_minimum_size = Vector2(560, 64)
		_overlay_box.add_child(b)


func show_game_over(text: String, color: Color) -> void:
	_open_overlay(text, color)
	var b := _button("Play Again", func(): restart_pressed.emit())
	b.custom_minimum_size = Vector2(240, 48)
	_overlay_box.add_child(b)


func hide_overlay() -> void:
	_overlay.visible = false


# --- Construction ---------------------------------------------------------

func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b


func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bar.add_child(row)

	_turn_label = Label.new()
	_turn_label.add_theme_font_size_override("font_size", 22)
	row.add_child(_turn_label)
	row.add_child(_spacer())

	_mp_pips = PipBar.new("MOVEMENT", Color(0.45, 0.8, 1.0))
	_mp_pips.tooltip_text = "Movement Points left this round, shared by your whole army. Each tile costs 1 (forest/water 2, +1 per level climbed)."
	row.add_child(_mp_pips)
	var convert := VBoxContainer.new()
	convert.add_theme_constant_override("separation", 2)
	_to_mp = _button("Action -> Move", func(): shift_points.emit(true))
	_to_mp.tooltip_text = "Trade 1 Action Point for 1 Movement Point."
	_to_mp.add_theme_font_size_override("font_size", 12)
	_to_ap = _button("Move -> Action", func(): shift_points.emit(false))
	_to_ap.tooltip_text = "Trade 1 Movement Point for 1 Action Point."
	_to_ap.add_theme_font_size_override("font_size", 12)
	convert.add_child(_to_mp)
	convert.add_child(_to_ap)
	row.add_child(convert)
	_ap_pips = PipBar.new("ACTION", Color(1.0, 0.75, 0.35))
	_ap_pips.tooltip_text = "Action Points left this round, shared by your whole army. Abilities cost the AP shown on their buttons."
	row.add_child(_ap_pips)

	row.add_child(_spacer())
	_end_btn = _button("End Activation", func(): end_turn_pressed.emit())
	_end_btn.tooltip_text = "Finish this unit's activation (Space). With nothing done yet, the selected unit holds for the round."
	_end_btn.custom_minimum_size = Vector2(200, 44)
	_end_btn.add_theme_font_size_override("font_size", 16)
	row.add_child(_end_btn)


func _build_banner() -> void:
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 34)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 92
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.modulate.a = 0.0


func _build_roster() -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	panel.offset_top = 100
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_roster = VBoxContainer.new()
	_roster.add_theme_constant_override("separation", 1)
	_roster.custom_minimum_size = Vector2(230, 0)
	panel.add_child(_roster)


func _spacer() -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _build_unit_panel() -> void:
	_unit_panel = PanelContainer.new()
	add_child(_unit_panel)
	_unit_panel.custom_minimum_size = Vector2(380, 0)
	_unit_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	_unit_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_unit_panel.add_child(v)
	_unit_info = Label.new()
	_unit_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_unit_info.custom_minimum_size = Vector2(360, 0)
	v.add_child(_unit_info)
	_abilities = VBoxContainer.new()
	v.add_child(_abilities)
	_unit_panel.visible = false


func _build_log() -> void:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(440, 220)
	panel.add_child(_log)
	# Re-apply the preset now that the panel has its real minimum size.
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)


func _build_hover() -> void:
	_hover_panel = PanelContainer.new()
	add_child(_hover_panel)
	_hover_panel.position = Vector2(12, 100)
	_hover_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover = Label.new()
	_hover.custom_minimum_size = Vector2(300, 0)
	_hover.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hover_panel.add_child(_hover)
	_hover_panel.visible = false


func _build_help() -> void:
	var help := Label.new()
	help.text = "LMB select / move / target   RMB or Esc cancel   1-4 abilities   Tab next ready unit   WASD pan   Q/E rotate   Wheel zoom"
	help.modulate = Color(1, 1, 1, 0.7)
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 8)
	help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.7)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_box = VBoxContainer.new()
	_overlay_box.add_theme_constant_override("separation", 12)
	center.add_child(_overlay_box)
	_overlay.visible = false


func _open_overlay(title: String, color: Color) -> void:
	for c in _overlay_box.get_children():
		c.queue_free()
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 32)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.modulate = color.lightened(0.35)
	_overlay_box.add_child(t)
	_overlay.visible = true
