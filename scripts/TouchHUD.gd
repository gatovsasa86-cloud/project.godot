extends CanvasLayer

signal fire_pressed(active: bool)
signal switch_weapon_pressed
signal reload_pressed
signal spawn_one_pressed
signal spawn_wave_pressed
signal clear_arena_pressed

var root_ui: Control
var joy_outer: Panel
var joy_knob: Panel
var hit_marker: Label
var weapon_label: Label
var stats_label: Label
var dismember_count: int = 0

func _ready() -> void:
	_build_hud()

func _build_hud() -> void:
	root_ui = Control.new()
	root_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ui)

	# Crosshair
	var center_holder := Control.new()
	center_holder.set_anchors_preset(Control.PRESET_CENTER)
	center_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(center_holder)

	var offsets := [
		Vector2(-14, -1.5), Vector2(6, -1.5),
		Vector2(-1.5, -14), Vector2(-1.5, 6)
	]
	var sizes := [
		Vector2(8, 3), Vector2(8, 3),
		Vector2(3, 8), Vector2(3, 8)
	]
	for i in range(4):
		var line := ColorRect.new()
		line.color = Color(0.95, 0.95, 0.95, 0.85)
		line.position = offsets[i]
		line.size = sizes[i]
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center_holder.add_child(line)

	hit_marker = Label.new()
	hit_marker.text = "X"
	hit_marker.add_theme_font_size_override("font_size", 28)
	hit_marker.add_theme_color_override("font_color", Color(1.0, 0.1, 0.1))
	hit_marker.modulate.a = 0.0
	hit_marker.position = Vector2(-10, -20)
	hit_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_holder.add_child(hit_marker)

	# Virtual Joystick
	joy_outer = Panel.new()
	joy_outer.size = Vector2(130, 130)
	joy_outer.position = Vector2(55, 520)
	joy_outer.modulate = Color(1, 1, 1, 0.35)
	joy_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(joy_outer)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(54, 54)
	joy_knob.position = Vector2(38, 38)
	joy_knob.modulate = Color(0.9, 0.15, 0.15, 0.85)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_outer.add_child(joy_knob)

	# Top-left Info
	var info_box := VBoxContainer.new()
	info_box.position = Vector2(24, 18)
	info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(info_box)

	weapon_label = Label.new()
	weapon_label.text = "GLOCK-17  |  17 / 17"
	weapon_label.add_theme_font_size_override("font_size", 24)
	weapon_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	info_box.add_child(weapon_label)

	stats_label = Label.new()
	stats_label.text = "ОТОРВАНО КОНЕЧНОСТЕЙ: 0"
	stats_label.add_theme_font_size_override("font_size", 18)
	stats_label.add_theme_color_override("font_color", Color(0.92, 0.18, 0.18))
	info_box.add_child(stats_label)

	# Top-right Spawn Buttons
	var top_right := HBoxContainer.new()
	top_right.anchor_left = 1.0
	top_right.anchor_right = 1.0
	top_right.offset_left = -435
	top_right.offset_right = -20
	top_right.offset_top = 18
	top_right.offset_bottom = 72
	top_right.add_theme_constant_override("separation", 10)
	root_ui.add_child(top_right)

	var btn_spawn1 := _make_button("+ МАНЕКЕН", Vector2(135, 52), Color(0.22, 0.22, 0.26))
	btn_spawn1.pressed.connect(func(): spawn_one_pressed.emit())
	top_right.add_child(btn_spawn1)

	var btn_spawn3 := _make_button("+3 ТОЛПА", Vector2(125, 52), Color(0.45, 0.08, 0.08))
	btn_spawn3.pressed.connect(func(): spawn_wave_pressed.emit())
	top_right.add_child(btn_spawn3)

	var btn_clear := _make_button("ОЧИСТИТЬ", Vector2(130, 52), Color(0.16, 0.16, 0.18))
	btn_clear.pressed.connect(func(): clear_arena_pressed.emit())
	top_right.add_child(btn_clear)

	# Bottom-right Controls
	var fire_btn := _make_button("ОГОНЬ", Vector2(165, 165), Color(0.75, 0.06, 0.06))
	fire_btn.anchor_left = 1.0
	fire_btn.anchor_right = 1.0
	fire_btn.anchor_top = 1.0
	fire_btn.anchor_bottom = 1.0
	fire_btn.offset_left = -205
	fire_btn.offset_right = -40
	fire_btn.offset_top = -205
	fire_btn.offset_bottom = -40
	fire_btn.add_theme_font_size_override("font_size", 26)
	fire_btn.button_down.connect(func(): fire_pressed.emit(true))
	fire_btn.button_up.connect(func(): fire_pressed.emit(false))
	root_ui.add_child(fire_btn)

	var switch_btn := _make_button("СМЕНА\nОРУЖИЯ", Vector2(125, 76), Color(0.20, 0.22, 0.28))
	switch_btn.anchor_left = 1.0
	switch_btn.anchor_right = 1.0
	switch_btn.anchor_top = 1.0
	switch_btn.anchor_bottom = 1.0
	switch_btn.offset_left = -350
	switch_btn.offset_right = -225
	switch_btn.offset_top = -116
	switch_btn.offset_bottom = -40
	switch_btn.pressed.connect(func(): switch_weapon_pressed.emit())
	root_ui.add_child(switch_btn)

	var reload_btn := _make_button("ПЕРЕЗАРЯДКА", Vector2(125, 68), Color(0.18, 0.18, 0.22))
	reload_btn.anchor_left = 1.0
	reload_btn.anchor_right = 1.0
	reload_btn.anchor_top = 1.0
	reload_btn.anchor_bottom = 1.0
	reload_btn.offset_left = -350
	reload_btn.offset_right = -225
	reload_btn.offset_top = -200
	reload_btn.offset_bottom = -132
	reload_btn.pressed.connect(func(): reload_pressed.emit())
	root_ui.add_child(reload_btn)

func _make_button(label_text: String, btn_size: Vector2, bg_color: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = btn_size
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 16)

	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.corner_radius_top_left = 14
	sb.corner_radius_top_right = 14
	sb.corner_radius_bottom_left = 14
	sb.corner_radius_bottom_right = 14
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(1, 1, 1, 0.22)
	btn.add_theme_stylebox_override("normal", sb)

	var sb_pressed := sb.duplicate()
	sb_pressed.bg_color = bg_color.lightened(0.25)
	btn.add_theme_stylebox_override("pressed", sb_pressed)
	btn.add_theme_stylebox_override("hover", sb)
	return btn

func update_joystick(active: bool, origin: Vector2, current: Vector2) -> void:
	if active:
		joy_outer.position = origin - joy_outer.size * 0.5
		joy_outer.modulate = Color(1, 1, 1, 0.65)
		var local_offset := current - origin
		joy_knob.position = (joy_outer.size - joy_knob.size) * 0.5 + local_offset
	else:
		joy_outer.modulate = Color(1, 1, 1, 0.25)
		joy_knob.position = (joy_outer.size - joy_knob.size) * 0.5

func update_weapon_text(w_name: String, ammo: int, max_ammo: int) -> void:
	weapon_label.text = "%s  |  %d / %d" % [w_name, ammo, max_ammo]

func flash_hit(is_dismember: bool) -> void:
	hit_marker.add_theme_color_override("font_color", Color(1.0, 0.05, 0.05) if is_dismember else Color(1.0, 0.85, 0.2))
	hit_marker.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(hit_marker, "modulate:a", 0.0, 0.22)

	if is_dismember:
		dismember_count += 1
		stats_label.text = "ОТОРВАНО КОНЕЧНОСТЕЙ: %d" % dismember_count
