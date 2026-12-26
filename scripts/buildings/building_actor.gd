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
	_build_collision()
	_build_visual()
	_build_ring()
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

func _build_collision() -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	match kind:
		Kind.HQ:
			box.size = Vector3(12, 6, 10)
		Kind.DEPOT:
			box.size = Vector3(12, 5, 10)
		Kind.BARRACKS:
			box.size = Vector3(14, 5, 8)
		Kind.FACTORY:
			box.size = Vector3(15, 6, 12)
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
	AssetLib.fit_length(model, length)
	visual.add_child(model)
	radar = AssetLib.find_named(model, "radar") as Node3D
	AssetLib.tint_team(visual, team)
	if constructing:
		visual.scale = Vector3(1, 0.15, 1)
	progress_bar = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(6, 0.18, 0.18)
	progress_bar.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.3, 0.85, 1.0)
	progress_bar.material_override = mat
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
	mat.albedo_color = Color(0.3, 0.95, 0.45)
	ring.material_override = mat
	ring.position.y = 0.1
	ring.visible = false
	add_child(ring)

func set_selected(v: bool) -> void:
	selected = v
	ring.visible = v

func set_rally(pos: Vector3) -> void:
	rally_point = pos
	if battlefield and battlefield.has_method("show_rally"):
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
	hp -= amount
	if hp < max_hp * 0.55 and smoke == null:
		smoke = CombatFx.smoke_fire(self)
	if hp <= 0.0:
		die()

func die() -> void:
	if battlefield and battlefield.has_method("on_building_died"):
		battlefield.on_building_died(self)
	CombatFx.explosion(get_parent(), global_position + Vector3(0, 2, 0), true)
	queue_free()

func _process(delta: float) -> void:
	if GameState.match_over:
		return
	if radar:
		radar.rotate_y(delta * 0.7)
	if constructing:
		build_progress = minf(build_progress + delta / build_time, 1.0)
		visual.scale.y = lerpf(0.15, 1.0, build_progress)
		progress_bar.visible = true
		progress_bar.scale.x = build_progress
		if build_progress >= 1.0:
			constructing = false
			progress_bar.visible = false
			visual.scale = Vector3.ONE
			if battlefield and battlefield.has_method("on_building_complete"):
				battlefield.on_building_complete(self)
		return
	if kind == Kind.HQ:
		var income := 8.0 if team == GameState.Team.PLAYER else 7.0
		if GameState.is_easy() and team == GameState.Team.ENEMY:
			income = 5.0
		# accumulate fractional via stats timer on battlefield; simple integer drip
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
		if battlefield and battlefield.has_method("spawn_trained_unit"):
			battlefield.spawn_trained_unit(self, int(item["kind"]))
		if not queue.is_empty():
			train_left = float(queue[0]["time"])
