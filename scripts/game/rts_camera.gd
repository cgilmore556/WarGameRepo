class_name RtsCamera
extends Node3D

var pivot: Node3D
var camera: Camera3D
var yaw: float = 0.0
var pitch: float = -0.92
var distance: float = 42.0
var min_dist: float = 18.0
var max_dist: float = 78.0
var dragging: bool = false
var shake: float = 0.0
var edge_pan: bool = true
var terrain: TerrainBuilder

func setup(terrain_builder: TerrainBuilder) -> void:
	terrain = terrain_builder
	pivot = Node3D.new()
	add_child(pivot)
	camera = Camera3D.new()
	camera.fov = 48.0
	camera.near = 0.2
	camera.far = 600.0
	camera.current = true
	pivot.add_child(camera)
	_apply()

func snap_to(pos: Vector3) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)

func add_shake(amount: float) -> void:
	shake = minf(shake + amount, 1.4)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			distance = clampf(distance - 3.2, min_dist, max_dist)
			_apply()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			distance = clampf(distance + 3.2, min_dist, max_dist)
			_apply()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = mb.pressed
	elif event is InputEventMouseMotion and dragging:
		var mm := event as InputEventMouseMotion
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		global_position -= right * mm.relative.x * distance * 0.0022
		global_position += fwd * mm.relative.y * distance * 0.0022
		_clamp_pos()

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var move := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_LEFT) or (Input.is_physical_key_pressed(KEY_A) and not Input.is_physical_key_pressed(KEY_SHIFT)):
		# A is also attack-move; camera uses arrows primarily, WASD still pans when not issuing orders.
		pass
	if Input.is_action_pressed("cam_forward"):
		move.z -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		move.z += 1.0
	if Input.is_physical_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		move.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		move.z -= 1.0
	if Input.is_physical_key_pressed(KEY_A) and not get_viewport().gui_get_focus_owner():
		# Allow A pan only while attack-move is not armed; battlefield handles attack-move.
		if not bool(get_parent().get("attack_move_armed")):
			move.x -= 1.0
	if edge_pan:
		var vp := get_viewport().get_visible_rect().size
		var m := get_viewport().get_mouse_position()
		var margin := 14.0
		if m.x <= margin:
			move.x -= 1.0
		elif m.x >= vp.x - margin:
			move.x += 1.0
		if m.y <= margin:
			move.z -= 1.0
		elif m.y >= vp.y - margin:
			move.z += 1.0
	if move != Vector3.ZERO:
		move = move.normalized()
		var speed := 28.0 + distance * 0.35
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		global_position += (right * move.x + fwd * move.z) * speed * delta
		_clamp_pos()
	if shake > 0.0:
		shake = maxf(shake - delta * 2.4, 0.0)
	_apply()

func _clamp_pos() -> void:
	global_position.x = clampf(global_position.x, -100.0, 100.0)
	global_position.z = clampf(global_position.z, -100.0, 100.0)

func _apply() -> void:
	var y := 8.0
	if terrain:
		y = terrain.height_at(global_position.x, global_position.z) + 2.0
	global_position.y = y
	pivot.rotation = Vector3(pitch, yaw, 0.0)
	var offset := Vector3(0, 0, distance)
	if shake > 0.0:
		offset += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.55
	camera.position = offset
	camera.look_at(global_position + Vector3(0, 1.5, 0), Vector3.UP)

func get_ground_point(screen: Vector2) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	if absf(dir.y) < 0.001:
		return global_position
	# Iterative terrain hit
	var t := 0.0
	var p := from
	for i in 24:
		p = from + dir * t
		var h := terrain.height_at(p.x, p.z) if terrain else 0.0
		if p.y <= h:
			return Vector3(p.x, h, p.z)
		t += maxf((p.y - h) * 0.85, 0.6)
	return Vector3(p.x, terrain.height_at(p.x, p.z) if terrain else 0.0, p.z)
