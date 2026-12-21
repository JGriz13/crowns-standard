class_name Hud
extends CanvasLayer
## Battle HUD, built in code: turn bar, command points, unit panel, log, hover info, overlays.

signal end_turn_pressed
signal ability_pressed(id: String)
signal archetype_chosen(id: String)
signal mode_chosen(mode: String)
signal map_chosen(choice: String)
signal restart_pressed
signal roster_pressed(unit_index: int)
signal power_pressed(which: String)  # "command" or "signature"
signal cancel_pressed  # touch screens: stop aiming (right-click or Esc with a mouse)

var _turn_label: Label
var _mp_pips: PipBar
var _ap_pips: PipBar
var _points_owner: Label
var _end_btn: Button
var _end_note: Label
var _end_style: StyleBoxFlat
var _end_color := Color.WHITE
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
var _cmd_box: PanelContainer
var _cmd_portrait: TextureRect
var _cmd_name: Label
var _cmd_buttons := {}
var _foe_box: PanelContainer
var _cancel_btn: Button
var _foe_portrait: TextureRect
var _foe_name: Label
var _foe_lines := {}
var _portraits := {}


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
	_build_end_turn()
	_build_commander()
	_build_enemy_commander()
	_build_cancel()
	_fit_for_touch()
	get_viewport().size_changed.connect(_fit_for_touch)
	_build_overlay()


# --- Public API -----------------------------------------------------------

func update_turn(round_num: int, status: String, color: Color, commander: String) -> void:
	_turn_label.text = "Round %d  -  %s\n%s" % [round_num, status, commander]
	_turn_label.modulate = color.lightened(0.35)


## Show the selected unit's own points. Every unit has its own, refilled each round.
## stride: tiles walked per Movement point (the Rogue's is 2).
func update_points(unit_name: String, mp: int, mp_cap: int, ap: int, ap_cap: int, stride := 1) -> void:
	_points_owner.text = "%s's points" % unit_name
	_mp_pips.title = "MOVEMENT  (1 point = %d tiles)" % stride if stride > 1 else "MOVEMENT"
	_mp_pips.set_values(mp, mp_cap)
	_ap_pips.set_values(ap, ap_cap)


func clear_points() -> void:
	_points_owner.text = "No unit selected"
	_mp_pips.set_values(0, 0)
	_ap_pips.set_values(0, 0)


## The End Turn button. note says what pressing it will do (or why it can't be pressed); color is
## the side whose turn it is. pulse=true makes it glow when the unit has nothing useful left to do.
func set_end_button(label: String, note: String, enabled: bool, pulse: bool, color := Color(0.85, 0.7, 0.35)) -> void:
	_end_btn.text = label
	_end_note.text = note
	_end_btn.disabled = not enabled
	_end_color = color
	_end_pulse = pulse and enabled
	_paint_end(0.0)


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
		_paint_end(0.5 + 0.5 * sin(_t * 5.0))


## Colour the End Turn button: the side's colour when it can be pressed, glowing gold when it should be.
func _paint_end(glow: float) -> void:
	var c := _end_color.darkened(0.25) if not _end_btn.disabled else Color(0.22, 0.23, 0.26)
	_end_style.bg_color = c.lerp(Color(0.95, 0.72, 0.25), glow * 0.75)
	_end_style.border_color = Color(1, 0.92, 0.65, 0.9) if not _end_btn.disabled else Color(1, 1, 1, 0.15)
	_end_btn.add_theme_color_override("font_color", Color.WHITE if not _end_btn.disabled else Color(1, 1, 1, 0.45))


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
The computer plays loosely, makes mistakes and is slow to use its Commander."],
			["hotseat", "Two Players
Take turns on this computer."]]:
		var mode: String = opt[0]
		var b := _button(opt[1], func(): mode_chosen.emit(mode))
		b.custom_minimum_size = Vector2(560, 64)
		_overlay_box.add_child(b)


func show_map_select() -> void:
	_open_overlay("Choose a battlefield", Color(0.9, 0.85, 0.6))
	var opts := [["random", "Surprise me", "A new map in any land."]]
	for id: String in MapGen.BIOMES:
		opts.append([id, MapGen.BIOMES[id]["name"], MapGen.BIOMES[id]["desc"]])
	opts.append(["classic", "The Crossing", "The original hand-made map. Same every time."])
	var cols := GridContainer.new()
	cols.columns = 2
	for o: Array in opts:
		var choice: String = o[0]
		var b := _button("%s\n%s" % [o[1], o[2]], func(): map_chosen.emit(choice))
		b.custom_minimum_size = Vector2(400, 64)
		cols.add_child(b)
	_overlay_box.add_child(cols)


func show_setup(team_name: String, color: Color, map_title := "") -> void:
	_open_overlay("%s: choose your Commander" % team_name, color)
	if map_title != "":
		var again := _button("Battlefield: %s      New map" % map_title, func(): map_chosen.emit("again"))
		again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_overlay_box.add_child(again)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_box.add_child(row)
	for id: String in Catalog.commander_ids():
		row.add_child(_commander_card(id))


## A Commander to pick: portrait, name, and what its two powers do.
func _commander_card(id: String) -> Control:
	var cm: Dictionary = Catalog.COMMANDERS[id]
	var col: Color = cm["color"]
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(300, 640)
	card.pressed.connect(func(): archetype_chosen.emit(id))
	var plain := StyleBoxFlat.new()
	plain.bg_color = Color(0.08, 0.08, 0.1, 0.95)
	plain.border_color = col.darkened(0.2)
	plain.set_border_width_all(2)
	plain.set_corner_radius_all(8)
	var lit: StyleBoxFlat = plain.duplicate()
	lit.border_color = col.lightened(0.3)
	lit.set_border_width_all(4)
	lit.bg_color = col.darkened(0.82)
	card.add_theme_stylebox_override("normal", plain)
	card.add_theme_stylebox_override("hover", lit)
	card.add_theme_stylebox_override("pressed", lit)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	var pic := TextureRect.new()
	pic.texture = portrait(id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = Vector2(280, 300)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)
	v.add_child(_label(cm["name"], 26, col.lightened(0.35)))
	v.add_child(_label(cm["title"], 14, Color(1, 1, 1, 0.6)))
	for which: String in ["command", "signature"]:
		var p: Dictionary = cm[which]
		var when := "every %d rounds" % p["cooldown"] if which == "command" else "once per battle"
		v.add_child(_label("%s  (%s)" % [p["name"], when], 17, Color(1.0, 0.85, 0.5)))
		var d := _label(p["desc"], 14, Color(1, 1, 1, 0.85))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(276, 0)
		v.add_child(d)
	return card


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.modulate = color
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func portrait(id: String) -> Texture2D:
	if not _portraits.has(id):
		var path := "res://assets/ui/commanders/%s.png" % id
		_portraits[id] = load(path) if ResourceLoader.exists(path) else null
	return _portraits[id]


## Your Commander, bottom centre beside End Turn: portrait and the two power buttons.
## info: {} hides it; otherwise id, name, title, color, command, signature, *_state, *_ok, *_why, aiming, acted.
func show_commander(info: Dictionary) -> void:
	_cmd_box.visible = not info.is_empty()
	if info.is_empty():
		return
	_cmd_portrait.texture = portrait(info["id"])
	_cmd_name.text = "%s%s" % [info["name"], "  -  has acted this round" if info["acted"] else ""]
	_cmd_name.modulate = (info["color"] as Color).lightened(0.35)
	for which: String in ["command", "signature"]:
		var b: Button = _cmd_buttons[which]
		var p: Dictionary = info[which]
		b.text = "%s\n%s" % [p["name"], info[which + "_state"]]
		b.disabled = not info[which + "_ok"]
		b.tooltip_text = p["desc"] + ("" if info[which + "_why"] == "" else "\n\n" + info[which + "_why"])
		var st: StyleBoxFlat = b.get_theme_stylebox("normal")
		st.border_color = Color(1, 0.9, 0.5) if info["aiming"] and which == "command" else (info["color"] as Color)


## The opposing Commander, smaller, top right above the roster: what their powers are and when
## they can next use them. Hover a line for the full description.
func show_enemy_commander(info: Dictionary) -> void:
	_foe_box.visible = not info.is_empty()
	if info.is_empty():
		return
	_foe_portrait.texture = portrait(info["id"])
	_foe_name.text = "Enemy: %s%s" % [info["name"], "  (acted)" if info["acted"] else ""]
	_foe_name.modulate = (info["color"] as Color).lightened(0.35)
	for which: String in ["command", "signature"]:
		var l: Label = _foe_lines[which]
		var p: Dictionary = info[which]
		l.text = "%s:  %s" % [p["name"], info[which + "_state"]]
		l.tooltip_text = p["desc"]
		var ready: bool = info[which + "_state"] == "Ready" or info[which + "_state"] == "Once per battle"
		l.modulate = Color(1.0, 0.85, 0.5) if ready else Color(1, 1, 1, 0.55)


## Touch screens only: a Cancel button beside End Turn while aiming an ability or power.
func show_cancel(aiming: bool) -> void:
	_cancel_btn.visible = aiming and DisplayServer.is_touchscreen_available()


func _build_cancel() -> void:
	_cancel_btn = _button("Cancel", func(): cancel_pressed.emit())
	_cancel_btn.custom_minimum_size = Vector2(150, 64)
	_cancel_btn.add_theme_font_size_override("font_size", 24)
	add_child(_cancel_btn)
	_cancel_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 0)
	_cancel_btn.offset_left = 170
	_cancel_btn.offset_right = 320
	_cancel_btn.offset_top = -128
	_cancel_btn.offset_bottom = -64
	_cancel_btn.visible = false


## On small touch screens (phones) everything on screen is drawn larger, so buttons are easy to tap.
func _fit_for_touch() -> void:
	if not DisplayServer.is_touchscreen_available():
		return
	var tall := DisplayServer.window_get_size().y / maxf(1.0, DisplayServer.screen_get_scale())
	get_tree().root.content_scale_factor = 1.5 if tall < 700.0 else 1.0


func _build_enemy_commander() -> void:
	_foe_box = PanelContainer.new()
	add_child(_foe_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_foe_box.add_child(row)
	_foe_portrait = TextureRect.new()
	_foe_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foe_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_foe_portrait.custom_minimum_size = Vector2(64, 80)
	row.add_child(_foe_portrait)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.custom_minimum_size = Vector2(160, 0)
	row.add_child(v)
	_foe_name = Label.new()
	_foe_name.add_theme_font_size_override("font_size", 14)
	v.add_child(_foe_name)
	for which: String in ["command", "signature"]:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 13)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(l)
		_foe_lines[which] = l
	_foe_box.visible = false
	_foe_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	_foe_box.offset_top = 84
	_foe_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN


func _build_commander() -> void:
	_cmd_box = PanelContainer.new()
	add_child(_cmd_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_cmd_box.add_child(row)
	_cmd_portrait = TextureRect.new()
	_cmd_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cmd_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cmd_portrait.custom_minimum_size = Vector2(104, 130)
	_cmd_portrait.tooltip_text = "Your Commander. Once a round, at any point in your turn, they can use one power. It's free: it doesn't use up a unit's turn."
	_cmd_portrait.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_cmd_portrait)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	row.add_child(v)
	_cmd_name = Label.new()
	_cmd_name.add_theme_font_size_override("font_size", 15)
	v.add_child(_cmd_name)
	for which: String in ["command", "signature"]:
		var b := _button("", func(): power_pressed.emit(which))
		b.custom_minimum_size = Vector2(210, 48)
		b.add_theme_font_size_override("font_size", 15)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.13, 0.12, 0.16, 0.95) if which == "command" else Color(0.2, 0.14, 0.08, 0.95)
		st.set_border_width_all(2)
		st.set_corner_radius_all(6)
		st.content_margin_left = 10
		var hover: StyleBoxFlat = st.duplicate()
		hover.bg_color = st.bg_color.lightened(0.15)
		var off: StyleBoxFlat = st.duplicate()
		off.bg_color = Color(0.1, 0.1, 0.11, 0.8)
		off.border_color = Color(1, 1, 1, 0.12)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.add_theme_stylebox_override("disabled", off)
		b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
		v.add_child(b)
		_cmd_buttons[which] = b
	_cmd_box.visible = false
	# Sits just left of the End Turn button.
	_cmd_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 0)
	_cmd_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_cmd_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_cmd_box.offset_right = -170
	_cmd_box.offset_left = _cmd_box.offset_right - _cmd_box.get_combined_minimum_size().x
	_cmd_box.offset_bottom = -40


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

	_points_owner = Label.new()
	row.add_child(_points_owner)
	_mp_pips = PipBar.new("MOVEMENT", Color(0.45, 0.8, 1.0))
	_mp_pips.tooltip_text = "This unit's own Movement. Each tile costs 1 (forest and water 2, +1 per level climbed). Walking further uses its Action Points."
	row.add_child(_mp_pips)
	_ap_pips = PipBar.new("ACTION", Color(1.0, 0.75, 0.35))
	_ap_pips.tooltip_text = "This unit's own Action Points. Abilities cost the AP on their buttons; if it runs short, the rest comes out of its Movement."
	row.add_child(_ap_pips)

	row.add_child(_spacer())


## The End Turn button, big and alone at the bottom centre, with a line saying what it will do.
func _build_end_turn() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.alignment = BoxContainer.ALIGNMENT_END
	add_child(box)
	_end_btn = _button("End Turn", func(): end_turn_pressed.emit())
	_end_btn.tooltip_text = "Finish this unit's turn (Space). If it hasn't done anything yet, it skips this round."
	_end_btn.custom_minimum_size = Vector2(300, 64)
	_end_btn.add_theme_font_size_override("font_size", 28)
	_end_btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_end_btn.add_theme_constant_override("outline_size", 6)
	_end_style = StyleBoxFlat.new()
	_end_style.set_corner_radius_all(10)
	_end_style.set_border_width_all(2)
	_end_style.shadow_color = Color(0, 0, 0, 0.45)
	_end_style.shadow_size = 8
	_end_style.content_margin_left = 24
	_end_style.content_margin_right = 24
	for st in ["normal", "disabled", "pressed", "focus"]:
		_end_btn.add_theme_stylebox_override(st, _end_style)
	var hover: StyleBoxFlat = _end_style.duplicate()
	_end_btn.add_theme_stylebox_override("hover", hover)
	_end_btn.mouse_entered.connect(func(): hover.bg_color = _end_style.bg_color.lightened(0.15); hover.border_color = Color.WHITE)
	box.add_child(_end_btn)
	_end_note = Label.new()
	_end_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_note.add_theme_font_size_override("font_size", 15)
	_end_note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_end_note.add_theme_constant_override("outline_size", 6)
	_end_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_end_note)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 0)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -40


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
	panel.offset_top = 186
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
	help.text = "LMB select / move / target   RMB or Esc cancel   1-4 abilities   Space end turn   Tab next ready unit   WASD pan   Q/E rotate   Wheel zoom"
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
