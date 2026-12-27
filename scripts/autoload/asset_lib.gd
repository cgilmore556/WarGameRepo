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

var _xray_shader: Shader

func instantiate_model(key: String) -> Node3D:
	var path: String = MODELS.get(key, "")
	if path == "" or not ResourceLoader.exists(path):
		push_warning("Missing model: %s" % key)
		return _fallback_mesh(key)
	var packed: PackedScene = load(path)
	if packed == null:
		return _fallback_mesh(key)
	var wrap := Node3D.new()
	wrap.name = key
	var node := packed.instantiate()
	wrap.add_child(node)
	# Keep authored PBR on the realistic Abrams and Apache imports.
	if key != "tank" and key != "apache":
		apply_military_finish(wrap)
	if key == "radar":
		_modulate_albedo(wrap, Color(0.36, 0.37, 0.35))
	return wrap

func _fallback_mesh(key: String) -> Node3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2, 2, 2)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.4, 0.28)
	mat.metallic = 0.12
	mat.roughness = 0.82
	mi.material_override = mat
	var root := Node3D.new()
	root.name = key
	root.add_child(mi)
	return root

func find_named(root: Node, target: String) -> Node:
	if root == null:
		return null
	if root.name == target:
		return root
	for child in root.get_children():
		var found := find_named(child, target)
		if found:
			return found
	return null

func aabb_of(node: Node) -> AABB:
	var result := _accumulate_aabb(node, Transform3D.IDENTITY, AABB(), true)
	return result[0]

func _accumulate_aabb(node: Node, parent_xf: Transform3D, acc: AABB, first: bool) -> Array:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var world := xf * mi.get_aabb()
			if first:
				acc = world
				first = false
			else:
				acc = acc.merge(world)
	for c in node.get_children():
		var result := _accumulate_aabb(c, xf, acc, first)
		acc = result[0]
		first = result[1]
	return [acc, first]

func fit_length(node: Node3D, target_length: float) -> void:
	if node == null:
		return
	var box := aabb_of(node)
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if longest < 0.01:
		return
	node.scale *= target_length / longest

func fit_height(node: Node3D, target_height: float) -> void:
	if node == null:
		return
	var box := aabb_of(node)
	if box.size.y < 0.01:
		return
	node.scale *= target_height / box.size.y

func ground_model(node: Node3D, center_xz: bool = true) -> void:
	if node == null:
		return
	var box := aabb_of(node)
	if box.size.length() < 0.0001:
		return
	if center_xz:
		var c := box.get_center()
		node.position.x -= c.x
		node.position.z -= c.z
	node.position.y -= box.position.y

func prepare_model(node: Node3D, length: float = -1.0, height: float = -1.0, center_xz: bool = true) -> void:
	if node == null:
		return
	if height > 0.0:
		fit_height(node, height)
	elif length > 0.0:
		fit_length(node, length)
	ground_model(node, center_xz)

func apply_military_finish(node: Node) -> void:
	if node is MeshInstance3D:
		_finish_mesh(node as MeshInstance3D)
	for c in node.get_children():
		apply_military_finish(c)

func _finish_mesh(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	var label := (str(mi.name) + " " + str(mi.mesh.resource_name)).to_lower()
	if mi.material_override is BaseMaterial3D:
		_tune_material(mi.material_override as BaseMaterial3D, label)
	for i in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(i)
		if mat is BaseMaterial3D:
			_tune_material(mat as BaseMaterial3D, label + " " + str(mat.resource_name).to_lower())

func _tune_material(mat: BaseMaterial3D, label: String) -> void:
	if mat == null:
		return
	var glass := _is_glass(label)
	var rubber := _is_rubber(label)
	if glass:
		mat.metallic = minf(mat.metallic, 0.12)
		mat.roughness = clampf(mat.roughness, 0.06, 0.22)
	elif rubber:
		mat.metallic = 0.04
		mat.roughness = clampf(maxf(mat.roughness, 0.82), 0.78, 0.94)
	else:
		mat.metallic = minf(mat.metallic, 0.28)
		var rough := mat.roughness
		if rough <= 0.02:
			rough = 0.78
		mat.roughness = clampf(rough, 0.65, 0.92)
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

func _is_glass(label: String) -> bool:
	return label.contains("glass") or label.contains("window") or label.contains("windshield") or label.contains("cockpit") or label.contains("canopy") or label.contains("visor")

func _is_rubber(label: String) -> bool:
	return label.contains("tyre") or label.contains("tire") or label.contains("tread") or label.contains("rubber") or label.contains("track") or label.contains("wheel")

func _modulate_albedo(node: Node, color: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i)
				if mat is BaseMaterial3D:
					(mat as BaseMaterial3D).albedo_color = color
	for c in node.get_children():
		_modulate_albedo(c, color)

func team_color(team: int) -> Color:
	return Color(0.28, 0.62, 1.0) if team == GameState.Team.PLAYER else Color(0.95, 0.28, 0.22)

func add_team_beacon(parent: Node3D, team: int, height: float, radius: float = 0.16) -> void:
	if parent == null:
		return
	var color := team_color(team)
	var pip := MeshInstance3D.new()
	pip.name = "TeamBeacon"
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	pip.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	mat.no_depth_test = true
	mat.render_priority = 14
	pip.material_override = mat
	pip.position = Vector3(0.0, height, 0.0)
	parent.add_child(pip)
	var light := OmniLight3D.new()
	light.name = "TeamLight"
	light.light_color = color
	light.light_energy = 0.85
	light.omni_range = 5.5
	light.shadow_enabled = false
	light.position = Vector3(0.0, height, 0.0)
	parent.add_child(light)

func add_faction_stripe(parent: Node3D, team: int, size: Vector3, pos: Vector3) -> void:
	if parent == null:
		return
	var stripe := MeshInstance3D.new()
	stripe.name = "FactionStripe"
	var box := BoxMesh.new()
	box.size = size
	stripe.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = team_color(team)
	mat.metallic = 0.08
	mat.roughness = 0.72
	stripe.material_override = mat
	stripe.position = pos
	parent.add_child(stripe)

func apply_xray(visual: Node3D, team: int) -> void:
	if visual == null:
		return
	# Mark visible unit pixels so the silhouette cannot paint over the unit itself.
	# Multi-part imports (Abrams hull/turret, Apache body/rotors) overlap in depth,
	# and a depth-only test treats those nearer pieces as occluders.
	_mark_unit_stencil(visual)
	_xray_recursive(visual, team_color(team))

func _mark_unit_stencil(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var skip := str(mi.name) == "XRaySilhouette" or str(mi.name) == "TeamBeacon" or str(mi.name) == "FactionStripe"
		if mi.mesh and not skip:
			if mi.material_override is BaseMaterial3D:
				mi.material_override = _stencil_material(mi.material_override as BaseMaterial3D)
			elif mi.mesh:
				for i in mi.mesh.get_surface_count():
					var mat := mi.get_active_material(i)
					if mat is BaseMaterial3D:
						mi.set_surface_override_material(i, _stencil_material(mat as BaseMaterial3D))
	for c in node.get_children():
		if str(c.name) == "XRaySilhouette":
			continue
		_mark_unit_stencil(c)

func _stencil_material(src: BaseMaterial3D) -> BaseMaterial3D:
	var mat := src.duplicate() as BaseMaterial3D
	mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	mat.stencil_reference = 1
	return mat

func _xray_recursive(node: Node, color: Color) -> void:
	if node is MeshInstance3D:
		var src := node as MeshInstance3D
		if src.mesh and src.name != "XRaySilhouette" and src.name != "TeamBeacon" and src.name != "FactionStripe":
			var ghost := MeshInstance3D.new()
			ghost.name = "XRaySilhouette"
			ghost.mesh = src.mesh
			ghost.material_override = _xray_material(color)
			ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ghost.extra_cull_margin = 12.0
			ghost.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			src.add_child(ghost)
	for c in node.get_children():
		if str(c.name) == "XRaySilhouette":
			continue
		_xray_recursive(c, color)

func count_mesh_instances(node: Node) -> int:
	var n := 0
	if node is MeshInstance3D and str(node.name) != "XRaySilhouette":
		n += 1
	for c in node.get_children():
		n += count_mesh_instances(c)
	return n

func count_xray_instances(node: Node) -> int:
	var n := 0
	if str(node.name) == "XRaySilhouette":
		n += 1
	for c in node.get_children():
		n += count_xray_instances(c)
	return n

func _xray_material(color: Color) -> ShaderMaterial:
	if _xray_shader == null:
		_xray_shader = Shader.new()
		_xray_shader.code = """
shader_type spatial;
// depth_test_disabled is required in Forward Plus: roofs write closer depth and
// would otherwise hide the silhouette even when the unit is occluded.
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_back, blend_mix, shadows_disabled;
// Unit meshes write stencil 1. Skip those pixels so overlapping parts of the
// same vehicle do not show the silhouette while the unit is in the open.
stencil_mode read, compare_not_equal, 1;
uniform vec4 tint : source_color = vec4(0.28, 0.62, 1.0, 0.82);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
void fragment() {
	float scene_d = texture(depth_tex, SCREEN_UV).r;
	// Godot 4 reversed-Z: nearer surfaces have LARGER depth values.
	// Draw the silhouette only when something closer (a roof/wall) occupies the pixel.
	if (scene_d <= FRAGCOORD.z + 0.00045) {
		discard;
	}
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _xray_shader
	mat.set_shader_parameter("tint", Color(color.r, color.g, color.b, 0.84))
	mat.render_priority = 16
	return mat

func safe_look_at(node: Node3D, target: Vector3, up: Vector3 = Vector3.UP) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	if node.global_position.distance_squared_to(target) < 0.000001:
		return
	var dir := (target - node.global_position).normalized()
	var use_up := up
	if absf(dir.dot(use_up.normalized())) > 0.998:
		use_up = Vector3.FORWARD if absf(dir.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	node.look_at(target, use_up)

func make_health_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.no_depth_test = true
	mat.render_priority = 12
	mat.disable_receive_shadows = true
	return mat

func uniquify_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			if mi.material_override:
				mi.material_override = mi.material_override.duplicate()
			for i in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(i)
				if mat:
					mi.set_surface_override_material(i, mat.duplicate())
	for c in node.get_children():
		uniquify_materials(c)

func set_tree_alpha(node: Node, alpha: float) -> void:
	var skip := ["TeamBeacon", "XRaySilhouette", "FactionStripe"]
	if skip.has(str(node.name)):
		return
	if node is MeshInstance3D:
		_set_mesh_alpha(node as MeshInstance3D, alpha)
	for c in node.get_children():
		set_tree_alpha(c, alpha)

func _set_mesh_alpha(mi: MeshInstance3D, alpha: float) -> void:
	if mi.material_override is BaseMaterial3D:
		_apply_alpha(mi.material_override as BaseMaterial3D, alpha)
	if mi.mesh:
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(i)
			if mat == null:
				mat = mi.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				_apply_alpha(mat as BaseMaterial3D, alpha)

func _apply_alpha(mat: BaseMaterial3D, alpha: float) -> void:
	var a := clampf(alpha, 0.0, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if a >= 0.995 else BaseMaterial3D.TRANSPARENCY_ALPHA
	var c := mat.albedo_color
	c.a = a
	mat.albedo_color = c
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY if a < 0.995 else BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
