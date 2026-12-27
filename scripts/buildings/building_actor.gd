class_name BuildingActor
extends StaticBody3D

enum Kind { HQ, DEPOT, BARRACKS, FACTORY }

var kind: Kind = Kind.HQ
var team: int = GameState.Team.PLAYER
var display_name: String = "Building"
var max_hp: float = 1200.0
var hp: float = 1200.0
var selected: bool = false
var constructing: bool = false
var build_time: float = 8.0
var build_progress: float = 1.0
var rally_point: Vector3
var queue: Array[Dictionary] = []
var train_left: float = 0.0
var battlefield: Node
var visual: Node3D
var ring: MeshInstance3D
var smoke: GPUParticles3D
var ghost: bool = false
var radar: Node3D
var progress_bar: MeshInstance3D
var hp_bar: MeshInstance3D
var hp_fill: MeshInstance3D
var fade_alpha: float = 1.0
var fade_target: float = 1.0
var occluding_units: bool = false
const CUTAWAY_ALPHA := 0.38

const COSTS := {
	Kind.HQ: 0,
	Kind.DEPOT: 400,
	Kind.BARRACKS: 350,
	Kind.FACTORY: 800,
}

func setup(p_kind: Kind, p_team: int, battle: Node, start_complete: bool = true) -> void:
	kind = p_kind
	team = p_team
	battlefield = battle
	_configure()
	max_hp *= GameState.hp_mult(team)
	hp = max_hp
	collision_layer = 4
	collision_mask = 0
	constructing = not start_complete
	build_progress = 1.0 if start_complete else 0.0
	_build_foundation()
	_build_collision()
	_build_visual()
	_build_ring()
	_build_hp()
	AssetLib.uniquify_materials(self)
	rally_point = global_position + Vector3(8 if team == GameState.Team.PLAYER else -8, 0, 0)
	add_to_group("buildings")
	add_to_group("team_%d" % team)
	if kind == Kind.HQ:
		add_to_group("hq")

func _configure() -> void:
	match kind:
		Kind.HQ:
			display_name = "Command HQ"
			max_hp = 1800.0
			build_time = 1.0
		Kind.DEPOT:
			display_name = "Supply Depot"
			max_hp = 1100.0
			build_time = 10.0
		Kind.BARRACKS:
			display_name = "Barracks"
			max_hp = 1000.0
			build_time = 9.0
		Kind.FACTORY:
			display_name = "War Factory"
			max_hp = 1400.0
			build_time = 14.0

func _pad_size() -> Vector3:
	match kind:
		Kind.HQ:
			return Vector3(18.0, 0.28, 16.0)
		Kind.DEPOT:
			return Vector3(17.0, 0.26, 15.0)
		Kind.BARRACKS:
			return Vector3(18.5, 0.26, 13.5)
		Kind.FACTORY:
			return Vector3(20.0, 0.28, 17.0)
	return Vector3(16, 0.26, 14)

func _build_foundation() -> void:
	var pad_size := _pad_size()
	var pad := MeshInstance3D.new()
	pad.name = "FoundationPad"
	var box := BoxMesh.new()
	box.size = pad_size
	pad.mesh = box
	var mat := StandardMaterial3D.new()
	var concrete: Texture2D = load("res://assets/textures/concrete_floor_worn_001/concrete_floor_worn_001_diff_1k.jpg")
	var nrm: Texture2D = load("res://assets/textures/concrete_floor_worn_001/concrete_floor_worn_001_nor_gl_1k.jpg")
	var rough: Texture2D = load("res://assets/textures/concrete_floor_worn_001/concrete_floor_worn_001_rough_1k.jpg")
	mat.albedo_texture = concrete
	mat.normal_enabled = nrm != null
	mat.normal_texture = nrm
	mat.roughness_texture = rough
	mat.albedo_color = Color(0.78, 0.74, 0.66)
	mat.metallic = 0.04
	mat.roughness = 0.88
	mat.uv1_scale = Vector3(3.2, 3.2, 3.2)
	pad.material_override = mat
	pad.position.y = pad_size.y * 0.5 - 0.04
	add_child(pad)
	var apron := MeshInstance3D.new()
	var apron_mesh := BoxMesh.new()
	apron_mesh.size = Vector3(pad_size.x + 3.4, 0.08, pad_size.z + 3.4)
	apron.mesh = apron_mesh
	var amat := StandardMaterial3D.new()
	amat.albedo_texture = load("res://assets/textures/asphalt_02/asphalt_02_diff_1k.jpg")
	amat.albedo_color = Color(0.55, 0.5, 0.42)
	amat.roughness = 0.9
	amat.metallic = 0.02
	amat.uv1_scale = Vector3(4, 4, 4)
	apron.material_override = amat
	apron.position.y = 0.02
	add_child(apron)
	for i in 4:
		var bag := AssetLib.instantiate_model("sandbag_wall")
		AssetLib.prepare_model(bag, 4.2)
		var ang := float(i) * PI * 0.5
		bag.position = Vector3(cos(ang) * (pad_size.x * 0.42), 0.12, sin(ang) * (pad_size.z * 0.42))
		bag.rotation.y = ang
		add_child(bag)
	var mark := MeshInstance3D.new()
	var mark_mesh := BoxMesh.new()
	mark_mesh.size = Vector3(pad_size.x * 0.55, 0.03, 0.28)
	mark.mesh = mark_mesh
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.82, 0.74, 0.28)
	mmat.roughness = 0.8
	mark.material_override = mmat
	mark.position = Vector3(0, pad_size.y + 0.01, pad_size.z * 0.28)
	add_child(mark)

func collision_size() -> Vector3:
	match kind:
		Kind.HQ:
			return Vector3(13.5, 7.2, 12.0)
		Kind.DEPOT:
			return Vector3(13.5, 6.4, 12.0)
		Kind.BARRACKS:
			return Vector3(15.5, 6.6, 10.0)
		Kind.FACTORY:
			return Vector3(16.5, 7.4, 13.5)
	return Vector3(13.5, 6.4, 12.0)

func footprint_half() -> Vector3:
	var size := collision_size()
	return Vector3(size.x * 0.5, 0.0, size.z * 0.5)

func disable_collision() -> void:
	collision_layer = 0
	collision_mask = 0
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = true

func _build_collision() -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = collision_size()
	cs.shape = box
	cs.position.y = box.size.y * 0.5
	add_child(cs)

func _build_visual() -> void:
	visual = Node3D.new()
	add_child(visual)
	var key := "hq"
	var length := 14.0
	match kind:
		Kind.HQ:
			key = "hq"
			length = 14.0
		Kind.DEPOT:
			key = "depot"
			length = 13.0
		Kind.BARRACKS:
			key = "barracks"
			length = 16.0
		Kind.FACTORY:
			key = "factory"
			length = 16.0
	var model := AssetLib.instantiate_model(key)
	AssetLib.prepare_model(model, length)
	visual.add_child(model)
	radar = AssetLib.find_named(model, "radar") as Node3D
	AssetLib.add_team_beacon(visual, team, 7.4 if kind != Kind.FACTORY else 8.2, 0.22)
	AssetLib.add_faction_stripe(visual, team, Vector3(2.4, 0.18, 0.12), Vector3(0.0, 3.4, 4.2))
	if constructing:
		visual.scale = Vector3(1, 0.15, 1)
	progress_bar = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(6, 0.18, 0.18)
	progress_bar.mesh = bm
	progress_bar.material_override = AssetLib.make_health_material(Color(0.3, 0.85, 1.0))
	progress_bar.position = Vector3(0, 7.2, 0)
	progress_bar.visible = constructing
	add_child(progress_bar)

func _build_ring() -> void:
	ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 7.2
	torus.outer_radius = 7.5
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var col := AssetLib.team_color(team)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.no_depth_test = true
	ring.material_override = mat
	ring.position.y = 0.18
	ring.visible = false
	add_child(ring)

func _build_hp() -> void:
	hp_bar = MeshInstance3D.new()
	var bg := BoxMesh.new()
	bg.size = Vector3(5.4, 0.16, 0.1)
	hp_bar.mesh = bg
	hp_bar.material_override = AssetLib.make_health_material(Color(0.08, 0.08, 0.08))
	hp_bar.position = Vector3(0, 8.0, 0)
	add_child(hp_bar)
	hp_fill = MeshInstance3D.new()
	var fill := BoxMesh.new()
	fill.size = Vector3(5.2, 0.1, 0.11)
	hp_fill.mesh = fill
	hp_fill.material_override = AssetLib.make_health_material(AssetLib.team_color(team))
	hp_bar.add_child(hp_fill)

func set_selected(v: bool) -> void:
	selected = v
	ring.visible = v

func set_cutaway(active: bool) -> void:
	occluding_units = active
	fade_target = CUTAWAY_ALPHA if active else 1.0

func is_faded() -> bool:
	return fade_alpha < 0.92

func set_rally(pos: Vector3) -> void:
	rally_point = pos
	if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("show_rally"):
		battlefield.show_rally(self)

func enqueue(unit_kind: int, cost: int, time: float) -> bool:
	if constructing:
		return false
	if not GameState.spend(team, cost):
		return false
	queue.append({"kind": unit_kind, "time": time, "cost": cost})
	if train_left <= 0.0:
		train_left = time
	return true

func take_damage(amount: float, _from_team: int) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	if hp < max_hp * 0.55 and smoke == null:
		smoke = CombatFx.smoke_fire(self)
	if hp <= 0.0:
		die()

func die() -> void:
	disable_collision()
	if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("on_building_died"):
		battlefield.on_building_died(self)
	var parent := get_parent()
	if parent != null and is_instance_valid(parent):
		CombatFx.explosion(parent, global_position + Vector3(0, 2, 0), true)
	queue_free()

func _process(delta: float) -> void:
	if GameState.match_over:
		return
	_update_fade(delta)
	if radar and is_instance_valid(radar):
		radar.rotate_y(delta * 0.7)
	_update_hp_bar()
	if constructing:
		build_progress = minf(build_progress + delta / build_time, 1.0)
		visual.scale.y = lerpf(0.15, 1.0, build_progress)
		progress_bar.visible = true
		progress_bar.scale.x = build_progress
		if build_progress >= 1.0:
			constructing = false
			progress_bar.visible = false
			visual.scale = Vector3.ONE
			if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("on_building_complete"):
				battlefield.on_building_complete(self)
		return
	if kind == Kind.HQ:
		var income := 8.0 if team == GameState.Team.PLAYER else 7.0
		if GameState.is_easy() and team == GameState.Team.ENEMY:
			income = 5.0
		if Engine.get_process_frames() % 60 == 0:
			GameState.add_funds(team, int(income))
	if queue.is_empty():
		progress_bar.visible = false
		return
	train_left -= delta
	progress_bar.visible = true
	var total: float = float(queue[0]["time"])
	progress_bar.scale.x = 1.0 - clampf(train_left / maxf(total, 0.01), 0.0, 1.0)
	if train_left <= 0.0:
		var item: Dictionary = queue.pop_front()
		if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("spawn_trained_unit"):
			battlefield.spawn_trained_unit(self, int(item["kind"]))
		if not queue.is_empty():
			train_left = float(queue[0]["time"])

func _update_fade(delta: float) -> void:
	if absf(fade_alpha - fade_target) < 0.004:
		if fade_alpha != fade_target:
			fade_alpha = fade_target
			_apply_fade_alpha()
		return
	fade_alpha = lerpf(fade_alpha, fade_target, 1.0 - exp(-delta * 8.0))
	_apply_fade_alpha()

func _apply_fade_alpha() -> void:
	if visual and is_instance_valid(visual):
		AssetLib.set_tree_alpha(visual, fade_alpha)
	for c in get_children():
		if c == visual or c == ring or c == hp_bar or c == progress_bar:
			continue
		if c is CollisionShape3D:
			continue
		AssetLib.set_tree_alpha(c, fade_alpha)

func _update_hp_bar() -> void:
	if hp_bar == null:
		return
	var ratio := clampf(hp / maxf(max_hp, 0.01), 0.0, 1.0)
	hp_fill.scale.x = ratio
	hp_fill.position.x = -(1.0 - ratio) * 2.6
	hp_bar.visible = selected or hp < max_hp
	if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("get_camera"):
		var cam: Camera3D = battlefield.get_camera()
		if cam and is_instance_valid(cam):
			AssetLib.safe_look_at(hp_bar, cam.global_position, Vector3.UP)
			AssetLib.safe_look_at(progress_bar, cam.global_position, Vector3.UP)
