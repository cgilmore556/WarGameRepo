extends Control

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.09)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(PRESET_CENTER)
	panel.offset_left = -280
	panel.offset_right = 280
	panel.offset_top = -240
	panel.offset_bottom = 240
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.11, 0.12, 0.96)
	sb.border_color = Color(0.72, 0.58, 0.28, 0.95)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var title := Label.new()
	title.text = "DESERT VALLEY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	v.add_child(title)

	var sub := Label.new()
	sub.text = "Modern military RTS  ·  Phase 1"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	v.add_child(sub)

	var help := Label.new()
	help.text = "Easy is generous and slower. Normal is a balanced skirmish.\nBig buttons, clear tooltips, and a pause key for co-op play."
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(help)

	v.add_child(_big_button("Easy Mode", "Start with $2,500, tougher player units, faster harvest, gentler AI.", GameState.Difficulty.EASY))
	v.add_child(_big_button("Normal Mode", "Start with $1,500. Smarter AI economy and mixed-arms waves.", GameState.Difficulty.NORMAL))

	var mute := Button.new()
	mute.text = "Mute Audio"
	mute.custom_minimum_size = Vector2(0, 44)
	mute.pressed.connect(func():
		AudioManager.toggle_mute()
		mute.text = "Unmute Audio" if GameState.muted else "Mute Audio"
	)
	v.add_child(mute)

	var quit := Button.new()
	quit.text = "Quit"
	quit.custom_minimum_size = Vector2(0, 40)
	quit.pressed.connect(func(): get_tree().quit())
	v.add_child(quit)

func _big_button(text: String, tip: String, diff: int) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(0, 64)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(func():
		AudioManager.play("radio")
		GameState.difficulty = diff
		get_tree().change_scene_to_file("res://scenes/battlefield.tscn")
	)
	return b
