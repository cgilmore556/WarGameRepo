class_name UnitActor
extends CharacterBody3D

enum Kind { INFANTRY, TANK, ROCKET, APACHE, HARVESTER }

var kind: Kind = Kind.INFANTRY
var team: int = GameState.Team.PLAYER
var display_name: String = "Unit"
var max_hp: float = 100.0
var hp: float = 100.0
var speed: float = 8.0
var attack_range: float = 12.0
var damage: float = 10.0
var cooldown: float = 0.8
var cooldown_left: float = 0.0
var flying: bool = false
var selected: bool = false
var hovered: bool = false
var attack_target: Node3D
var move_target: Vector3
var has_move: bool = false
var attack_move: bool = false
var harvest_field: Node3D
var battlefield: Node
var visual: Node3D
var turret: Node3D
var gun: Node3D
var muzzle_point: Node3D
var gun_rest: Vector3 = Vector3.ZERO
var recoil: float = 0.0
var main_rotor: Node3D
var tail_rotor: Node3D
var launcher: Node3D
var launcher_rest_y: float = 0.0
var agent: NavigationAgent3D
var ring: MeshInstance3D
var hp_bar: MeshInstance3D
var hp_fill: MeshInstance3D
var hp_pip: MeshInstance3D
var walk_t: float = 0.0
var bank: float = 0.0
var cargo: int = 0
var harvest_state: String = "idle"
var harvest_timer: float = 0.0
var soldiers: Array[Node3D] = []
var occluded: bool = false
var los_repath_left: float = 0.0
var los_waypoint: Vector3 = Vector3.ZERO
var stuck_time: float = 0.0
var last_flat_pos: Vector3 = Vector3.ZERO

func setup(p_kind: Kind, p_team: int, battle: Node) -> void:
	kind = p_kind
	team = p_team
	battlefield = battle
	_configure_stats()
	max_hp *= GameState.hp_mult(team)
	hp = max_hp
	damage *= GameState.dmg_mult(team)
	collision_layer = 2
	collision_mask = 1
	_build_collision()
	_build_visual()
	_build_ring()
	_build_hp()
	if not flying:
		agent = NavigationAgent3D.new()
		agent.path_desired_distance = 1.4
		agent.target_desired_distance = 1.8
		agent.radius = 2.0 if kind == Kind.TANK else (0.7 if kind == Kind.INFANTRY else 1.6)
		agent.height = 2.0
		agent.avoidance_enabled = false
		add_child(agent)
	add_to_group("units")
	add_to_group("team_%d" % team)

func _configure_stats() -> void:
	match kind:
		Kind.INFANTRY:
			display_name = "Infantry Squad"
			max_hp = 140.0
			speed = 7.2
			attack_range = 14.0
			damage = 9.0
			cooldown = 0.55
		Kind.TANK:
			display_name = "Main Battle Tank"
			max_hp = 420.0
			speed = 6.4
			attack_range = 22.0
			damage = 38.0
			cooldown = 1.7
		Kind.ROCKET:
			display_name = "Rocket Artillery"
			max_hp = 210.0
			speed = 8.6
			attack_range = 32.0
			damage = 26.0
			cooldown = 2.4
		Kind.APACHE:
			display_name = "Apache Helicopter"
			max_hp = 260.0
			speed = 14.0
			attack_range = 24.0
			damage = 14.0
			cooldown = 0.22
			flying = true
		Kind.HARVESTER:
			display_name = "Supply Harvester"
			max_hp = 240.0
			speed = 7.0
			attack_range = 0.0
			damage = 0.0
			cooldown = 1.0

func _build_collision() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	match kind:
		Kind.INFANTRY:
			cap.radius = 0.7
			cap.height = 1.8
		Kind.TANK:
			cap.radius = 1.8
			cap.height = 2.6
		Kind.ROCKET, Kind.HARVESTER:
			cap.radius = 1.5
			cap.height = 2.4
		Kind.APACHE:
			cap.radius = 1.6
			cap.height = 2.2
	cs.shape = cap
	cs.position.y = 1.1
	add_child(cs)

func _build_visual() -> void:
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	match kind:
		Kind.INFANTRY:
			var offsets := [Vector3(-0.7, 0, 0.3), Vector3(0.7, 0, 0.3), Vector3(0, 0, -0.7)]
			for i in 3:
				var s := AssetLib.instantiate_model("soldier" if i != 1 else "soldier_alt")
				AssetLib.prepare_model(s, -1.0, 1.85)
				s.position += offsets[i]
				s.rotation.y = PI
				s.set_meta("base_y", s.position.y)
				visual.add_child(s)
				soldiers.append(s)
				var rifle := AssetLib.instantiate_model("rifle")
				AssetLib.prepare_model(rifle, 0.9, -1.0, false)
				rifle.position = Vector3(0.18, 1.12, 0.22)
				rifle.rotation_degrees = Vector3(-8, 90, 0)
				s.add_child(rifle)
		Kind.TANK:
			var t := AssetLib.instantiate_model("tank")
			AssetLib.prepare_model(t, 9.4)
			t.rotation.y = PI
			visual.add_child(t)
			turret = AssetLib.find_named(t, "turret") as Node3D
			gun = AssetLib.find_named(t, "gun") as Node3D
			_setup_tank_muzzle()
		Kind.ROCKET:
			var r := AssetLib.instantiate_model("rocket")
			AssetLib.prepare_model(r, 6.2)
			r.rotation.y = PI
			visual.add_child(r)
			launcher = AssetLib.find_named(r, "launcher") as Node3D
			if launcher:
				launcher_rest_y = launcher.rotation.y
			_setup_rocket_muzzle()
		Kind.APACHE:
			var a := AssetLib.instantiate_model("apache")
			AssetLib.prepare_model(a, 12.5)
			a.rotation.y = PI
			visual.add_child(a)
			main_rotor = AssetLib.find_named(a, "main_rotor") as Node3D
			tail_rotor = AssetLib.find_named(a, "tail_rotor") as Node3D
		Kind.HARVESTER:
			var h := AssetLib.instantiate_model("harvester")
			AssetLib.prepare_model(h, 7.4)
			h.rotation.y = PI
			visual.add_child(h)
	AssetLib.apply_xray(visual, team)
	var beacon_h := 2.15 if kind == Kind.INFANTRY else 3.15
	if kind == Kind.APACHE:
		beacon_h = 3.4
	AssetLib.add_team_beacon(visual, team, beacon_h, 0.12)
	AssetLib.add_faction_stripe(visual, team, Vector3(0.18, 0.08, 1.4), Vector3(0.0, 1.15 if kind != Kind.INFANTRY else 1.05, 0.0))

func _setup_tank_muzzle() -> void:
	if gun == null or not is_instance_valid(gun):
		return
	gun_rest = gun.position
	muzzle_point = Node3D.new()
	muzzle_point.name = "MuzzlePoint"
	# Barrel extends along local +Z; place the muzzle at the imported gun tip.
	muzzle_point.position = _gun_tip_local()
	gun.add_child(muzzle_point)

func _gun_tip_local() -> Vector3:
	var tip := Vector3(0.0, 0.0, 3.72)
	if gun == null or not is_instance_valid(gun):
		return tip
	var found := false
	var best_z := -INF
	var stack: Array[Node] = [gun]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			var local_xf := Transform3D.IDENTITY
			var walk: Node = mi
			while walk != null and walk != gun:
				if walk is Node3D:
					local_xf = (walk as Node3D).transform * local_xf
				walk = walk.get_parent()
			var aabb := mi.get_aabb()
			for i in 8:
				var corner := aabb.get_endpoint(i)
				var local := local_xf * corner
				if local.z > best_z:
					best_z = local.z
					tip = Vector3(local.x, local.y, local.z)
					found = true
	if not found:
		return Vector3(0.0, 0.0, 3.72)
	return tip

func _setup_rocket_muzzle() -> void:
	if launcher == null or not is_instance_valid(launcher):
		return
	muzzle_point = Node3D.new()
	muzzle_point.name = "MuzzlePoint"
	muzzle_point.position = Vector3(0.0, 0.55, 1.05)
	launcher.add_child(muzzle_point)

func barrel_forward() -> Vector3:
	if turret and is_instance_valid(turret):
		var fwd := turret.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() > 0.001:
			return fwd.normalized()
	if launcher and is_instance_valid(launcher):
		var lf := launcher.global_transform.basis.z
		lf.y = 0.0
		if lf.length() > 0.001:
			return lf.normalized()
	var hull := -global_transform.basis.z
	hull.y = 0.0
	return hull.normalized() if hull.length() > 0.001 else Vector3.FORWARD

func aim_error_to(target: Node3D) -> float:
	if target == null or not is_instance_valid(target):
		return PI
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length() < 0.05:
		return 0.0
	return absf(barrel_forward().angle_to(to.normalized()))

func _build_ring() -> void:
	ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.5 if kind != Kind.INFANTRY else 1.1
	torus.outer_radius = torus.inner_radius + 0.18
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var col := AssetLib.team_color(team)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.no_depth_test = true
	ring.material_override = mat
	ring.position.y = 0.08
	ring.visible = false
	add_child(ring)

func _build_hp() -> void:
	hp_bar = MeshInstance3D.new()
	var bg := BoxMesh.new()
	bg.size = Vector3(2.2, 0.12, 0.08)
	hp_bar.mesh = bg
	hp_bar.material_override = AssetLib.make_health_material(Color(0.08, 0.08, 0.08))
	hp_bar.position = Vector3(0, 3.4 if kind != Kind.INFANTRY else 2.3, 0)
	hp_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hp_bar)
	hp_fill = MeshInstance3D.new()
	var fill := BoxMesh.new()
	fill.size = Vector3(2.1, 0.08, 0.09)
	hp_fill.mesh = fill
	hp_fill.material_override = AssetLib.make_health_material(AssetLib.team_color(team))
	hp_bar.add_child(hp_fill)
	hp_pip = MeshInstance3D.new()
	var pip := BoxMesh.new()
	pip.size = Vector3(0.55, 0.1, 0.08)
	hp_pip.mesh = pip
	hp_pip.material_override = AssetLib.make_health_material(AssetLib.team_color(team))
	hp_pip.position = Vector3(0, 3.15 if kind != Kind.INFANTRY else 2.15, 0)
	hp_pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hp_pip)

func set_selected(v: bool) -> void:
	selected = v
	ring.visible = v

func set_hovered(v: bool) -> void:
	hovered = v

func issue_move(pos: Vector3, amove: bool = false) -> void:
	attack_target = null
	harvest_field = null
	harvest_state = "idle"
	move_target = pos
	has_move = true
	attack_move = amove
	los_repath_left = 0.0
	stuck_time = 0.0
	if agent:
		agent.target_position = pos

func issue_attack(target: Node3D) -> void:
	if target == null or not is_instance_valid(target) or target == self:
		return
	attack_target = target
	has_move = true
	attack_move = true
	move_target = target.global_position
	los_repath_left = 0.0
	stuck_time = 0.0
	if agent:
		agent.target_position = move_target

func issue_harvest(field: Node3D) -> void:
	if kind != Kind.HARVESTER or field == null or not is_instance_valid(field):
		return
	harvest_field = field
	harvest_state = "to_field"
	attack_target = null
	has_move = true
	move_target = field.global_position
	if agent:
		agent.target_position = move_target

func stop() -> void:
	has_move = false
	attack_move = false
	attack_target = null
	velocity = Vector3.ZERO

func take_damage(amount: float, _from_team: int) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	if hp <= 0.0:
		die()

func die() -> void:
	if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("on_unit_died"):
		battlefield.on_unit_died(self)
	var parent := get_parent()
	if parent != null and is_instance_valid(parent):
		CombatFx.explosion(parent, global_position, kind == Kind.TANK or kind == Kind.APACHE)
	queue_free()

func _physics_process(delta: float) -> void:
	if GameState.match_over:
		return
	cooldown_left = maxf(cooldown_left - delta, 0.0)
	_update_visuals(delta)
	_acquire_targets()
	if kind == Kind.HARVESTER:
		_harvest_think(delta)
	_combat(delta)
	_move(delta)
	_update_occlusion()
	_update_hp_bar()
	if flying:
		AudioManager.set_heli_active(true)

func _update_visuals(delta: float) -> void:
	walk_t += delta * (8.0 if has_move else 2.0)
	if kind == Kind.INFANTRY:
		for i in soldiers.size():
			var s := soldiers[i]
			if not is_instance_valid(s):
				continue
			var base_y := float(s.get_meta("base_y", s.position.y))
			s.position.y = base_y + absf(sin(walk_t + i)) * (0.08 if has_move else 0.02)
			s.rotation.x = sin(walk_t + i) * (0.08 if has_move else 0.0)
	if kind == Kind.APACHE:
		if main_rotor and is_instance_valid(main_rotor):
			main_rotor.rotate_y(delta * 28.0)
		if tail_rotor and is_instance_valid(tail_rotor):
			tail_rotor.rotate_x(delta * 36.0)
		var pitch_amt := -0.18 if has_move else 0.0
		visual.rotation.x = lerpf(visual.rotation.x, pitch_amt, delta * 3.0)
		visual.position.y = 0.15 * sin(walk_t * 0.7)
	_update_aim(delta)
	_update_recoil(delta)

func _update_aim(delta: float) -> void:
	if turret and is_instance_valid(turret):
		var desired := 0.0
		if is_instance_valid(attack_target):
			desired = _local_yaw_to(turret, attack_target.global_position)
			if gun and is_instance_valid(gun):
				var pitch := _gun_pitch_to(attack_target.global_position)
				gun.rotation.x = lerp_angle(gun.rotation.x, pitch, 1.0 - exp(-delta * 6.0))
		elif gun and is_instance_valid(gun):
			gun.rotation.x = lerp_angle(gun.rotation.x, 0.0, 1.0 - exp(-delta * 4.0))
		turret.rotation.y = lerp_angle(turret.rotation.y, desired, 1.0 - exp(-delta * 5.2))
	if launcher and is_instance_valid(launcher):
		if is_instance_valid(attack_target):
			var yaw := _local_yaw_to(launcher, attack_target.global_position)
			launcher.rotation.y = lerp_angle(launcher.rotation.y, yaw, 1.0 - exp(-delta * 3.6))
			var dist := global_position.distance_to(attack_target.global_position)
			var elev := clampf(-0.18 - dist * 0.012, -0.62, -0.22)
			launcher.rotation.x = lerpf(launcher.rotation.x, elev, 1.0 - exp(-delta * 3.2))
		else:
			launcher.rotation.y = lerp_angle(launcher.rotation.y, launcher_rest_y, 1.0 - exp(-delta * 3.0))
			launcher.rotation.x = lerpf(launcher.rotation.x, 0.0, 1.0 - exp(-delta * 3.0))

func _local_yaw_to(node: Node3D, world_pos: Vector3) -> float:
	var parent := node.get_parent() as Node3D
	if parent == null:
		return node.rotation.y
	var local := parent.to_local(world_pos) - node.position
	local.y = 0.0
	if local.length() < 0.05:
		return node.rotation.y
	# Turret/launcher barrels extend along local +Z.
	return atan2(local.x, local.z)

func _gun_pitch_to(world_pos: Vector3) -> float:
	if gun == null or not is_instance_valid(gun):
		return 0.0
	var parent := gun.get_parent() as Node3D
	if parent == null:
		return 0.0
	var local := parent.to_local(world_pos) - gun.position
	var flat := Vector2(local.x, local.z).length()
	return clampf(atan2(-local.y, maxf(flat, 0.05)), -0.28, 0.18)

func _update_recoil(delta: float) -> void:
	if gun == null or not is_instance_valid(gun):
		return
	recoil = lerpf(recoil, 0.0, 1.0 - exp(-delta * 10.0))
	gun.position = gun_rest + Vector3(0.0, 0.0, -recoil)

func _acquire_targets() -> void:
	if kind == Kind.HARVESTER:
		return
	if is_instance_valid(attack_target):
		return
	attack_target = null
	if not attack_move and not has_move:
		var foe := _nearest_enemy(attack_range)
		if foe:
			attack_target = foe
	elif attack_move:
		var foe2 := _nearest_enemy(attack_range * 1.15)
		if foe2:
			attack_target = foe2

func _nearest_enemy(radius: float) -> Node3D:
	var best: Node3D = null
	var best_d := radius
	for n in get_tree().get_nodes_in_group("units"):
		if n == self or not is_instance_valid(n):
			continue
		if int(n.get("team")) == team:
			continue
		var d := global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	for n in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(n):
			continue
		if int(n.get("team")) == team:
			continue
		var d := global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best

func needs_direct_los() -> bool:
	return kind == Kind.INFANTRY or kind == Kind.TANK

func _muzzle_origin() -> Vector3:
	if muzzle_point and is_instance_valid(muzzle_point):
		return muzzle_point.global_position
	if gun and is_instance_valid(gun):
		return gun.global_position
	if kind == Kind.APACHE:
		return global_position + (-global_transform.basis.z) * 2.4 + Vector3(0, 1.2, 0)
	return global_position + Vector3(0, 1.8, 0)

func has_clear_shot(target: Node3D) -> bool:
	return has_clear_shot_from(global_position, target)

func has_clear_shot_from(from_pos: Vector3, target: Node3D) -> bool:
	if not needs_direct_los():
		return true
	if target == null or not is_instance_valid(target):
		return false
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var from := from_pos + Vector3(0.0, 1.8, 0.0)
	if from_pos.distance_to(global_position) < 0.35:
		from = _muzzle_origin()
	var to := target.global_position + Vector3(0.0, 1.2, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 4
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return true
	var collider = hit.get("collider")
	if collider == target:
		return true
	if collider is BuildingActor:
		return false
	return true

func _shot_blocker(target: Node3D) -> BuildingActor:
	if not needs_direct_los() or target == null or not is_instance_valid(target):
		return null
	var space := get_world_3d().direct_space_state
	if space == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(_muzzle_origin(), target.global_position + Vector3(0.0, 1.2, 0.0))
	q.collision_mask = 4
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return null
	var collider = hit.get("collider")
	if collider is BuildingActor and collider != target:
		return collider as BuildingActor
	return null

func _find_clear_shot_waypoint(target: Node3D) -> Vector3:
	if target == null or not is_instance_valid(target):
		return global_position
	if has_clear_shot(target):
		return target.global_position
	var blocker := _shot_blocker(target)
	var center := target.global_position
	var radius := 10.0
	if blocker and is_instance_valid(blocker):
		center = blocker.global_position
		var half := blocker.footprint_half()
		radius = maxf(half.x, half.z) + (5.4 if kind == Kind.TANK else 3.8)
	var best := target.global_position
	var best_score := 1.0e9
	var found := false
	var map := get_world_3d().get_navigation_map()
	for i in 20:
		var ang := float(i) * TAU / 20.0
		var candidate := center + Vector3(cos(ang) * radius, 0.0, sin(ang) * radius)
		if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("height_at"):
			candidate.y = battlefield.height_at(candidate.x, candidate.z)
		var snapped := candidate
		if map.is_valid():
			snapped = NavigationServer3D.map_get_closest_point(map, candidate)
		if Vector2(snapped.x - candidate.x, snapped.z - candidate.z).length() > 3.2:
			continue
		if not has_clear_shot_from(snapped, target):
			continue
		var to_target := snapped.distance_to(target.global_position)
		var score := global_position.distance_to(snapped) + to_target * 0.2
		if to_target > attack_range * 0.92:
			score += 18.0
		if score < best_score:
			best_score = score
			best = snapped
			found = true
	if found:
		return best
	return target.global_position

func _combat(delta: float) -> void:
	if kind == Kind.HARVESTER:
		return
	if not is_instance_valid(attack_target):
		attack_target = null
		return
	los_repath_left = maxf(los_repath_left - delta, 0.0)
	var dist := global_position.distance_to(attack_target.global_position)
	var clear := has_clear_shot(attack_target)
	if dist > attack_range or not clear:
		if not clear:
			if los_repath_left <= 0.0 or global_position.distance_to(los_waypoint) < 2.2:
				los_waypoint = _find_clear_shot_waypoint(attack_target)
				los_repath_left = 0.35
			move_target = los_waypoint
		else:
			move_target = attack_target.global_position
		has_move = true
		if agent:
			agent.target_position = move_target
		return
	has_move = dist > attack_range * 0.82
	if cooldown_left > 0.0:
		return
	if kind == Kind.TANK and aim_error_to(attack_target) > 0.22:
		return
	if kind == Kind.ROCKET and aim_error_to(attack_target) > 0.35:
		return
	cooldown_left = cooldown
	_fire_at(attack_target)

func _fire_at(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	if needs_direct_los() and not has_clear_shot(target):
		return
	var muzzle := global_position + Vector3(0, 1.8, 0)
	if muzzle_point and is_instance_valid(muzzle_point):
		muzzle = muzzle_point.global_position
	elif gun and is_instance_valid(gun):
		muzzle = gun.global_position
	elif kind == Kind.APACHE:
		muzzle = global_position + (-global_transform.basis.z) * 2.4 + Vector3(0, 1.2, 0)
	var parent := get_parent()
	if parent == null or not is_instance_valid(parent):
		return
	CombatFx.muzzle(parent, muzzle)
	match kind:
		Kind.INFANTRY:
			AudioManager.play("rifle", -6.0)
			CombatFx.tracer(parent, muzzle, target.global_position + Vector3(0, 1.2, 0))
			if target.has_method("take_damage"):
				target.take_damage(damage, team)
		Kind.TANK:
			AudioManager.play("cannon", -2.0)
			recoil = 0.28
			_spawn_projectile(muzzle, target, damage, 2.2, false)
			if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("camera_shake"):
				battlefield.camera_shake(0.18)
		Kind.ROCKET:
			AudioManager.play("rocket", -3.0)
			_spawn_projectile(muzzle, target, damage, 5.5, true)
		Kind.APACHE:
			AudioManager.play("autocannon", -8.0)
			CombatFx.tracer(parent, muzzle, target.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.7, 0.2))
			if target.has_method("take_damage"):
				target.take_damage(damage, team)
			if randf() < 0.18:
				_spawn_projectile(muzzle, target, damage * 1.6, 2.8, false)

func _spawn_projectile(from: Vector3, target: Node3D, dmg: float, splash: float, arc: bool) -> void:
	if not is_instance_valid(target):
		return
	var parent := get_parent()
	if parent == null or not is_instance_valid(parent):
		return
	var p := CombatProjectile.new()
	parent.add_child(p)
	p.setup(from, target.global_position + Vector3(0, 1, 0), dmg, splash, team, target, arc, battlefield)

func _move(delta: float) -> void:
	var dest := move_target
	if flying:
		var hover := 11.0
		if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("height_at"):
			hover += battlefield.height_at(global_position.x, global_position.z)
		var target_pos := global_position
		if has_move:
			target_pos = Vector3(dest.x, hover, dest.z)
		else:
			target_pos.y = hover
		var to := target_pos - global_position
		if has_move and Vector2(to.x, to.z).length() < 2.0 and not is_instance_valid(attack_target):
			has_move = false
		var step := to.limit_length(speed * delta)
		global_position += step
		var face := Vector3.ZERO
		if is_instance_valid(attack_target):
			face = attack_target.global_position - global_position
		elif Vector2(to.x, to.z).length() > 0.4:
			face = Vector3(to.x, 0, to.z)
		if face.length() > 0.2:
			_turn_toward(face, delta, 4.6)
		return

	var y := global_position.y
	if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("height_at"):
		y = battlefield.height_at(global_position.x, global_position.z)
	if not has_move:
		velocity = _separation() * 0.55
		if velocity.length() > 0.05:
			move_and_slide()
		else:
			velocity = Vector3.ZERO
		global_position.y = y
		_align_to_terrain(delta)
		return
	var next := dest
	if agent:
		if agent.is_navigation_finished():
			if global_position.distance_to(Vector3(dest.x, y, dest.z)) < 2.2 and not is_instance_valid(attack_target):
				has_move = false
				velocity = Vector3.ZERO
				global_position.y = y
				return
		else:
			next = agent.get_next_path_position()
	var flat := Vector3(next.x - global_position.x, 0, next.z - global_position.z)
	var dir := Vector3.ZERO
	if flat.length() > 0.15:
		dir = flat.normalized()
		var sep := _separation()
		var steer := _building_steer(dir)
		velocity = (dir * speed + sep + steer).limit_length(speed * 1.2)
		var prev_yaw := rotation.y
		_turn_toward(dir, delta, 7.5 if kind == Kind.INFANTRY else 4.2)
		var yaw_delta := wrapf(rotation.y - prev_yaw, -PI, PI)
		bank = lerpf(bank, clampf(-yaw_delta * 2.2, -0.18, 0.18), delta * 6.0)
		visual.rotation.z = bank
	else:
		velocity = _separation() + _building_steer(Vector3.ZERO)
	var before := Vector3(global_position.x, 0.0, global_position.z)
	move_and_slide()
	global_position.y = y
	_apply_anti_stuck(delta, before, dir)
	_align_to_terrain(delta)

func _turn_toward(dir: Vector3, delta: float, rate: float) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.05:
		return
	var desired := atan2(-flat.x, -flat.z)
	rotation.y = lerp_angle(rotation.y, desired, 1.0 - exp(-delta * rate))
	rotation.x = 0.0
	rotation.z = 0.0

func _building_steer(desired: Vector3) -> Vector3:
	var steer := Vector3.ZERO
	var avoid := 2.8 if kind == Kind.TANK else (1.7 if kind == Kind.INFANTRY else 2.4)
	for n in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(n) or not (n is BuildingActor):
			continue
		var bld := n as BuildingActor
		var half := bld.footprint_half()
		var local := global_position - bld.global_position
		var closest := Vector3(clampf(local.x, -half.x, half.x), 0.0, clampf(local.z, -half.z, half.z))
		var away := Vector3(local.x - closest.x, 0.0, local.z - closest.z)
		var dist := away.length()
		if dist < 0.08:
			var push_x := half.x - absf(local.x)
			var push_z := half.z - absf(local.z)
			if push_x < push_z:
				away = Vector3(signf(local.x) if absf(local.x) > 0.01 else 1.0, 0.0, 0.0)
			else:
				away = Vector3(0.0, 0.0, signf(local.z) if absf(local.z) > 0.01 else 1.0)
			dist = 0.08
		if dist >= avoid:
			continue
		var normal := away.normalized()
		steer += normal * (avoid - dist) * 3.4
		var tangent := Vector3(-normal.z, 0.0, normal.x)
		if desired.length() > 0.05 and tangent.dot(desired) < 0.0:
			tangent = -tangent
		if desired.length() < 0.05 or desired.dot(-normal) > 0.12:
			steer += tangent * 2.4
	return steer.limit_length(speed * 0.85)

func _apply_anti_stuck(delta: float, before: Vector3, dir: Vector3) -> void:
	if not has_move:
		stuck_time = 0.0
		last_flat_pos = Vector3(global_position.x, 0.0, global_position.z)
		return
	var now := Vector3(global_position.x, 0.0, global_position.z)
	var moved := now.distance_to(before)
	if moved < 0.035 and velocity.length() > 0.35:
		stuck_time += delta
	else:
		stuck_time = 0.0
	last_flat_pos = now
	if stuck_time < 0.38:
		return
	var nudge := _building_steer(dir)
	if nudge.length() < 0.05:
		nudge = Vector3(-dir.z, 0.0, dir.x)
		if nudge.length() < 0.05:
			nudge = Vector3.RIGHT
	nudge = nudge.normalized()
	global_position += nudge * (1.15 if kind == Kind.TANK else 0.75)
	if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("height_at"):
		global_position.y = battlefield.height_at(global_position.x, global_position.z)
	stuck_time = 0.0
	if agent:
		agent.target_position = move_target

func _separation() -> Vector3:
	var push := Vector3.ZERO
	var radius := 1.7 if kind == Kind.INFANTRY else 3.1
	if kind == Kind.APACHE:
		radius = 3.6
	for n in get_tree().get_nodes_in_group("units"):
		if n == self or not is_instance_valid(n):
			continue
		var other := n as UnitActor
		if other == null:
			continue
		if flying != other.flying:
			continue
		var d := global_position - other.global_position
		d.y = 0.0
		var dist := d.length()
		if dist < 0.05 or dist > radius:
			continue
		push += d.normalized() * (radius - dist) * 2.4
	return push.limit_length(speed * 0.65)

func _align_to_terrain(delta: float) -> void:
	if battlefield == null or not is_instance_valid(battlefield) or not battlefield.has_method("terrain_normal"):
		return
	var n: Vector3 = battlefield.terrain_normal(global_position.x, global_position.z)
	var pitch := atan2(n.z, n.y) * 0.65
	visual.rotation.x = lerpf(visual.rotation.x, pitch, delta * 4.0)

func _harvest_think(delta: float) -> void:
	if harvest_state == "idle":
		if harvest_field == null and battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("nearest_supply"):
			var field: Node3D = battlefield.nearest_supply(global_position)
			if field and is_instance_valid(field):
				issue_harvest(field)
		return
	if harvest_state == "to_field":
		if is_instance_valid(harvest_field) and global_position.distance_to(harvest_field.global_position) < 6.0:
			has_move = false
			harvest_state = "gather"
			harvest_timer = 2.4 / GameState.harvest_mult(team)
		elif not is_instance_valid(harvest_field):
			harvest_field = null
			harvest_state = "idle"
	elif harvest_state == "gather":
		harvest_timer -= delta
		if harvest_timer <= 0.0:
			cargo = 80
			AudioManager.play("harvest", -8.0)
			harvest_state = "to_depot"
			var depot: Node3D = null
			if battlefield != null and is_instance_valid(battlefield):
				depot = battlefield.nearest_depot(team, global_position)
			if depot and is_instance_valid(depot):
				move_target = depot.global_position
				has_move = true
				if agent:
					agent.target_position = move_target
			else:
				harvest_state = "idle"
	elif harvest_state == "to_depot":
		var depot2: Node3D = null
		if battlefield != null and is_instance_valid(battlefield):
			depot2 = battlefield.nearest_depot(team, global_position)
		if depot2 and is_instance_valid(depot2) and global_position.distance_to(depot2.global_position) < 8.0:
			has_move = false
			GameState.add_funds(team, cargo)
			if team == GameState.Team.PLAYER:
				GameState.stats["supplies_harvested"] += cargo
			cargo = 0
			harvest_state = "to_field"
			if is_instance_valid(harvest_field):
				move_target = harvest_field.global_position
				has_move = true
				if agent:
					agent.target_position = move_target
			else:
				harvest_field = null
				harvest_state = "idle"
		elif depot2 == null or not is_instance_valid(depot2):
			harvest_state = "idle"

func _update_occlusion() -> void:
	occluded = false
	if battlefield == null or not is_instance_valid(battlefield) or not battlefield.has_method("get_camera"):
		return
	var cam: Camera3D = battlefield.get_camera()
	if cam == null or not is_instance_valid(cam):
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var from := cam.global_position
	var to := global_position + Vector3(0, 1.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 4
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	occluded = not hit.is_empty()

func _update_hp_bar() -> void:
	var ratio := clampf(hp / maxf(max_hp, 0.01), 0.0, 1.0)
	hp_fill.scale.x = ratio
	hp_fill.position.x = -(1.0 - ratio) * 1.05
	var show_bar := selected or hovered or hp < max_hp
	hp_bar.visible = show_bar
	hp_pip.visible = occluded and not show_bar
	if battlefield != null and is_instance_valid(battlefield) and battlefield.has_method("get_camera"):
		var cam: Camera3D = battlefield.get_camera()
		if cam and is_instance_valid(cam):
			AssetLib.safe_look_at(hp_bar, cam.global_position, Vector3.UP)
			AssetLib.safe_look_at(hp_pip, cam.global_position, Vector3.UP)
