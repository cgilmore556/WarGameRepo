extends CanvasLayer

var battlefield: Node
var funds_label: Label
var units_label: Label
var diff_label: Label
var mute_btn: Button
var pause_btn: Button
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

func setup(battle: Node) -> void:
	battlefield = battle
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 52
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(top)
	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 16)
	top.add_child(top_h)
	funds_label = _label("Funds: $0", 22)
	units_label = _label("Units: 0", 20)
	diff_label = _label("Easy", 20)
	top_h.add_child(funds_label)
	top_h.add_child(units_label)
	top_h.add_child(diff_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(spacer)
	mute_btn = _btn("Mute", _on_mute)
	pause_btn = _btn("Pause", _on_pause)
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
	sel.offset_left = -260
	sel.offset_right = 260
	sel.offset_top = -168
	sel.offset_bottom = -12
	sel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(sel)
	var sel_v := VBoxContainer.new()
	sel.add_child(sel_v)
	sel_name = _label("No selection", 20)
	sel_hp = ProgressBar.new()
	sel_hp.min_value = 0
	sel_hp.max_value = 100
	sel_hp.value = 0
	sel_hp.custom_minimum_size = Vector2(0, 18)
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
		if battlefield.player_hq:
			battlefield.camera_rig.snap_to(battlefield.player_hq.global_position)
	))

	var build_panel := PanelContainer.new()
	build_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	build_panel.offset_left = -280
	build_panel.offset_top = -320
	build_panel.offset_right = -12
	build_panel.offset_bottom = -12
	build_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(build_panel)
	tabs = TabContainer.new()
	build_panel.add_child(tabs)
	build_box = VBoxContainer.new()
	build_box.name = "Buildings"
	unit_box = VBoxContainer.new()
	unit_box.name = "Units"
	tabs.add_child(build_box)
	tabs.add_child(unit_box)
	_add_build_btn("Supply Depot  $400", BuildingActor.Kind.DEPOT, "Drop-off for harvesters. Spawns a free harvester.")
	_add_build_btn("Barracks  $350", BuildingActor.Kind.BARRACKS, "Trains infantry squads.")
	_add_build_btn("War Factory  $800", BuildingActor.Kind.FACTORY, "Builds tanks, rocket artillery, Apaches, harvesters.")
	_add_unit_btn("Infantry Squad  $120", UnitActor.Kind.INFANTRY, "Cheap squad. Strong vs infantry and light targets.")
	_add_unit_btn("Main Battle Tank  $500", UnitActor.Kind.TANK, "Heavy armor with rotating turret.")
	_add_unit_btn("Rocket Artillery  $420", UnitActor.Kind.ROCKET, "Long-range rockets vs buildings and clusters.")
	_add_unit_btn("Apache Helicopter  $650", UnitActor.Kind.APACHE, "Flying gunship. Ignores terrain bottlenecks.")
	_add_unit_btn("Supply Harvester  $300", UnitActor.Kind.HARVESTER, "Gathers funds from supply fields.")

	tooltip = _label("", 14)
	tooltip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tooltip.offset_top = -28
	tooltip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(tooltip)

	end_panel = PanelContainer.new()
	end_panel.visible = false
	end_panel.set_anchors_preset(Control.PRESET_CENTER)
	end_panel.offset_left = -240
	end_panel.offset_right = 240
	end_panel.offset_top = -180
	end_panel.offset_bottom = 180
	root.add_child(end_panel)

	pause_panel = PanelContainer.new()
	pause_panel.visible = false
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.offset_left = -160
	pause_panel.offset_right = 160
	pause_panel.offset_top = -70
	pause_panel.offset_bottom = 70
	var pl := _label("Paused", 28)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_panel.add_child(pl)
	root.add_child(pause_panel)

func _add_build_btn(text: String, kind: int, tip: String) -> void:
	var b := _btn(text, func(): battlefield.begin_place(kind))
	b.tooltip_text = tip
	b.mouse_entered.connect(func(): tooltip.text = tip)
	build_box.add_child(b)

func _add_unit_btn(text: String, kind: int, tip: String) -> void:
	var b := _btn(text, func(): battlefield.train_from_selection(kind))
	b.tooltip_text = tip
	b.mouse_entered.connect(func(): tooltip.text = tip)
	unit_box.add_child(b)

func refresh() -> void:
	funds_label.text = "Funds: $%d" % GameState.player_funds
	var count := 0
	for n in get_tree().get_nodes_in_group("team_%d" % GameState.Team.PLAYER):
		if n is UnitActor:
			count += 1
	units_label.text = "Units: %d" % count
	diff_label.text = GameState.difficulty_name()
	mute_btn.text = "Unmute" if GameState.muted else "Mute"
	if battlefield.selected_units.size() == 1 and is_instance_valid(battlefield.selected_units[0]):
		var u: UnitActor = battlefield.selected_units[0]
		sel_name.text = u.display_name
		sel_hp.max_value = u.max_hp
		sel_hp.value = u.hp
		sel_info.text = "HP %d / %d" % [int(u.hp), int(u.max_hp)]
	elif battlefield.selected_units.size() > 1:
		sel_name.text = "%d units selected" % battlefield.selected_units.size()
		sel_hp.value = 0
		sel_info.text = "Right-click to move in formation. A then click for attack-move."
	elif battlefield.selected_building and is_instance_valid(battlefield.selected_building):
		var bld: BuildingActor = battlefield.selected_building
		sel_name.text = bld.display_name
		sel_hp.max_value = bld.max_hp
		sel_hp.value = bld.hp
		var q := bld.queue.size()
		sel_info.text = "HP %d / %d   Queue: %d" % [int(bld.hp), int(bld.max_hp), q]
	else:
		sel_name.text = "No selection"
		sel_hp.value = 0
		sel_info.text = "Left-click select. Right-click move / attack / harvest."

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

func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	return l

func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 36)
	b.pressed.connect(cb)
	b.pressed.connect(func(): AudioManager.play("click", -8.0))
	return b
