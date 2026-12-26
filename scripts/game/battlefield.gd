extends Node3D

const UNIT_COSTS := {
	UnitActor.Kind.INFANTRY: 120,
	UnitActor.Kind.TANK: 500,
	UnitActor.Kind.ROCKET: 420,
	UnitActor.Kind.APACHE: 650,
	UnitActor.Kind.HARVESTER: 300,
}
const UNIT_TIMES := {
	UnitActor.Kind.INFANTRY: 5.0,
	UnitActor.Kind.TANK: 10.0,
	UnitActor.Kind.ROCKET: 9.0,
	UnitActor.Kind.APACHE: 12.0,
	UnitActor.Kind.HARVESTER: 8.0,
}

var terrain: TerrainBuilder
var nav_region: NavigationRegion3D
var camera_rig: RtsCamera
var hud: CanvasLayer
var ai: EnemyAI
var units_root: Node3D
var buildings_root: Node3D
var fx_root: Node3D
var player_hq: BuildingActor
var enemy_hq: BuildingActor
var supply_fields: Array[Node3D] = []
var selected_units: Array[UnitActor] = []
var selected_building: BuildingActor
var attack_move_armed: bool = false
var placing_kind: int = -1
var ghost: Node3D
var box_start: Vector2
var boxing: bool = false
var last_click_time: int = 0
var last_click_kind: int = -1
var rally_flag: Node3D
var paused_overlay: bool = false
var hovered_unit: UnitActor

func _ready() -> void:
	GameState.start_match(GameState.difficulty)
	_build_world()
	_bake_nav()
	_spawn_match()
	_build_hud()
	ai = EnemyAI.new()
	add_child(ai)
	ai.setup(self)
	if is_instance_valid(player_hq):
		camera_rig.snap_to(player_hq.global_position)
	await get_tree().physics_frame
	_bake_nav()

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var we := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.46, 0.68)
	sky_mat.sky_horizon_color = Color(0.78, 0.62, 0.42)
	sky_mat.ground_bottom_color = Color(0.24, 0.19, 0.14)
	sky_mat.ground_horizon_color = Color(0.62, 0.48, 0.32)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	we.background_mode = Environment.BG_SKY
	we.sky = sky
	we.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	we.ambient_light_energy = 0.38
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.tonemap_exposure = 0.86
	we.tonemap_white = 6.0
	we.ssao_enabled = true
	we.ssao_radius = 1.6
	we.ssao_intensity = 1.85
	we.ssil_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	we.glow_enabled = true
	we.glow_intensity = 0.22
	we.glow_bloom = 0.04
	we.glow_hdr_threshold = 1.15
	we.fog_enabled = true
	we.fog_light_color = Color(0.7, 0.58, 0.42)
	we.fog_density = 0.0012
	we.fog_aerial_perspective = 0.28
	we.adjustment_enabled = true
	we.adjustment_contrast = 1.08
	we.adjustment_saturation = 1.04
	env.environment = we
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 42, 0)
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.light_energy = 0.92
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.1
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)

	terrain = TerrainBuilder.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build()

	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavRegion"
	add_child(nav_region)

	units_root = Node3D.new()
	units_root.name = "Units"
	add_child(units_root)
	buildings_root = Node3D.new()
	buildings_root.name = "Buildings"
	add_child(buildings_root)
	fx_root = Node3D.new()
	fx_root.name = "FX"
	add_child(fx_root)

	camera_rig = RtsCamera.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	camera_rig.setup(terrain)

func _spawn_match() -> void:
	player_hq = spawn_building(BuildingActor.Kind.HQ, GameState.Team.PLAYER, Vector3(-72, 0, 72), true)
	enemy_hq = spawn_building(BuildingActor.Kind.HQ, GameState.Team.ENEMY, Vector3(72, 0, -72), true)
	spawn_unit(UnitActor.Kind.HARVESTER, GameState.Team.PLAYER, Vector3(-62, 0, 64))
	spawn_unit(UnitActor.Kind.INFANTRY, GameState.Team.PLAYER, Vector3(-66, 0, 60))
	spawn_unit(UnitActor.Kind.INFANTRY, GameState.Team.PLAYER, Vector3(-60, 0, 58))
	spawn_unit(UnitActor.Kind.HARVESTER, GameState.Team.ENEMY, Vector3(62, 0, -64))
	spawn_unit(UnitActor.Kind.INFANTRY, GameState.Team.ENEMY, Vector3(66, 0, -60))
	spawn_unit(UnitActor.Kind.TANK, GameState.Team.ENEMY, Vector3(60, 0, -58))
	_add_supply(Vector3(-50, 0, 50), 1.0)
	_add_supply(Vector3(50, 0, -50), 1.0)
	_add_supply(Vector3(-8, 0, 6), 1.4)
	_add_supply(Vector3(10, 0, -12), 1.4)
	_add_supply(Vector3(-18, 0, -22), 1.2)

func _add_supply(pos: Vector3, _value: float) -> void:
	var field := Node3D.new()
	field.name = "SupplyField"
	var y := height_at(pos.x, pos.z)
	field.position = Vector3(pos.x, y, pos.z)
	var vis := AssetLib.instantiate_model("supply_field")
	AssetLib.ground_model(vis)
	field.add_child(vis)
	var crate := AssetLib.instantiate_model("crate")
	AssetLib.prepare_model(crate, 2.2)
	crate.position = Vector3(2.2, 0, -1.4)
	field.add_child(crate)
	add_child(field)
	supply_fields.append(field)
	field.add_to_group("supply")

func spawn_building(kind: int, team: int, pos: Vector3, complete: bool) -> BuildingActor:
	var b := BuildingActor.new()
	buildings_root.add_child(b)
	var y := height_at(pos.x, pos.z)
	b.global_position = Vector3(pos.x, y, pos.z)
	b.setup(kind, team, self, complete)
	return b

func spawn_unit(kind: int, team: int, pos: Vector3) -> UnitActor:
	var u := UnitActor.new()
	units_root.add_child(u)
	var y := height_at(pos.x, pos.z)
	if kind == UnitActor.Kind.APACHE:
		y += 11.0
	u.global_position = Vector3(pos.x, y, pos.z)
	u.setup(kind, team, self)
	if team == GameState.Team.PLAYER:
		GameState.stats["player_units_trained"] += 1
	else:
		GameState.stats["enemy_units_trained"] += 1
	return u

func spawn_trained_unit(building: BuildingActor, kind: int) -> void:
	if building == null or not is_instance_valid(building):
		return
	var offset := Vector3(randf_range(-3, 3), 0, 8 if building.team == GameState.Team.PLAYER else -8)
	var u := spawn_unit(kind, building.team, building.global_position + offset)
	u.issue_move(building.rally_point)
	AudioManager.play("radio", -6.0)

func on_building_complete(building: BuildingActor) -> void:
	AudioManager.play("place", -4.0)
	if building != null and is_instance_valid(building) and building.kind == BuildingActor.Kind.DEPOT:
		spawn_unit(UnitActor.Kind.HARVESTER, building.team, building.global_position + Vector3(6, 0, 4))
	_bake_nav()

func ai_build(kind: int, pos: Vector3) -> bool:
	var cost: int = BuildingActor.COSTS[kind]
	if not GameState.spend(GameState.Team.ENEMY, cost):
		return false
	spawn_building(kind, GameState.Team.ENEMY, pos, false)
	return true

func find_building(team: int, kind: int) -> BuildingActor:
	for n in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(n):
			continue
		if n is BuildingActor and n.team == team and n.kind == kind and not n.constructing:
			return n
	return null

func nearest_supply(from: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := 9999.0
	for f in supply_fields:
		if not is_instance_valid(f):
			continue
		var d := from.distance_to(f.global_position)
		if d < best_d:
			best_d = d
			best = f
	return best

func nearest_depot(team: int, from: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := 9999.0
	for n in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(n):
			continue
		if n is BuildingActor and n.team == team and (n.kind == BuildingActor.Kind.DEPOT or n.kind == BuildingActor.Kind.HQ) and not n.constructing:
			var d := from.distance_to(n.global_position)
			if d < best_d:
				best_d = d
				best = n
	return best

func height_at(x: float, z: float) -> float:
	return terrain.height_at(x, z)

func terrain_normal(x: float, z: float) -> Vector3:
	return terrain.normal_at(x, z)

func get_camera() -> Camera3D:
	if camera_rig == null or not is_instance_valid(camera_rig):
		return null
	return camera_rig.camera

func camera_shake(amount: float) -> void:
	if camera_rig and is_instance_valid(camera_rig):
		camera_rig.add_shake(amount)

func apply_splash(pos: Vector3, damage: float, radius: float, team: int, primary = null) -> void:
	if radius <= 0.1:
		if primary != null and is_instance_valid(primary) and primary.has_method("take_damage"):
			primary.take_damage(damage, team)
		return
	for n in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(n):
			continue
		if int(n.get("team")) == team:
			continue
		var d := pos.distance_to(n.global_position)
		if d <= radius:
			n.take_damage(damage * (1.0 - d / radius * 0.45), team)
	for n in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(n):
			continue
		if int(n.get("team")) == team:
			continue
		var d := pos.distance_to(n.global_position)
		if d <= radius + 3.0:
			n.take_damage(damage * 1.15, team)

func on_unit_died(unit: UnitActor) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	if unit.team == GameState.Team.PLAYER:
		GameState.stats["player_units_lost"] += 1
	else:
		GameState.stats["enemy_units_lost"] += 1
	selected_units.erase(unit)
	if hovered_unit == unit:
		hovered_unit = null

func on_building_died(building: BuildingActor) -> void:
	if building == null or not is_instance_valid(building):
		return
	if building.team == GameState.Team.PLAYER:
		GameState.stats["player_buildings_lost"] += 1
	else:
		GameState.stats["enemy_buildings_lost"] += 1
	if selected_building == building:
		selected_building = null
	if building.kind == BuildingActor.Kind.HQ:
		_end_match(building.team != GameState.Team.PLAYER)
	_bake_nav()

func _end_match(player_won: bool) -> void:
	GameState.match_over = true
	GameState.player_won = player_won
	AudioManager.play("victory" if player_won else "defeat")
	if hud and is_instance_valid(hud) and hud.has_method("show_end"):
		hud.show_end(player_won)

func show_rally(building: BuildingActor) -> void:
	if building == null or not is_instance_valid(building):
		return
	if rally_flag and is_instance_valid(rally_flag):
		rally_flag.queue_free()
	rally_flag = AssetLib.instantiate_model("rally")
	AssetLib.ground_model(rally_flag)
	var p := building.rally_point
	rally_flag.position = Vector3(p.x, height_at(p.x, p.z), p.z)
	add_child(rally_flag)

func _bake_nav() -> void:
	if nav_region == null:
		return
	var nm := NavigationMesh.new()
	nm.agent_radius = 1.0
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 40.0
	nm.cell_size = 0.5
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1 | 4
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	nav_region.navigation_mesh = nm

func _process(delta: float) -> void:
	if not GameState.match_over:
		GameState.stats["match_time"] += delta
	if placing_kind >= 0 and ghost and is_instance_valid(ghost):
		var p := camera_rig.get_ground_point(get_viewport().get_mouse_position())
		ghost.global_position = Vector3(p.x, height_at(p.x, p.z), p.z)
		var ok := _placement_ok(ghost.global_position)
		_tint_ghost(ok)
	_update_hover()
	if hud and is_instance_valid(hud) and hud.has_method("refresh"):
		hud.refresh()

func _update_hover() -> void:
	if hovered_unit and is_instance_valid(hovered_unit):
		hovered_unit.set_hovered(false)
	hovered_unit = null
	if GameState.match_over or get_tree().paused:
		return
	var hit := _pick(get_viewport().get_mouse_position())
	if hit is UnitActor and is_instance_valid(hit):
		hovered_unit = hit
		hovered_unit.set_hovered(true)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.physical_keycode == KEY_ESCAPE:
			if placing_kind >= 0:
				_cancel_place()
			else:
				_toggle_pause()
			return
		if key.physical_keycode == KEY_SPACE and is_instance_valid(player_hq):
			camera_rig.snap_to(player_hq.global_position)
		if key.physical_keycode == KEY_A and not selected_units.is_empty():
			attack_move_armed = true
			AudioManager.play("click")
		if key.physical_keycode == KEY_S and not selected_units.is_empty():
			for u in selected_units:
				if is_instance_valid(u):
					u.stop()
	if event.is_action_pressed("pause_game"):
		if placing_kind >= 0:
			_cancel_place()
		else:
			_toggle_pause()
		return
	if event.is_action_pressed("snap_hq") and is_instance_valid(player_hq):
		camera_rig.snap_to(player_hq.global_position)
	if event.is_action_pressed("attack_move") and not selected_units.is_empty():
		attack_move_armed = true
		AudioManager.play("click")
	if event.is_action_pressed("stop_units"):
		for u in selected_units:
			if is_instance_valid(u):
				u.stop()
	if GameState.match_over or get_tree().paused:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.alt_pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				box_start = mb.position
				boxing = true
			else:
				boxing = false
				_left_release(mb.position)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_right_click(mb.position)

func _left_release(pos: Vector2) -> void:
	if placing_kind >= 0:
		_confirm_place()
		return
	if attack_move_armed:
		var p := camera_rig.get_ground_point(pos)
		_issue_move_formation(p, true)
		attack_move_armed = false
		CombatFx.order_marker(fx_root, p, true)
		return
	var drag := pos.distance_to(box_start)
	if drag > 12.0:
		_box_select(box_start, pos)
	else:
		_click_select(pos)

func _click_select(screen: Vector2) -> void:
	var hit := _pick(screen)
	var now := Time.get_ticks_msec()
	_clear_selection()
	if hit is UnitActor and is_instance_valid(hit) and (hit as UnitActor).team == GameState.Team.PLAYER:
		var u := hit as UnitActor
		if now - last_click_time < 320 and last_click_kind == u.kind:
			_select_same_type(u.kind)
		else:
			selected_units.append(u)
			u.set_selected(true)
		last_click_kind = u.kind
	elif hit is BuildingActor and is_instance_valid(hit) and (hit as BuildingActor).team == GameState.Team.PLAYER:
		selected_building = hit
		selected_building.set_selected(true)
		last_click_kind = -1
	last_click_time = now
	AudioManager.play("click", -8.0)

func _box_select(a: Vector2, b: Vector2) -> void:
	_clear_selection()
	var rect := Rect2(a, b - a).abs()
	for n in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(n):
			continue
		if n is UnitActor and n.team == GameState.Team.PLAYER:
			var sp := camera_rig.camera.unproject_position(n.global_position + Vector3(0, 1, 0))
			if rect.has_point(sp):
				selected_units.append(n)
				n.set_selected(true)

func _select_same_type(kind: int) -> void:
	_clear_selection()
	var origin := camera_rig.global_position
	for n in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(n):
			continue
		if n is UnitActor and n.team == GameState.Team.PLAYER and n.kind == kind:
			if n.global_position.distance_to(origin) < 70.0:
				selected_units.append(n)
				n.set_selected(true)

func _right_click(screen: Vector2) -> void:
	if placing_kind >= 0:
		_cancel_place()
		return
	var hit := _pick(screen)
	var ground := camera_rig.get_ground_point(screen)
	if selected_building and is_instance_valid(selected_building) and hit == null:
		selected_building.set_rally(ground)
		show_rally(selected_building)
		return
	if selected_units.is_empty():
		return
	if hit is UnitActor and is_instance_valid(hit) and (hit as UnitActor).team != GameState.Team.PLAYER:
		for u in selected_units:
			if is_instance_valid(u):
				u.issue_attack(hit)
		CombatFx.order_marker(fx_root, hit.global_position, true)
		AudioManager.play("radio", -8.0)
		return
	if hit is BuildingActor and is_instance_valid(hit) and (hit as BuildingActor).team != GameState.Team.PLAYER:
		for u in selected_units:
			if is_instance_valid(u):
				u.issue_attack(hit)
		CombatFx.order_marker(fx_root, hit.global_position, true)
		return
	if hit is Node3D and is_instance_valid(hit) and (hit as Node).is_in_group("supply"):
		for u in selected_units:
			if is_instance_valid(u) and u.kind == UnitActor.Kind.HARVESTER:
				u.issue_harvest(hit)
		CombatFx.order_marker(fx_root, ground, false)
		return
	for f in supply_fields:
		if not is_instance_valid(f):
			continue
		if f.global_position.distance_to(ground) < 6.0:
			var any := false
			for u in selected_units:
				if is_instance_valid(u) and u.kind == UnitActor.Kind.HARVESTER:
					u.issue_harvest(f)
					any = true
			if any:
				CombatFx.order_marker(fx_root, f.global_position, false)
				return
	_issue_move_formation(ground, false)
	CombatFx.order_marker(fx_root, ground, false)
	AudioManager.play("radio", -10.0)

func _issue_move_formation(center: Vector3, amove: bool) -> void:
	var n := selected_units.size()
	var cols := int(ceil(sqrt(float(n))))
	for i in n:
		var u := selected_units[i]
		if not is_instance_valid(u):
			continue
		var ox := (i % cols) - cols * 0.5
		var oz := int(i / cols) - cols * 0.5
		var dest := center + Vector3(ox * 3.2, 0, oz * 3.2)
		dest.y = height_at(dest.x, dest.z)
		u.issue_move(dest, amove)

func _pick(screen: Vector2) -> Node:
	var cam := camera_rig.camera
	var best_unit: Node = null
	var best_px := 34.0
	for n in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(n):
			continue
		var sp := cam.unproject_position(n.global_position + Vector3(0, 1.2, 0))
		var d := sp.distance_to(screen)
		if d < best_px:
			best_px = d
			best_unit = n
	if best_unit:
		return best_unit
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 500.0)
	q.collision_mask = 2 | 4
	var hit := space.intersect_ray(q)
	if hit:
		var collider = hit.get("collider")
		if is_instance_valid(collider) and (collider is UnitActor or collider is BuildingActor):
			return collider
	var ground := camera_rig.get_ground_point(screen)
	var best: Node = null
	var best_d := 4.5
	for n in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(n):
			continue
		var d := ground.distance_to(n.global_position)
		if d < 8.0 and d < best_d + 3.0:
			best = n
			best_d = d
	for f in supply_fields:
		if is_instance_valid(f) and f.global_position.distance_to(ground) < 5.0:
			return f
	return best

func _clear_selection() -> void:
	for u in selected_units:
		if is_instance_valid(u):
			u.set_selected(false)
	selected_units.clear()
	if selected_building and is_instance_valid(selected_building):
		selected_building.set_selected(false)
	selected_building = null

func begin_place(kind: int) -> void:
	placing_kind = kind
	if ghost and is_instance_valid(ghost):
		ghost.queue_free()
	ghost = Node3D.new()
	var key := "depot"
	match kind:
		BuildingActor.Kind.DEPOT:
			key = "depot"
		BuildingActor.Kind.BARRACKS:
			key = "barracks"
		BuildingActor.Kind.FACTORY:
			key = "factory"
	var model := AssetLib.instantiate_model(key)
	AssetLib.prepare_model(model, 14.0)
	ghost.add_child(model)
	add_child(ghost)

func _confirm_place() -> void:
	if ghost == null or not is_instance_valid(ghost):
		return
	var pos := ghost.global_position
	if not _placement_ok(pos):
		return
	var cost: int = BuildingActor.COSTS[placing_kind]
	if not GameState.spend(GameState.Team.PLAYER, cost):
		return
	spawn_building(placing_kind, GameState.Team.PLAYER, pos, false)
	AudioManager.play("place")
	_cancel_place()

func _cancel_place() -> void:
	placing_kind = -1
	if ghost and is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null

func _placement_ok(pos: Vector3) -> bool:
	if absf(pos.x) > 96.0 or absf(pos.z) > 96.0:
		return false
	for n in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(n):
			continue
		if n.global_position.distance_to(pos) < 12.0:
			return false
	return true

func _tint_ghost(ok: bool) -> void:
	if ghost == null or not is_instance_valid(ghost):
		return
	var color := Color(0.2, 0.9, 0.3, 0.35) if ok else Color(0.9, 0.2, 0.2, 0.35)
	_ghost_overlay(ghost, color)

func _ghost_overlay(node: Node, color: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_overlay = mat
	for c in node.get_children():
		_ghost_overlay(c, color)

func train_from_selection(kind: int) -> void:
	if selected_building == null or not is_instance_valid(selected_building):
		return
	var cost: int = UNIT_COSTS[kind]
	var time: float = UNIT_TIMES[kind]
	selected_building.enqueue(kind, cost, time)

func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	paused_overlay = get_tree().paused
	if hud and is_instance_valid(hud) and hud.has_method("set_paused"):
		hud.set_paused(paused_overlay)

func _build_hud() -> void:
	hud = load("res://scripts/ui/hud.gd").new()
	add_child(hud)
	hud.setup(self)

func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
