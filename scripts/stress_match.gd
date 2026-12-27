extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://scenes/battlefield.tscn")
	if packed == null:
		push_error("battlefield scene missing")
		get_tree().quit(1)
		return
	var battle: Node = packed.instantiate()
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(1.2).timeout
	if battle.player_hq == null or battle.enemy_hq == null:
		push_error("HQ missing")
		get_tree().quit(1)
		return

	# Heavy mixed-arms spawn on both teams.
	var kinds := [
		UnitActor.Kind.INFANTRY,
		UnitActor.Kind.TANK,
		UnitActor.Kind.ROCKET,
		UnitActor.Kind.APACHE,
		UnitActor.Kind.HARVESTER,
	]
	for i in 6:
		battle.spawn_unit(kinds[i % kinds.size()], GameState.Team.PLAYER, Vector3(-18 + i * 2.0, 0, 8 - i))
		battle.spawn_unit(kinds[i % kinds.size()], GameState.Team.ENEMY, Vector3(-8 + i * 2.0, 0, 2 - i))

	# Construction + harvesting.
	GameState.player_funds = 5000
	GameState.enemy_funds = 5000
	battle.spawn_building(BuildingActor.Kind.DEPOT, GameState.Team.PLAYER, Vector3(-58, 0, 52), false)
	battle.spawn_building(BuildingActor.Kind.BARRACKS, GameState.Team.PLAYER, Vector3(-50, 0, 62), false)
	battle.spawn_building(BuildingActor.Kind.FACTORY, GameState.Team.ENEMY, Vector3(58, 0, -52), false)
	for n in get_tree().get_nodes_in_group("units"):
		if n is UnitActor and n.kind == UnitActor.Kind.HARVESTER:
			var field: Node3D = battle.nearest_supply(n.global_position)
			if field:
				n.issue_harvest(field)

	# Combat polish checks: turret tracking, click-to-attack, occlusion/cutaway.
	var polish_ok := await _check_combat_polish(battle)
	if not polish_ok:
		get_tree().quit(1)
		return

	var command_ok := await _check_click_move_and_pathing(battle)
	if not command_ok:
		get_tree().quit(1)
		return

	# Force close combat so rockets/shells are in flight.
	var attackers: Array[UnitActor] = []
	var victims: Array[UnitActor] = []
	for n in get_tree().get_nodes_in_group("units"):
		if n is UnitActor and n.kind != UnitActor.Kind.HARVESTER:
			if n.team == GameState.Team.PLAYER:
				attackers.append(n)
			else:
				victims.append(n)
	for i in mini(attackers.size(), victims.size()):
		if is_instance_valid(attackers[i]) and is_instance_valid(victims[i]):
			attackers[i].issue_attack(victims[i])
			victims[i].issue_attack(attackers[i])

	await get_tree().create_timer(1.4).timeout

	# Kill attackers while projectiles are still in the air.
	var killed := 0
	for u in attackers:
		if is_instance_valid(u) and (u.kind == UnitActor.Kind.ROCKET or u.kind == UnitActor.Kind.TANK or u.kind == UnitActor.Kind.APACHE):
			u.take_damage(9999.0, GameState.Team.ENEMY)
			killed += 1
	print("STRESS killed_attackers=", killed)
	await get_tree().create_timer(3.2).timeout

	# Keep AI thinking and a few more deaths.
	if battle.ai and is_instance_valid(battle.ai):
		battle.ai.wave_left = 0.05
		battle.ai.think_left = 0.05
	await get_tree().create_timer(2.4).timeout

	var units := get_tree().get_nodes_in_group("units").size()
	var buildings := get_tree().get_nodes_in_group("buildings").size()
	print("STRESS units=", units, " buildings=", buildings, " funds=", GameState.player_funds)
	if buildings < 2:
		push_error("Stress buildings missing")
		get_tree().quit(1)
		return
	print("STRESS_OK")
	AudioManager.shutdown()
	battle.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0)

func _check_combat_polish(battle: Node) -> bool:
	# 1) Tank turret yaw tracks an enemy target.
	var tank: UnitActor = battle.spawn_unit(UnitActor.Kind.TANK, GameState.Team.PLAYER, Vector3(-40, 0, 20))
	var prey: UnitActor = battle.spawn_unit(UnitActor.Kind.INFANTRY, GameState.Team.ENEMY, Vector3(-28, 0, 32))
	await get_tree().physics_frame
	await get_tree().physics_frame
	if tank.turret == null or not is_instance_valid(tank.turret):
		push_error("Tank turret node missing")
		return false
	if tank.muzzle_point == null or not is_instance_valid(tank.muzzle_point):
		push_error("Tank MuzzlePoint missing")
		return false
	prey.hp = 9999.0
	prey.max_hp = 9999.0
	tank.hp = 9999.0
	tank.issue_attack(prey)
	await get_tree().create_timer(1.6).timeout
	if not is_instance_valid(tank) or not is_instance_valid(prey):
		push_error("Turret test units died too early")
		return false
	var err := tank.aim_error_to(prey)
	print("STRESS turret_aim_error=", err)
	if err > 0.35:
		push_error("Tank turret did not track target")
		return false

	# 2) Left and right click attack orders + red target ring.
	var friend: UnitActor = battle.spawn_unit(UnitActor.Kind.INFANTRY, GameState.Team.PLAYER, Vector3(-36, 0, 18))
	var foe: UnitActor = battle.spawn_unit(UnitActor.Kind.INFANTRY, GameState.Team.ENEMY, Vector3(-30, 0, 18))
	await get_tree().process_frame
	battle.debug_select_units([friend])
	battle.preview_attack_target(foe)
	if not battle.is_attack_ring_visible():
		push_error("Attack target ring not shown on hover preview")
		return false
	if not battle.debug_click_target(foe, true):
		push_error("Left-click attack order failed")
		return false
	if friend.attack_target != foe:
		push_error("Left-click did not issue attack")
		return false
	if not battle.is_attack_ring_visible():
		push_error("Attack ring missing after left-click")
		return false
	friend.stop()
	if not battle.debug_click_target(foe, false):
		push_error("Right-click attack order failed")
		return false
	if friend.attack_target != foe:
		push_error("Right-click did not issue attack")
		return false
	print("STRESS click_attack_ok")

	# 3) Occluded units trigger building fade and keep markers alive.
	if battle.player_hq == null or not is_instance_valid(battle.player_hq):
		push_error("Player HQ missing for occlusion check")
		return false
	battle.camera_rig.snap_to(battle.player_hq.global_position)
	var hidden: UnitActor = battle.spawn_unit(UnitActor.Kind.INFANTRY, GameState.Team.PLAYER, battle.player_hq.global_position + Vector3(0, 0, -9))
	await get_tree().create_timer(0.55).timeout
	battle._update_cutaway()
	hidden._update_occlusion()
	var markers := 0
	if battle.marker_overlay:
		markers = int(battle.marker_overlay.marker_count)
	print("STRESS occluded=", hidden.occluded, " fade=", battle.player_hq.fade_alpha, " markers=", markers)
	if markers <= 0:
		push_error("Unit markers did not render")
		return false
	if not hidden.occluded and battle.player_hq.fade_alpha > 0.92:
		push_error("Occluded unit did not trigger fade/markers")
		return false
	var mesh_n := AssetLib.count_mesh_instances(hidden.visual)
	var xray_n := AssetLib.count_xray_instances(hidden.visual)
	print("STRESS infantry_meshes=", mesh_n, " xray=", xray_n)
	if xray_n < 1:
		push_error("Infantry x-ray silhouette missing")
		return false
	print("STRESS polish_ok")
	return true

func _check_click_move_and_pathing(battle: Node) -> bool:
	# 1) Short left-click on empty ground moves the selected unit and keeps it selected.
	var mover: UnitActor = battle.spawn_unit(UnitActor.Kind.INFANTRY, GameState.Team.PLAYER, Vector3(-46, 0, -8))
	await get_tree().physics_frame
	await get_tree().physics_frame
	battle.debug_select_units([mover])
	var dest := Vector3(-32, 0, -8)
	var start := mover.global_position
	battle.camera_rig.snap_to(dest)
	await get_tree().process_frame
	await get_tree().process_frame
	if not battle.debug_short_left_click_world(dest):
		push_error("Left-click ground debug helper failed")
		return false
	if battle.selected_units.size() != 1 or battle.selected_units[0] != mover or not mover.selected:
		push_error("Left-click ground deselected the unit")
		return false
	if not mover.has_move:
		push_error("Left-click ground did not issue a move order")
		return false
	await get_tree().create_timer(2.0).timeout
	if not is_instance_valid(mover):
		push_error("Move-test unit died")
		return false
	var traveled := mover.global_position.distance_to(start)
	var remain := Vector2(mover.global_position.x - dest.x, mover.global_position.z - dest.z).length()
	print("STRESS click_move traveled=", traveled, " remain=", remain, " selected=", mover.selected)
	if traveled < 5.0:
		push_error("Left-click ground unit did not move")
		return false
	if remain > 6.5:
		push_error("Left-click ground unit did not reach the clicked position")
		return false
	if not mover.selected or battle.selected_units.is_empty():
		push_error("Unit lost selection after moving")
		return false
	print("STRESS left_click_move_ok")

	# 2) Tank on the far side of a building must path around, get LOS, and engage.
	var wall: BuildingActor = battle.spawn_building(BuildingActor.Kind.DEPOT, GameState.Team.PLAYER, Vector3(30, 0, 38), true)
	if battle.has_method("bake_nav"):
		battle.bake_nav()
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().create_timer(0.2).timeout
	var tank: UnitActor = battle.spawn_unit(UnitActor.Kind.TANK, GameState.Team.PLAYER, Vector3(30, 0, 28))
	var foe: UnitActor = battle.spawn_unit(UnitActor.Kind.INFANTRY, GameState.Team.ENEMY, Vector3(30, 0, 48))
	await get_tree().physics_frame
	await get_tree().physics_frame
	if wall == null or not is_instance_valid(wall):
		push_error("Pathing test building missing")
		return false
	tank.hp = 9999.0
	tank.max_hp = 9999.0
	foe.hp = 9999.0
	foe.max_hp = 9999.0
	foe.stop()
	var tank_start := tank.global_position
	var foe_hp := foe.hp
	var start_dist := tank.global_position.distance_to(foe.global_position)
	print("STRESS los_setup dist=", start_dist, " range=", tank.attack_range, " clear=", tank.has_clear_shot(foe))
	if start_dist > tank.attack_range:
		push_error("Tank pathing test units are not within attack range")
		return false
	if tank.has_clear_shot(foe):
		push_error("Tank pathing test started with a clear shot through the building")
		return false
	tank.issue_attack(foe)
	var moved_around := false
	var got_clear := false
	var elapsed := 0.0
	while elapsed < 10.0:
		await get_tree().create_timer(0.2).timeout
		elapsed += 0.2
		if not is_instance_valid(tank) or not is_instance_valid(foe):
			push_error("Tank pathing test units died")
			return false
		foe.stop()
		var drift := tank.global_position.distance_to(tank_start)
		var lateral := absf(tank.global_position.x - 30.0)
		if drift > 4.0 and lateral > 3.5:
			moved_around = true
		if tank.has_clear_shot(foe):
			got_clear = true
		if got_clear and foe.hp < foe_hp - 1.0:
			break
	var end_drift := tank.global_position.distance_to(tank_start)
	print("STRESS tank_path drift=", end_drift, " x=", tank.global_position.x, " z=", tank.global_position.z, " clear=", tank.has_clear_shot(foe), " foe_hp=", foe.hp, " moved_around=", moved_around, " got_clear=", got_clear)
	if not moved_around:
		push_error("Tank did not move around the building")
		return false
	if not got_clear:
		push_error("Tank never achieved clear line of sight")
		return false
	if foe.hp >= foe_hp - 1.0:
		push_error("Tank did not damage the enemy after flanking")
		return false
	print("STRESS tank_building_path_ok")
	return true
