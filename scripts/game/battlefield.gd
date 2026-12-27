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
var hovered_building: BuildingActor
var inspected: Node
var attack_ring: MeshInstance3D
var attack_ring_mat: StandardMaterial3D
var attack_ring_target: Node3D
var attack_ring_flash: float = 0.0
var marker_overlay: UnitMarkerOverlay
var vis_timer: float = 0.0
var box_rect: ColorRect
var last_attack_order: Node3D
var _nav_bake_queued: bool = false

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
	_build_attack_ring()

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
	_request_nav_bake()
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
	_request_nav_bake()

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

func _request_nav_bake() -> void:
	if _nav_bake_queued:
		return
	_nav_bake_queued = true
	call_deferred("_bake_nav")

func bake_nav() -> void:
	_bake_nav()

func _bake_nav() -> void:
	_nav_bake_queued = false
	if nav_region == null:
		return
	var nm := NavigationMesh.new()
	# Wide enough for Main Battle Tanks (collision radius 1.8) plus corner margin.
	# Keep radius/climb as exact multiples of cell size so baking stays warning-free.
	nm.agent_radius = 2.5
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
	_update_attack_ring(delta)
	_update_box_rect()
	vis_timer -= delta
	if vis_timer <= 0.0:
		vis_timer = 0.08
		_update_cutaway()
	_update_heli_audio()
	if hud and is_instance_valid(hud) and hud.has_method("refresh"):
		hud.refresh()

func _update_hover() -> void:
	if hovered_unit and is_instance_valid(hovered_unit):
		hovered_unit.set_hovered(false)
	hovered_unit = null
	hovered_building = null
	if GameState.match_over or get_tree().paused:
		_set_attack_preview(null)
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		return
	var hit := _pick(get_viewport().get_mouse_position())
	if hit is UnitActor and is_instance_valid(hit):
		hovered_unit = hit
		hovered_unit.set_hovered(true)
	elif hit is BuildingActor and is_instance_valid(hit):
		hovered_building = hit
	var enemy := _enemy_from_hit(hit)
	if enemy and _has_combat_selection():
		_set_attack_preview(enemy)
		Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	else:
		if attack_ring_flash <= 0.0:
			_set_attack_preview(null)
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _has_combat_selection() -> bool:
	for u in selected_units:
		if is_instance_valid(u) and u.kind != UnitActor.Kind.HARVESTER:
			return true
	return false

func _enemy_from_hit(hit: Node) -> Node3D:
	if hit is UnitActor and is_instance_valid(hit) and (hit as UnitActor).team != GameState.Team.PLAYER:
		return hit as Node3D
	if hit is BuildingActor and is_instance_valid(hit) and (hit as BuildingActor).team != GameState.Team.PLAYER:
		return hit as Node3D
	return null

func _build_attack_ring() -> void:
	attack_ring = MeshInstance3D.new()
	attack_ring.name = "AttackTargetRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.55
	torus.outer_radius = 1.92
	torus.rings = 24
	torus.ring_segments = 32
	attack_ring.mesh = torus
	attack_ring_mat = StandardMaterial3D.new()
	attack_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	attack_ring_mat.albedo_color = Color(1.0, 0.12, 0.08, 0.95)
	attack_ring_mat.emission_enabled = true
	attack_ring_mat.emission = Color(1.0, 0.16, 0.1)
	attack_ring_mat.emission_energy_multiplier = 2.4
	attack_ring_mat.no_depth_test = true
	attack_ring_mat.render_priority = 18
	attack_ring.material_override = attack_ring_mat
	attack_ring.visible = false
	attack_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(attack_ring)

func _set_attack_preview(target: Node3D) -> void:
	attack_ring_target = target
	if attack_ring == null:
		return
	attack_ring.visible = target != null and is_instance_valid(target)

func _update_attack_ring(delta: float) -> void:
	if attack_ring_flash > 0.0:
		attack_ring_flash = maxf(attack_ring_flash - delta, 0.0)
	if attack_ring == null:
		return
	if attack_ring_target == null or not is_instance_valid(attack_ring_target):
		if attack_ring_flash <= 0.0:
			attack_ring.visible = false
		return
	attack_ring.visible = true
	var p := attack_ring_target.global_position
	p.y = height_at(p.x, p.z) + 0.12
	attack_ring.global_position = p
	var pulse := 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.012)
	var lock := 1.18 if attack_ring_flash > 0.0 else 1.0
	var radius := 1.0
	if attack_ring_target is BuildingActor:
		radius = 2.35
	elif attack_ring_target is UnitActor and (attack_ring_target as UnitActor).kind != UnitActor.Kind.INFANTRY:
		radius = 1.25
	attack_ring.scale = Vector3.ONE * pulse * lock * radius
	attack_ring.rotate_y(delta * 1.8)

func is_attack_ring_visible() -> bool:
	return attack_ring != null and attack_ring.visible and attack_ring_target != null and is_instance_valid(attack_ring_target)

func preview_attack_target(target: Node3D) -> void:
	_set_attack_preview(target)

func _update_cutaway() -> void:
	var cam := get_camera()
	if cam == null:
		return
	var fade_ids: Dictionary = {}
	var space := get_world_3d().direct_space_state
	for n in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(n) or not (n is UnitActor):
			continue
		var u := n as UnitActor
		u._update_occlusion()
		if space:
			var from := cam.global_position
			var to := u.global_position + Vector3(0.0, 1.35, 0.0)
			var q := PhysicsRayQueryParameters3D.create(from, to)
			q.collision_mask = 4
			q.exclude = [u.get_rid()]
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var col = hit.get("collider")
				if col is BuildingActor:
					fade_ids[col] = true
					u.occluded = true
		# Screen-space fallback: unit projected inside a nearer building's silhouette.
		var unit_sp := cam.unproject_position(u.global_position + Vector3(0, 1.1, 0))
		var unit_d := cam.global_position.distance_to(u.global_position)
		for b in get_tree().get_nodes_in_group("buildings"):
			if not is_instance_valid(b) or not (b is BuildingActor):
				continue
			var bld := b as BuildingActor
			if cam.global_position.distance_to(bld.global_position) >= unit_d - 1.0:
				continue
			if _screen_overlaps_building(cam, unit_sp, bld):
				fade_ids[bld] = true
				u.occluded = true
	for b in get_tree().get_nodes_in_group("buildings"):
		if is_instance_valid(b) and b is BuildingActor:
			(b as BuildingActor).set_cutaway(fade_ids.has(b))

func _screen_overlaps_building(cam: Camera3D, unit_sp: Vector2, bld: BuildingActor) -> bool:
	var center := bld.global_position + Vector3(0, 3.0, 0)
	if cam.is_position_behind(center):
		return false
	var sp := cam.unproject_position(center)
	var extent := 78.0
	match bld.kind:
		BuildingActor.Kind.HQ:
			extent = 86.0
		BuildingActor.Kind.FACTORY:
			extent = 92.0
		BuildingActor.Kind.BARRACKS:
			extent = 84.0
		BuildingActor.Kind.DEPOT:
			extent = 80.0
	var dist := cam.global_position.distance_to(bld.global_position)
	var px := extent * (42.0 / maxf(dist, 12.0))
	return unit_sp.distance_to(sp) < px and unit_sp.y < sp.y + px * 0.35

func _update_heli_audio() -> void:
	var any := false
	for n in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(n) and n is UnitActor and (n as UnitActor).flying:
			any = true
			break
	AudioManager.set_heli_active(any)

func _update_box_rect() -> void:
	if box_rect == null:
		return
	if not boxing:
		box_rect.visible = false
		return
	var cur := get_viewport().get_mouse_position()
	var r := Rect2(box_start, cur - box_start).abs()
	box_rect.visible = r.size.length() > 8.0
	box_rect.position = r.position
	box_rect.size = r.size

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.physical_keycode == KEY_ESCAPE:
			_on_escape()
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
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("pause_game"):
		_on_escape()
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
		var hit_am := _pick(pos)
		var enemy_am := _enemy_from_hit(hit_am)
		if enemy_am and _has_combat_selection():
			_issue_attack_order(enemy_am)
		else:
			var p := camera_rig.get_ground_point(pos)
			_issue_move_formation(p, true)
			CombatFx.order_marker(fx_root, p, true)
		attack_move_armed = false
		return
	var drag := pos.distance_to(box_start)
	if drag > 12.0:
		_box_select(box_start, pos)
	else:
		_command_click(pos, true)

func _click_select(screen: Vector2) -> void:
	_command_click(screen, true)

func _click_hits_building(bld: BuildingActor, screen: Vector2, ground: Vector3) -> bool:
	if bld == null or not is_instance_valid(bld):
		return false
	var cam := camera_rig.camera
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 500.0)
	q.collision_mask = 4
	var ray := space.intersect_ray(q)
	if not ray.is_empty() and ray.get("collider") == bld:
		return true
	var half := bld.footprint_half()
	var local := ground - bld.global_position
	return absf(local.x) <= half.x + 0.8 and absf(local.z) <= half.z + 0.8

func _is_friendly_hit(hit: Node) -> bool:
	if hit is UnitActor and is_instance_valid(hit) and (hit as UnitActor).team == GameState.Team.PLAYER:
		return true
	if hit is BuildingActor and is_instance_valid(hit) and (hit as BuildingActor).team == GameState.Team.PLAYER:
		return true
	return false

func _select_friendly(hit: Node) -> void:
	var now := Time.get_ticks_msec()
	_clear_selection()
	inspected = null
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

func _try_harvest_click(hit: Node, ground: Vector3) -> bool:
	var any_harvester := false
	for u in selected_units:
		if is_instance_valid(u) and u.kind == UnitActor.Kind.HARVESTER:
			any_harvester = true
			break
	if not any_harvester:
		return false
	if hit is Node3D and is_instance_valid(hit) and (hit as Node).is_in_group("supply"):
		for u in selected_units:
			if is_instance_valid(u) and u.kind == UnitActor.Kind.HARVESTER:
				u.issue_harvest(hit)
		CombatFx.order_marker(fx_root, ground, false)
		AudioManager.play("radio", -10.0)
		return true
	for f in supply_fields:
		if not is_instance_valid(f):
			continue
		if f.global_position.distance_to(ground) < 6.0:
			for u in selected_units:
				if is_instance_valid(u) and u.kind == UnitActor.Kind.HARVESTER:
					u.issue_harvest(f)
			CombatFx.order_marker(fx_root, f.global_position, false)
			AudioManager.play("radio", -10.0)
			return true
	return false

func _issue_ground_move(ground: Vector3) -> void:
	_issue_move_formation(ground, false)
	CombatFx.order_marker(fx_root, ground, false)
	AudioManager.play("radio", -10.0)

func _command_click(screen: Vector2, left: bool) -> void:
	var hit := _pick(screen)
	var ground := camera_rig.get_ground_point(screen)
	var enemy := _enemy_from_hit(hit)
	if not selected_units.is_empty():
		if enemy and _has_combat_selection():
			_issue_attack_order(enemy)
			return
		if _try_harvest_click(hit, ground):
			return
		if left and hit is UnitActor and _is_friendly_hit(hit):
			_select_friendly(hit)
			return
		if left and hit is BuildingActor and _is_friendly_hit(hit) and _click_hits_building(hit as BuildingActor, screen, ground):
			_select_friendly(hit)
			return
		_issue_ground_move(ground)
		return
	if not left:
		if selected_building and is_instance_valid(selected_building) and hit == null:
			selected_building.set_rally(ground)
			show_rally(selected_building)
		return
	var now := Time.get_ticks_msec()
	if _is_friendly_hit(hit):
		_select_friendly(hit)
		return
	_clear_selection()
	inspected = null
	if enemy:
		inspected = enemy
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
			var sp := camera_rig.camera.unproject_position(n.global_position + Vector3(0, 1.1, 0))
			var pad := 10.0 if n.kind == UnitActor.Kind.INFANTRY else 14.0
			var grown := rect.grow(pad)
			if grown.has_point(sp):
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
	_command_click(screen, false)

func _issue_attack_order(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return
	var any := false
	for u in selected_units:
		if not is_instance_valid(u):
			continue
		if u.kind == UnitActor.Kind.HARVESTER:
			continue
		u.issue_attack(target)
		any = true
	if not any:
		return
	last_attack_order = target
	_set_attack_preview(target)
	attack_ring_flash = 0.38
	CombatFx.order_marker(fx_root, target.global_position, true)
	CombatFx.target_lock(fx_root, target.global_position)
	AudioManager.play("radio", -6.0)

func debug_select_units(units: Array) -> void:
	_clear_selection()
	for u in units:
		if u is UnitActor and is_instance_valid(u) and (u as UnitActor).team == GameState.Team.PLAYER:
			selected_units.append(u)
			(u as UnitActor).set_selected(true)

func debug_clear_selection() -> void:
	_clear_selection()

func debug_short_left_click_world(world: Vector3) -> bool:
	var cam := get_camera()
	if cam == null or not is_instance_valid(cam):
		return false
	var screen := cam.unproject_position(world + Vector3(0.0, 0.2, 0.0))
	box_start = screen
	boxing = false
	_left_release(screen)
	return true

func debug_short_right_click_world(world: Vector3) -> bool:
	var cam := get_camera()
	if cam == null or not is_instance_valid(cam):
		return false
	var screen := cam.unproject_position(world + Vector3(0.0, 0.2, 0.0))
	_right_click(screen)
	return true

func debug_click_target(target: Node3D, left: bool) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	preview_attack_target(target)
	if left:
		if _has_combat_selection() and _enemy_from_hit(target):
			_issue_attack_order(target)
			return last_attack_order == target
		return false
	if selected_units.is_empty():
		return false
	if _enemy_from_hit(target):
		_issue_attack_order(target)
		return last_attack_order == target
	return false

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
	var best_px := 38.0
	var prefer_enemy := _has_combat_selection()
	for n in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(n):
			continue
		var sp := cam.unproject_position(n.global_position + Vector3(0, 1.2, 0))
		var d := sp.distance_to(screen)
		var limit := 42.0 if n is UnitActor and (n as UnitActor).kind == UnitActor.Kind.INFANTRY else 36.0
		if prefer_enemy and n is UnitActor and (n as UnitActor).team != GameState.Team.PLAYER:
			limit += 8.0
		if d < limit and d < best_px:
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
	inspected = null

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

func _on_escape() -> void:
	if placing_kind >= 0:
		_cancel_place()
		return
	if not selected_units.is_empty() or (selected_building != null and is_instance_valid(selected_building)) or (inspected != null and is_instance_valid(inspected)):
		_clear_selection()
		attack_move_armed = false
		AudioManager.play("click", -8.0)
		return
	_toggle_pause()

func clear_selection() -> void:
	_clear_selection()
	attack_move_armed = false

func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	paused_overlay = get_tree().paused
	if hud and is_instance_valid(hud) and hud.has_method("set_paused"):
		hud.set_paused(paused_overlay)

func _build_hud() -> void:
	marker_overlay = UnitMarkerOverlay.new()
	marker_overlay.name = "UnitMarkers"
	var marker_layer := CanvasLayer.new()
	marker_layer.layer = 8
	marker_layer.add_child(marker_overlay)
	add_child(marker_layer)
	marker_overlay.setup(self)
	box_rect = ColorRect.new()
	box_rect.color = Color(0.35, 0.85, 0.45, 0.16)
	box_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_rect.visible = false
	marker_layer.add_child(box_rect)
	hud = load("res://scripts/ui/hud.gd").new()
	add_child(hud)
	hud.setup(self)

func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
