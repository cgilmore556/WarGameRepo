extends CanvasLayer

var battlefield: Node
var funds_label: Label
var units_label: Label
var diff_label: Label
var mute_btn: Button
var pause_btn: Button
var edge_btn: Button
var sel_name: Label
var sel_hp: ProgressBar
var sel_info: Label
var cmd_box: HBoxContainer
var build_box: VBoxContainer
var unit_box: VBoxContainer
var tabs: TabContainer
var minimap: MinimapView
var end_panel: PanelContainer
var pause_panel: PanelContainer
var tooltip: Label
var queue_label: Label
var train_bar: ProgressBar
var unit_buttons: Dictionary = {}
var build_buttons: Dictionary = {}

func setup(battle: Node) -> void:
	battlefield = battle
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()

func _panel_style(accent: Color = Color(0.72, 0.58, 0.28, 0.95)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.1, 0.92)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	return sb

func _apply_panel(panel: PanelContainer, accent: Color = Color(0.72, 0.58, 0.28, 0.95)) -> void:
	panel.add_theme_stylebox_override("panel", _panel_style(accent))

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 56
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel(top, Color(0.55, 0.62, 0.42, 0.95))
	root.add_child(top)
	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 14)
	top.add_child(top_h)
	funds_label = _label("FUNDS  $0", 20)
	units_label = _label("UNITS  0", 18)
	diff_label = _label("EASY", 18)
	top_h.add_child(funds_label)
	top_h.add_child(units_label)
	top_h.add_child(diff_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(spacer)
	edge_btn = _btn("Edge Pan: Off", _on_edge_pan)
	mute_btn = _btn("Mute", _on_mute)
	pause_btn = _btn("Pause", _on_pause)
	top_h.add_child(edge_btn)
	top_h.add_child(mute_btn)
	top_h.add_child(pause_btn)
	top_h.add_child(_btn("Restart", func(): battlefield.restart()))
	top_h.add_child(_btn("Menu", func(): battlefield.to_menu()))

	minimap = MinimapView.new()
	minimap.setup(battlefield)
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.offset_left = 12
	minimap.offset_top = -236
	minimap.offset_right = 232
	minimap.offset_bottom = -12
	root.add_child(minimap)

	var sel := PanelContainer.new()
	sel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sel.offset_left = -280
	sel.offset_right = 280
	sel.offset_top = -176
	sel.offset_bottom = -12
	sel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel(sel)
	root.add_child(sel)
	var sel_v := VBoxContainer.new()
	sel_v.add_theme_constant_override("separation", 6)
	sel.add_child(sel_v)
	sel_name = _label("No selection", 20)
	sel_hp = ProgressBar.new()
	sel_hp.min_value = 0
	sel_hp.max_value = 100
	sel_hp.value = 0
	sel_hp.custom_minimum_size = Vector2(0, 16)
	sel_hp.show_percentage = false
	_style_bar(sel_hp, Color(0.28, 0.72, 0.42))
	sel_info = _label("Select a unit or building.", 14)
	cmd_box = HBoxContainer.new()
	sel_v.add_child(sel_name)
	sel_v.add_child(sel_hp)
	sel_v.add_child(sel_info)
	sel_v.add_child(cmd_box)
	cmd_box.add_child(_btn("Attack-Move", func(): battlefield.attack_move_armed = true))
	cmd_box.add_child(_btn("Stop", func():
		for u in battlefield.selected_units:
			if is_instance_valid(u):
				u.stop()
	))
	cmd_box.add_child(_btn("HQ", func():
		if battlefield.player_hq and is_instance_valid(battlefield.player_hq):
			battlefield.camera_rig.snap_to(battlefield.player_hq.global_position)
	))
	cmd_box.add_child(_btn("Deselect", func():
		if battlefield and battlefield.has_method("clear_selection"):
			battlefield.clear_selection()
	))

	var build_panel := PanelContainer.new()
	build_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	build_panel.offset_left = -312
	build_panel.offset_top = -368
	build_panel.offset_right = -12
	build_panel.offset_bottom = -12
	build_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel(build_panel, Color(0.38, 0.52, 0.68, 0.95))
	root.add_child(build_panel)
	var build_v := VBoxContainer.new()
	build_v.add_theme_constant_override("separation", 6)
	build_panel.add_child(build_v)
	queue_label = _label("Production idle", 13)
	train_bar = ProgressBar.new()
	train_bar.min_value = 0
	train_bar.max_value = 1
	train_bar.value = 0
	train_bar.custom_minimum_size = Vector2(0, 12)
	train_bar.show_percentage = false
	_style_bar(train_bar, Color(0.35, 0.7, 0.95))
	build_v.add_child(queue_label)
	build_v.add_child(train_bar)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	build_v.add_child(tabs)
	build_box = VBoxContainer.new()
	build_box.name = "Buildings"
	unit_box = VBoxContainer.new()
	unit_box.name = "Units"
	tabs.add_child(build_box)
	tabs.add_child(unit_box)
	_add_build_btn("Supply Depot", 400, BuildingActor.Kind.DEPOT, "Drop-off for harvesters. Spawns a free harvester.")
	_add_build_btn("Barracks", 350, BuildingActor.Kind.BARRACKS, "Trains infantry squads.")
	_add_build_btn("War Factory", 800, BuildingActor.Kind.FACTORY, "Builds tanks, rocket artillery, Apaches, harvesters.")
	_add_unit_btn("Infantry Squad", 120, UnitActor.Kind.INFANTRY, "Cheap squad. Strong vs infantry and light targets.")
	_add_unit_btn("Main Battle Tank", 500, UnitActor.Kind.TANK, "Heavy armor with rotating turret.")
	_add_unit_btn("Rocket Artillery", 420, UnitActor.Kind.ROCKET, "Long-range rockets vs buildings and clusters.")
	_add_unit_btn("Apache Helicopter", 650, UnitActor.Kind.APACHE, "Flying gunship. Ignores terrain bottlenecks.")
	_add_unit_btn("Supply Harvester", 300, UnitActor.Kind.HARVESTER, "Gathers funds from supply fields.")

	tooltip = _label("Left/Right-click ground: Move | Click enemy: Attack | Drag: Box Select | Esc: Deselect", 13)
	tooltip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tooltip.offset_top = -28
	tooltip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(tooltip)

	end_panel = PanelContainer.new()
	end_panel.visible = false
	end_panel.set_anchors_preset(Control.PRESET_CENTER)
	end_panel.offset_left = -250
	end_panel.offset_right = 250
	end_panel.offset_top = -190
	end_panel.offset_bottom = 190
	_apply_panel(end_panel)
	root.add_child(end_panel)

	pause_panel = PanelContainer.new()
	pause_panel.visible = false
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.offset_left = -280
	pause_panel.offset_right = 280
	pause_panel.offset_top = -230
	pause_panel.offset_bottom = 230
	pause_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel(pause_panel, Color(0.78, 0.62, 0.28, 0.98))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	pause_panel.add_child(pv)
	var pl := _label("PAUSED", 28)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(pl)
	var hint := _label("WASD / Arrows pan   ·   Wheel zoom   ·   MMB drag\nQ / E rotate   ·   Alt+drag orbit   ·   R / Home reset\nLeft/Right-click ground: Move | Click enemy: Attack | Drag: Box Select | Esc: Deselect\nA attack-move   ·   S stop   ·   Space snap HQ   ·   Esc with no selection pauses", 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(hint)
	pv.add_child(_btn("Toggle Edge Pan", _on_edge_pan))
	pv.add_child(_btn("Resume", _on_pause))
	root.add_child(pause_panel)

func _add_build_btn(text: String, cost: int, kind: int, tip: String) -> void:
	var b := _btn("%s    $%d" % [text, cost], func(): battlefield.begin_place(kind))
	b.tooltip_text = tip
	b.mouse_entered.connect(func(): tooltip.text = tip)
	build_box.add_child(b)
	build_buttons[kind] = b

func _add_unit_btn(text: String, cost: int, kind: int, tip: String) -> void:
	var b := _btn("%s    $%d" % [text, cost], func(): battlefield.train_from_selection(kind))
	b.tooltip_text = tip
	b.mouse_entered.connect(func(): tooltip.text = tip)
	unit_box.add_child(b)
	unit_buttons[kind] = b

func refresh() -> void:
	if battlefield == null or not is_instance_valid(battlefield):
		return
	funds_label.text = "FUNDS  $%d" % GameState.player_funds
	var count := 0
	for n in get_tree().get_nodes_in_group("team_%d" % GameState.Team.PLAYER):
		if is_instance_valid(n) and n is UnitActor:
			count += 1
	units_label.text = "UNITS  %d" % count
	diff_label.text = GameState.difficulty_name().to_upper()
	mute_btn.text = "Unmute" if GameState.muted else "Mute"
	edge_btn.text = "Edge Pan: On" if GameState.edge_pan_enabled else "Edge Pan: Off"
	_refresh_production()
	if battlefield.selected_units.size() == 1 and is_instance_valid(battlefield.selected_units[0]):
		var u: UnitActor = battlefield.selected_units[0]
		sel_name.text = u.display_name
		sel_hp.max_value = u.max_hp
		sel_hp.value = u.hp
		sel_info.text = "HP %d / %d   ·   Click ground to move, enemy to attack" % [int(u.hp), int(u.max_hp)]
	elif battlefield.selected_units.size() > 1:
		sel_name.text = "%d units selected" % battlefield.selected_units.size()
		sel_hp.value = 0
		sel_info.text = "Left/Right-click ground: Move | Click enemy: Attack | Esc: Deselect"
	elif battlefield.selected_building and is_instance_valid(battlefield.selected_building):
		var bld: BuildingActor = battlefield.selected_building
		sel_name.text = bld.display_name
		sel_hp.max_value = bld.max_hp
		sel_hp.value = bld.hp
		var q := bld.queue.size()
		sel_info.text = "HP %d / %d   Queue: %d" % [int(bld.hp), int(bld.max_hp), q]
	elif battlefield.inspected and is_instance_valid(battlefield.inspected):
		var foe = battlefield.inspected
		sel_name.text = str(foe.get("display_name"))
		sel_hp.max_value = float(foe.get("max_hp"))
		sel_hp.value = float(foe.get("hp"))
		sel_info.text = "Enemy  HP %d / %d" % [int(foe.get("hp")), int(foe.get("max_hp"))]
	else:
		sel_name.text = "No selection"
		sel_hp.value = 0
		sel_info.text = "Left/Right-click ground: Move | Click enemy: Attack | Drag: Box Select | Esc: Deselect"

func _refresh_production() -> void:
	var bld: BuildingActor = battlefield.selected_building
	if bld == null or not is_instance_valid(bld):
		queue_label.text = "Select a production building"
		train_bar.value = 0
		return
	if bld.constructing:
		queue_label.text = "Constructing %s" % bld.display_name
		train_bar.value = bld.build_progress
		return
	if bld.queue.is_empty():
		queue_label.text = "%s idle" % bld.display_name
		train_bar.value = 0
		return
	var total: float = float(bld.queue[0]["time"])
	var done := 1.0 - clampf(bld.train_left / maxf(total, 0.01), 0.0, 1.0)
	queue_label.text = "Training  ·  queue %d" % bld.queue.size()
	train_bar.value = done

func show_end(won: bool) -> void:
	end_panel.visible = true
	for c in end_panel.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	end_panel.add_child(v)
	var title := _label("VICTORY" if won else "DEFEAT", 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var s: Dictionary = GameState.stats
	v.add_child(_label("Time: %ds" % int(s["match_time"]), 16))
	v.add_child(_label("Units trained: %d" % int(s["player_units_trained"]), 16))
	v.add_child(_label("Enemy units destroyed: %d" % int(s["enemy_units_lost"]), 16))
	v.add_child(_label("Units lost: %d" % int(s["player_units_lost"]), 16))
	v.add_child(_label("Supplies harvested: %d" % int(s["supplies_harvested"]), 16))
	v.add_child(_btn("Play Again", func(): battlefield.restart()))
	v.add_child(_btn("Main Menu", func(): battlefield.to_menu()))

func set_paused(v: bool) -> void:
	pause_panel.visible = v
	pause_btn.text = "Resume" if v else "Pause"

func _on_mute() -> void:
	AudioManager.toggle_mute()

func _on_pause() -> void:
	battlefield._toggle_pause()

func _on_edge_pan() -> void:
	var enabled := not GameState.edge_pan_enabled
	GameState.edge_pan_enabled = enabled
	if battlefield and battlefield.camera_rig:
		battlefield.camera_rig.set_edge_pan(enabled)

func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.9, 0.88, 0.8))
	return l

func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 34)
	b.pressed.connect(cb)
	b.pressed.connect(func(): AudioManager.play("click", -8.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.14, 0.16, 0.18, 0.96)
	normal.border_color = Color(0.42, 0.46, 0.4, 0.9)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.2, 0.24, 0.22, 0.98)
	hover.border_color = Color(0.78, 0.64, 0.3, 1)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.1, 0.12, 0.12, 1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_color_override("font_color", Color(0.9, 0.88, 0.8))
	b.add_theme_color_override("font_hover_color", Color(0.98, 0.92, 0.7))
	return b

func _style_bar(bar: ProgressBar, fill: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.09, 0.95)
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
