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
	await get_tree().create_timer(2.5).timeout
	var units := get_tree().get_nodes_in_group("units").size()
	var buildings := get_tree().get_nodes_in_group("buildings").size()
	var supplies := get_tree().get_nodes_in_group("supply").size()
	print("SMOKE units=", units, " buildings=", buildings, " supplies=", supplies, " funds=", GameState.player_funds)
	if units < 6 or buildings < 2 or supplies < 3:
		push_error("Match spawn incomplete")
		get_tree().quit(1)
		return
	if battle.player_hq == null or battle.enemy_hq == null:
		push_error("HQ missing")
		get_tree().quit(1)
		return
	for n in get_tree().get_nodes_in_group("units"):
		if n is UnitActor and n.team == GameState.Team.PLAYER and n.kind == UnitActor.Kind.INFANTRY:
			n.issue_move(n.global_position + Vector3(8, 0, -8))
			break
	await get_tree().create_timer(1.5).timeout
	print("SMOKE_OK")
	AudioManager.shutdown()
	battle.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0)
