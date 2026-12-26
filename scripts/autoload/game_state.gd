extends Node

enum Difficulty { EASY, NORMAL }
enum Team { PLAYER, ENEMY }

var difficulty: Difficulty = Difficulty.EASY
var player_funds: int = 2500
var enemy_funds: int = 2500
var muted: bool = false
var match_over: bool = false
var player_won: bool = false
var edge_pan_enabled: bool = false

var stats := {
	"player_units_trained": 0,
	"enemy_units_trained": 0,
	"player_units_lost": 0,
	"enemy_units_lost": 0,
	"player_buildings_lost": 0,
	"enemy_buildings_lost": 0,
	"supplies_harvested": 0,
	"match_time": 0.0,
}

func start_match(diff: Difficulty) -> void:
	difficulty = diff
	match_over = false
	player_won = false
	player_funds = 2500 if diff == Difficulty.EASY else 1500
	enemy_funds = 2200 if diff == Difficulty.EASY else 1600
	stats = {
		"player_units_trained": 0,
		"enemy_units_trained": 0,
		"player_units_lost": 0,
		"enemy_units_lost": 0,
		"player_buildings_lost": 0,
		"enemy_buildings_lost": 0,
		"supplies_harvested": 0,
		"match_time": 0.0,
	}

func is_easy() -> bool:
	return difficulty == Difficulty.EASY

func hp_mult(team: Team) -> float:
	if team == Team.PLAYER and is_easy():
		return 1.25
	return 1.0

func dmg_mult(team: Team) -> float:
	if team == Team.PLAYER and is_easy():
		return 1.15
	return 1.0

func harvest_mult(team: Team) -> float:
	if team == Team.PLAYER and is_easy():
		return 1.45
	return 1.0

func add_funds(team: Team, amount: int) -> void:
	if team == Team.PLAYER:
		player_funds += amount
	else:
		enemy_funds += amount

func spend(team: Team, amount: int) -> bool:
	if team == Team.PLAYER:
		if player_funds < amount:
			return false
		player_funds -= amount
		return true
	if enemy_funds < amount:
		return false
	enemy_funds -= amount
	return true

func funds_of(team: Team) -> int:
	return player_funds if team == Team.PLAYER else enemy_funds

func difficulty_name() -> String:
	return "Easy" if is_easy() else "Normal"
