class_name UnitMarkerOverlay
extends Control

var battlefield: Node
var marker_count: int = 0

func setup(battle: Node) -> void:
	battlefield = battle
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 0

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	marker_count = 0
	if battlefield == null or not is_instance_valid(battlefield):
		return
	var cam: Camera3D = battlefield.get_camera() if battlefield.has_method("get_camera") else null
	if cam == null or not is_instance_valid(cam):
		return
	var vp := get_viewport_rect().size
	for n in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(n) or not (n is UnitActor):
			continue
		var u := n as UnitActor
		if u.hp <= 0.0:
			continue
		var world := u.global_position + Vector3(0.0, 2.35 if u.kind != UnitActor.Kind.INFANTRY else 2.05, 0.0)
		if cam.is_position_behind(world):
			continue
		var sp := cam.unproject_position(world)
		if sp.x < -40.0 or sp.y < -40.0 or sp.x > vp.x + 40.0 or sp.y > vp.y + 40.0:
			continue
		_draw_marker(u, sp)
		marker_count += 1

func _draw_marker(u: UnitActor, sp: Vector2) -> void:
	var team_col := Color(0.22, 0.62, 1.0, 0.96) if u.team == GameState.Team.PLAYER else Color(1.0, 0.22, 0.16, 0.96)
	var outline := Color(0.02, 0.03, 0.04, 0.92)
	var pip := 7.5 if u.kind == UnitActor.Kind.INFANTRY else 6.5
	if u.occluded:
		pip += 2.0
	if u.selected:
		pip += 1.2
	# Diamond pip so infantry stay readable even as a few pixels behind a roof.
	var diamond := PackedVector2Array([
		sp + Vector2(0, -pip),
		sp + Vector2(pip, 0),
		sp + Vector2(0, pip),
		sp + Vector2(-pip, 0),
	])
	draw_colored_polygon(diamond, outline)
	var inner := PackedVector2Array([
		sp + Vector2(0, -pip + 1.6),
		sp + Vector2(pip - 1.6, 0),
		sp + Vector2(0, pip - 1.6),
		sp + Vector2(-pip + 1.6, 0),
	])
	draw_colored_polygon(inner, team_col)
	if u.occluded:
		draw_arc(sp, pip + 3.4, 0.0, TAU, 20, team_col, 1.6, true)
	var bar_w := 28.0 if u.kind == UnitActor.Kind.INFANTRY else 32.0
	var bar_h := 4.0
	var bar_pos := sp + Vector2(-bar_w * 0.5, pip + 4.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.05, 0.05, 0.06, 0.9), true)
	var ratio := clampf(u.hp / maxf(u.max_hp, 0.01), 0.0, 1.0)
	var fill_col := Color(0.28, 0.86, 0.4, 0.95) if ratio > 0.45 else (Color(0.95, 0.78, 0.2, 0.95) if ratio > 0.22 else Color(0.95, 0.25, 0.18, 0.95))
	draw_rect(Rect2(bar_pos + Vector2(0.6, 0.6), Vector2((bar_w - 1.2) * ratio, bar_h - 1.2)), fill_col, true)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), outline, false, 1.0)
