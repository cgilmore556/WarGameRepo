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
