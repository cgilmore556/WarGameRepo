class_name MinimapView
extends Control

var battlefield: Node
var dragging: bool = false

func setup(battle: Node) -> void:
	battlefield = battle
	custom_minimum_size = Vector2(220, 220)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.07, 0.08, 0.09, 0.94), true)
	draw_rect(r, Color(0.72, 0.58, 0.28, 0.95), false, 2.0)
	if battlefield == null or not is_instance_valid(battlefield):
		return
	for i in 18:
		var t := float(i) / 17.0
		draw_rect(Rect2(0, t * size.y, size.x, size.y / 17.0), Color(0.38, 0.32, 0.2, 0.16 + t * 0.07), true)
	for f in battlefield.supply_fields:
		if is_instance_valid(f):
			_dot(f.global_position, Color(1.0, 0.85, 0.2), 4.0)
	for n in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(n):
			continue
		var col := Color(0.3, 0.55, 1.0) if n.team == GameState.Team.PLAYER else Color(0.95, 0.25, 0.2)
		_dot(n.global_position, col, 6.0)
	for n in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(n):
			continue
		var col := Color(0.45, 0.75, 1.0) if n.team == GameState.Team.PLAYER else Color(1.0, 0.4, 0.3)
		_dot(n.global_position, col, 3.0)
	if battlefield.camera_rig and is_instance_valid(battlefield.camera_rig):
		var c: Vector3 = battlefield.camera_rig.global_position
		var p := _map(c)
		draw_rect(Rect2(p - Vector2(16, 12), Vector2(32, 24)), Color(1, 1, 1, 0.7), false, 1.5)

func _dot(world: Vector3, color: Color, radius: float) -> void:
	draw_circle(_map(world), radius, color)

func _map(world: Vector3) -> Vector2:
	var u := (world.x + 110.0) / 220.0
	var v := (world.z + 110.0) / 220.0
	return Vector2(u * size.x, v * size.y)

func _gui_input(event: InputEvent) -> void:
	if battlefield == null or not is_instance_valid(battlefield):
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			dragging = mb.pressed
			if mb.pressed:
				_pan_to(mb.position)
	elif event is InputEventMouseMotion and dragging:
		_pan_to((event as InputEventMouseMotion).position)

func _pan_to(local: Vector2) -> void:
	var u := clampf(local.x / size.x, 0.0, 1.0)
	var v := clampf(local.y / size.y, 0.0, 1.0)
	var x := u * 220.0 - 110.0
	var z := v * 220.0 - 110.0
	if battlefield.camera_rig and is_instance_valid(battlefield.camera_rig):
		battlefield.camera_rig.snap_to(Vector3(x, 0, z))

func _process(_delta: float) -> void:
	queue_redraw()
