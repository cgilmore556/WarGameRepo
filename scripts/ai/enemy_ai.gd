class_name EnemyAI
extends Node

var battlefield: Node
var think_left: float = 1.5
var wave_left: float = 28.0
var built_depot: bool = false
var built_rax: bool = false
var built_factory: bool = false

func setup(battle: Node) -> void:
	battlefield = battle
	wave_left = 40.0 if GameState.is_easy() else 26.0

func _process(delta: float) -> void:
	if GameState.match_over or battlefield == null or not is_instance_valid(battlefield):
		return
	think_left -= delta
	wave_left -= delta
	if think_left <= 0.0:
		think_left = 1.6 if GameState.is_easy() else 1.1
		_economy()
		_train()
		_defend()
	if wave_left <= 0.0:
		wave_left = 48.0 if GameState.is_easy() else 32.0
		_launch_wave()

func _economy() -> void:
	var hq: BuildingActor = battlefield.enemy_hq
	if hq == null or not is_instance_valid(hq):
		return
	if not built_depot and GameState.enemy_funds >= 400:
		if battlefield.ai_build(BuildingActor.Kind.DEPOT, hq.global_position + Vector3(-14, 0, 10)):
			built_depot = true
	elif built_depot and not built_rax and GameState.enemy_funds >= 350:
		if battlefield.ai_build(BuildingActor.Kind.BARRACKS, hq.global_position + Vector3(12, 0, 12)):
			built_rax = true
	elif built_rax and not built_factory and GameState.enemy_funds >= 800:
		if battlefield.ai_build(BuildingActor.Kind.FACTORY, hq.global_position + Vector3(-12, 0, -12)):
			built_factory = true
	# keep harvesters working
	for u in get_tree().get_nodes_in_group("team_%d" % GameState.Team.ENEMY):
		if not is_instance_valid(u):
			continue
		if u is UnitActor and (u as UnitActor).kind == UnitActor.Kind.HARVESTER:
			var h := u as UnitActor
			if h.harvest_state == "idle":
				var field: Node3D = battlefield.nearest_supply(h.global_position)
				if field and is_instance_valid(field):
					h.issue_harvest(field)

func _train() -> void:
	var rax: BuildingActor = battlefield.find_building(GameState.Team.ENEMY, BuildingActor.Kind.BARRACKS)
	var fac: BuildingActor = battlefield.find_building(GameState.Team.ENEMY, BuildingActor.Kind.FACTORY)
	var depot: BuildingActor = battlefield.find_building(GameState.Team.ENEMY, BuildingActor.Kind.DEPOT)
	var harvesters := _count_kind(UnitActor.Kind.HARVESTER)
	if depot and is_instance_valid(depot) and harvesters < (2 if GameState.is_easy() else 3) and GameState.enemy_funds >= 300:
		depot.enqueue(UnitActor.Kind.HARVESTER, 300, 8.0)
	if rax and is_instance_valid(rax) and rax.queue.size() < 2 and GameState.enemy_funds >= 120:
		rax.enqueue(UnitActor.Kind.INFANTRY, 120, 5.0)
	if fac and is_instance_valid(fac) and fac.queue.size() < 2:
		var roll := randf()
		if roll < 0.4 and GameState.enemy_funds >= 500:
			fac.enqueue(UnitActor.Kind.TANK, 500, 10.0)
		elif roll < 0.7 and GameState.enemy_funds >= 420:
			fac.enqueue(UnitActor.Kind.ROCKET, 420, 9.0)
		elif GameState.enemy_funds >= 650:
			fac.enqueue(UnitActor.Kind.APACHE, 650, 12.0)

func _defend() -> void:
	var hq: BuildingActor = battlefield.enemy_hq
	if hq == null or not is_instance_valid(hq):
		return
	var threat: UnitActor = null
	for n in get_tree().get_nodes_in_group("team_%d" % GameState.Team.PLAYER):
		if not is_instance_valid(n):
			continue
		if n is UnitActor and n.global_position.distance_to(hq.global_position) < 38.0:
			threat = n
			break
	if threat == null or not is_instance_valid(threat):
		return
	for n in get_tree().get_nodes_in_group("team_%d" % GameState.Team.ENEMY):
		if not is_instance_valid(n):
			continue
		if n is UnitActor:
			var u := n as UnitActor
			if u.kind != UnitActor.Kind.HARVESTER:
				if not is_instance_valid(u.attack_target) or u.global_position.distance_to(threat.global_position) < 42.0:
					u.issue_attack(threat)

func _launch_wave() -> void:
	var target: Node3D = battlefield.player_hq
	if target == null or not is_instance_valid(target):
		return
	var army: Array[UnitActor] = []
	for n in get_tree().get_nodes_in_group("team_%d" % GameState.Team.ENEMY):
		if not is_instance_valid(n):
			continue
		if n is UnitActor:
			var u := n as UnitActor
			if u.kind != UnitActor.Kind.HARVESTER:
				army.append(u)
	var cap := 5 if GameState.is_easy() else 10
	var sent := 0
	army.sort_custom(func(a: UnitActor, b: UnitActor) -> bool:
		return a.global_position.distance_to(target.global_position) < b.global_position.distance_to(target.global_position)
	)
	for u in army:
		if not is_instance_valid(u) or not is_instance_valid(target):
			continue
		if is_instance_valid(u.attack_target) and u.attack_target is UnitActor:
			continue
		u.issue_attack(target)
		sent += 1
		if sent >= cap:
			break
	wave_left = 36.0 if GameState.is_easy() else 24.0

func _count_kind(kind: int) -> int:
	var c := 0
	for n in get_tree().get_nodes_in_group("team_%d" % GameState.Team.ENEMY):
		if is_instance_valid(n) and n is UnitActor and (n as UnitActor).kind == kind:
			c += 1
	return c
