class_name RtsCamera
extends Node3D

const DEFAULT_YAW := 0.0
const DEFAULT_PITCH := -0.92
const PLAYABLE_LIMIT := 92.0

var pivot: Node3D
var camera: Camera3D
var yaw: float = DEFAULT_YAW
var yaw_target: float = DEFAULT_YAW
var pitch: float = DEFAULT_PITCH
var distance: float = 42.0
var min_dist: float = 18.0
var max_dist: float = 78.0
var dragging: bool = false
var rotating: bool = false
var shake: float = 0.0
var edge_pan: bool = false
var mouse_inside: bool = true
var app_focused: bool = true
var terrain: TerrainBuilder

func setup(terrain_builder: TerrainBuilder) -> void:
	terrain = terrain_builder
	edge_pan = GameState.edge_pan_enabled
	pivot = Node3D.new()
	add_child(pivot)
	camera = Camera3D.new()
	camera.fov = 46.0
	camera.near = 0.2
	camera.far = 800.0
	camera.current = true
	pivot.add_child(camera)
	_apply()

func snap_to(pos: Vector3) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)
	_clamp_pos()

func add_shake(amount: float) -> void:
	shake = minf(shake + amount, 1.4)

func set_edge_pan(enabled: bool) -> void:
	edge_pan = enabled
	GameState.edge_pan_enabled = enabled

func reset_rotation() -> void:
	yaw_target = DEFAULT_YAW
	pitch = DEFAULT_PITCH

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		mouse_inside = false
		dragging = false
		rotating = false
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		mouse_inside = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		app_focused = false
		dragging = false
		rotating = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		app_focused = true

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
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.alt_pressed:
			rotating = mb.pressed
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if rotating or (dragging and Input.is_physical_key_pressed(KEY_ALT)):
			yaw_target -= mm.relative.x * 0.0075
			pitch = clampf(pitch - mm.relative.y * 0.0045, -1.25, -0.45)
		elif dragging:
			var right := Vector3(cos(yaw), 0, -sin(yaw))
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			global_position -= right * mm.relative.x * distance * 0.0022
			global_position += fwd * mm.relative.y * distance * 0.0022
			_clamp_pos()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.physical_keycode == KEY_R or key.physical_keycode == KEY_HOME:
			reset_rotation()

func _process(delta: float) -> void:
	if get_tree().paused:
		_apply()
		return
	if Input.is_physical_key_pressed(KEY_Q):
		yaw_target += delta * 1.55
	if Input.is_physical_key_pressed(KEY_E):
		yaw_target -= delta * 1.55
	yaw = lerp_angle(yaw, yaw_target, 1.0 - exp(-delta * 10.0))
	var move := Vector3.ZERO
	if Input.is_action_pressed("cam_forward"):
		move.z -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN):
		move.z += 1.0
	elif Input.is_physical_key_pressed(KEY_S):
		var selected = get_parent().get("selected_units") if get_parent() else null
		if selected == null or selected.is_empty():
			move.z += 1.0
	if Input.is_physical_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		move.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		move.z -= 1.0
	if Input.is_physical_key_pressed(KEY_A) and not get_viewport().gui_get_focus_owner():
		if get_parent() and not bool(get_parent().get("attack_move_armed")):
			move.x -= 1.0
	if _edge_pan_active():
		var vp := get_viewport().get_visible_rect()
		var m := get_viewport().get_mouse_position()
		var margin := 14.0
		if vp.has_point(m):
			if m.x <= vp.position.x + margin:
				move.x -= 1.0
			elif m.x >= vp.position.x + vp.size.x - margin:
				move.x += 1.0
			if m.y <= vp.position.y + margin:
				move.z -= 1.0
			elif m.y >= vp.position.y + vp.size.y - margin:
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

func _edge_pan_active() -> bool:
	if not edge_pan or not mouse_inside or not app_focused:
		return false
	var vp := get_viewport()
	if vp == null:
		return false
	var rect := vp.get_visible_rect()
	var mouse := vp.get_mouse_position()
	return rect.has_point(mouse)

func _clamp_pos() -> void:
	global_position.x = clampf(global_position.x, -PLAYABLE_LIMIT, PLAYABLE_LIMIT)
	global_position.z = clampf(global_position.z, -PLAYABLE_LIMIT, PLAYABLE_LIMIT)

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
	AssetLib.safe_look_at(camera, global_position + Vector3(0, 1.5, 0), Vector3.UP)

func get_ground_point(screen: Vector2) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	if absf(dir.y) < 0.001:
		return global_position
	var t := 0.0
	var p := from
	for i in 24:
		p = from + dir * t
		var h := terrain.height_at(p.x, p.z) if terrain else 0.0
		if p.y <= h:
			return Vector3(p.x, h, p.z)
		t += maxf((p.y - h) * 0.85, 0.6)
	return Vector3(p.x, terrain.height_at(p.x, p.z) if terrain else 0.0, p.z)
