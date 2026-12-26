extends SceneTree

func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/battlefield.tscn")
	if packed == null:
		push_error("battlefield scene missing")
		quit(1)
		return
	var battle: Node = packed.instantiate()
	root.add_child(battle)
	await process_frame
	await process_frame
	await create_timer(2.5).timeout
	var units := get_nodes_in_group("units").size()
	var buildings := get_nodes_in_group("buildings").size()
	var supplies := get_nodes_in_group("supply").size()
	var gs = root.get_node_or_null("GameState")
	var funds = gs.player_funds if gs else -1
	print("SMOKE units=", units, " buildings=", buildings, " supplies=", supplies, " funds=", funds)
	if units < 6 or buildings < 2 or supplies < 3:
		push_error("Match spawn incomplete")
		quit(1)
		return
	if battle.player_hq == null or battle.enemy_hq == null:
		push_error("HQ missing")
		quit(1)
		return
	# Issue a move order to a player infantry unit if present
	for n in get_nodes_in_group("units"):
		if n is UnitActor and n.team == GameState.Team.PLAYER and n.kind == UnitActor.Kind.INFANTRY:
			n.issue_move(n.global_position + Vector3(8, 0, -8))
			break
	await create_timer(1.5).timeout
	print("SMOKE_OK")
	quit(0)
