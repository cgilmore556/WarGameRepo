extends SceneTree

func _initialize() -> void:
	var errors: PackedStringArray = []
	var paths := [
		"res://scenes/main_menu.tscn",
		"res://scenes/battlefield.tscn",
		"res://scripts/autoload/game_state.gd",
		"res://scripts/autoload/audio_manager.gd",
		"res://scripts/autoload/asset_lib.gd",
		"res://scripts/game/battlefield.gd",
		"res://scripts/game/terrain_builder.gd",
		"res://scripts/game/rts_camera.gd",
		"res://scripts/units/unit_actor.gd",
		"res://scripts/buildings/building_actor.gd",
		"res://scripts/ai/enemy_ai.gd",
		"res://scripts/combat/fx.gd",
		"res://scripts/combat/projectile.gd",
		"res://scripts/ui/hud.gd",
		"res://scripts/ui/minimap.gd",
		"res://scripts/ui/unit_markers.gd",
		"res://scripts/menu/main_menu.gd",
		"res://scripts/smoke_match.gd",
		"res://scripts/stress_match.gd",
		"res://scenes/smoke_match.tscn",
		"res://scenes/stress_match.tscn",
		"res://assets/models/tank_mbt.glb",
		"res://assets/models/apache.glb",
		"res://assets/models/rocket_artillery.glb",
		"res://assets/models/harvester.glb",
		"res://assets/models/command_hq.glb",
		"res://assets/models/supply_depot.glb",
		"res://assets/models/war_factory.glb",
		"res://assets/models/barracks.glb",
		"res://assets/models/soldier_desert.glb",
		"res://assets/audio/tank_cannon.wav",
		"res://assets/textures/aerial_sand/aerial_sand_diff_1k.jpg",
	]
	for p in paths:
		if not ResourceLoader.exists(p) and not FileAccess.file_exists(p):
			errors.append("Missing: %s" % p)
	var menu := load("res://scenes/main_menu.tscn")
	if menu == null:
		errors.append("Failed to load main menu")
	var battle := load("res://scenes/battlefield.tscn")
	if battle == null:
		errors.append("Failed to load battlefield")
	var markers := load("res://scripts/ui/unit_markers.gd")
	if markers == null:
		errors.append("Failed to load unit marker overlay")
	var tank := load("res://assets/models/tank_mbt.glb")
	if tank == null:
		errors.append("Failed to load tank model")
	if errors.is_empty():
		print("VALIDATE_OK")
		quit(0)
	else:
		for e in errors:
			push_error(e)
			print(e)
		quit(1)
