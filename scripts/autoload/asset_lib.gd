extends Node

const MODELS := {
	"tank": "res://assets/models/tank_mbt.glb",
	"ifv": "res://assets/models/ifv.glb",
	"humvee": "res://assets/models/military_utility_vehicle.glb",
	"rocket": "res://assets/models/rocket_artillery.glb",
	"apache": "res://assets/models/apache.glb",
	"harvester": "res://assets/models/harvester.glb",
	"soldier": "res://assets/models/soldier_desert.glb",
	"soldier_alt": "res://assets/models/soldier_camo.glb",
	"hq": "res://assets/models/command_hq.glb",
	"depot": "res://assets/models/supply_depot.glb",
	"barracks": "res://assets/models/barracks.glb",
	"factory": "res://assets/models/war_factory.glb",
	"hangar": "res://assets/models/aircraft_hangar.glb",
	"warehouse": "res://assets/models/steel_warehouse.glb",
	"tower": "res://assets/models/guard_tower.glb",
	"bunker": "res://assets/models/sandbag_bunker.glb",
	"sandbag": "res://assets/models/sandbag_firing.glb",
	"sandbag_wall": "res://assets/models/sandbag_wall_straight.glb",
	"crate": "res://assets/models/supply_crate.glb",
	"supply_field": "res://assets/models/supply_field.glb",
	"boulder": "res://assets/models/granite_boulder.glb",
	"boulder_l": "res://assets/models/limestone_boulder_l.glb",
	"boulder_m": "res://assets/models/limestone_boulder_m.glb",
	"boulder_s": "res://assets/models/limestone_boulder_s.glb",
	"saguaro": "res://assets/models/saguaro.glb",
	"cactus": "res://assets/models/barrel_cactus.glb",
	"pear": "res://assets/models/prickly_pear.glb",
	"bush": "res://assets/models/thornbush.glb",
	"dead_bush": "res://assets/models/dead_thornbush.glb",
	"radar": "res://assets/models/radar_dish.glb",
	"helipad": "res://assets/models/helipad.glb",
	"container": "res://assets/models/shipping_container.glb",
	"rally": "res://assets/models/rally_flag.glb",
	"rifle": "res://assets/models/assault_rifle.glb",
	"checkpoint": "res://assets/models/checkpoint.glb",
}

func instantiate_model(key: String) -> Node3D:
	var path: String = MODELS.get(key, "")
	if path == "" or not ResourceLoader.exists(path):
		push_warning("Missing model: %s" % key)
		return _fallback_mesh(key)
	var packed: PackedScene = load(path)
	if packed == null:
		return _fallback_mesh(key)
	var node := packed.instantiate() as Node3D
	if node == null:
		var wrap := Node3D.new()
		wrap.add_child(packed.instantiate())
		return wrap
	return node

func _fallback_mesh(key: String) -> Node3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2, 2, 2)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 0.45, 0.28)
	mat.metallic = 0.4
	mat.roughness = 0.5
	mi.material_override = mat
	var root := Node3D.new()
	root.name = key
	root.add_child(mi)
	return root

func find_named(root: Node, target: String) -> Node:
	if root.name == target:
		return root
	for child in root.get_children():
		var found := find_named(child, target)
		if found:
			return found
	return null

func aabb_of(node: Node3D) -> AABB:
	var acc := AABB()
	var first := true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh:
				var local := mi.mesh.get_aabb()
				var xf := mi.global_transform if mi.is_inside_tree() else mi.transform
				var world := xf * local
				if first:
					acc = world
					first = false
				else:
					acc = acc.merge(world)
		for c in n.get_children():
			stack.append(c)
	return acc

func fit_length(node: Node3D, target_length: float) -> void:
	var box := aabb_of(node)
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if longest < 0.01:
		return
	var s := target_length / longest
	node.scale *= s

func fit_height(node: Node3D, target_height: float) -> void:
	var box := aabb_of(node)
	if box.size.y < 0.01:
		return
	var s := target_height / box.size.y
	node.scale *= s

func tint_team(node: Node, team: int) -> void:
	var color := Color(0.35, 0.55, 0.95) if team == GameState.Team.PLAYER else Color(0.9, 0.28, 0.22)
	_tint_recursive(node, color)

func _tint_recursive(node: Node, color: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var overlay := StandardMaterial3D.new()
		overlay.albedo_color = Color(color.r, color.g, color.b, 0.18)
		overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_overlay = overlay
	for c in node.get_children():
		_tint_recursive(c, color)
