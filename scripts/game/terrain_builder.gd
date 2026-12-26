class_name TerrainBuilder
extends Node3D

const MAP_SIZE := 220.0
const CELL := 2.0
const HALF := MAP_SIZE * 0.5

var heights: PackedFloat32Array = PackedFloat32Array()
var grid_w: int = 0
var grid_d: int = 0

func height_at(x: float, z: float) -> float:
	var valley := absf(x + z) * 0.012
	var ridge_a := 7.5 * exp(-pow((x - z) * 0.018, 2.0))
	var ridge_b := 5.2 * exp(-pow((x + z - 40.0) * 0.02, 2.0))
	var plateau_p := 3.4 * exp(-(pow(x + 72.0, 2.0) + pow(z - 72.0, 2.0)) / 900.0)
	var plateau_e := 3.6 * exp(-(pow(x - 72.0, 2.0) + pow(z + 72.0, 2.0)) / 900.0)
	var n := sin(x * 0.07) * cos(z * 0.06) * 0.85 + sin((x + z) * 0.11) * 0.35
	var h := 2.4 + ridge_a + ridge_b + plateau_p + plateau_e + n - valley
	return maxf(h, 0.6)

func normal_at(x: float, z: float) -> Vector3:
	var e := 0.8
	var hx := height_at(x + e, z) - height_at(x - e, z)
	var hz := height_at(x, z + e) - height_at(x, z - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()

func build() -> void:
	grid_w = int(MAP_SIZE / CELL) + 1
	grid_d = int(MAP_SIZE / CELL) + 1
	heights.resize(grid_w * grid_d)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z_i in grid_d:
		for x_i in grid_w:
			var x := -HALF + x_i * CELL
			var z := -HALF + z_i * CELL
			var y := height_at(x, z)
			heights[z_i * grid_w + x_i] = y
	for z_i in grid_d - 1:
		for x_i in grid_w - 1:
			_add_vert(st, x_i, z_i)
			_add_vert(st, x_i + 1, z_i)
			_add_vert(st, x_i, z_i + 1)
			_add_vert(st, x_i + 1, z_i)
			_add_vert(st, x_i + 1, z_i + 1)
			_add_vert(st, x_i, z_i + 1)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = mesh
	mi.material_override = _terrain_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = grid_w
	shape.map_depth = grid_d
	shape.map_data = heights
	col.shape = shape
	col.scale = Vector3(CELL, 1.0, CELL)
	body.add_child(col)
	add_child(body)

	_add_roads()
	_scatter_props()

func _add_vert(st: SurfaceTool, x_i: int, z_i: int) -> void:
	var x := -HALF + x_i * CELL
	var z := -HALF + z_i * CELL
	var y := heights[z_i * grid_w + x_i]
	var n := normal_at(x, z)
	var slope := 1.0 - n.y
	var road := _road_factor(x, z)
	st.set_normal(n)
	st.set_uv(Vector2(x, z) * 0.08)
	st.set_uv2(Vector2(slope, road))
	st.set_color(Color(slope, road, y / 16.0, 1.0))
	st.add_vertex(Vector3(x, y, z))

func _road_factor(x: float, z: float) -> float:
	# Supply road from player base to enemy base through the valley.
	var d1 := absf((x - z) * 0.7071)
	var along := (x + z)
	var road := 0.0
	if absf(along) < 150.0:
		road = clampf(1.0 - d1 / 5.5, 0.0, 1.0)
	# Spur roads into bases
	var d_p := _dist_to_segment(Vector2(x, z), Vector2(-72, 72), Vector2(-20, 20))
	var d_e := _dist_to_segment(Vector2(x, z), Vector2(72, -72), Vector2(20, -20))
	road = maxf(road, clampf(1.0 - d_p / 4.8, 0.0, 1.0))
	road = maxf(road, clampf(1.0 - d_e / 4.8, 0.0, 1.0))
	return road

func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _terrain_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D sand_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_diff : source_color, filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 uv = UV * 1.6;
	float slope = COLOR.r;
	float road = COLOR.g;
	vec3 sand = texture(sand_diff, uv).rgb;
	vec3 rock = texture(rock_diff, uv * 1.3).rgb;
	vec3 dirt = texture(mud_diff, uv * 1.1).rgb;
	vec3 asphalt = texture(road_diff, uv * 1.8).rgb;
	float rock_w = smoothstep(0.18, 0.42, slope);
	vec3 albedo = mix(sand, rock, rock_w);
	albedo = mix(albedo, dirt, 0.18);
	albedo = mix(albedo, asphalt, road * 0.92);
	ALBEDO = albedo;
	vec3 n_sand = texture(sand_nrm, uv).xyz;
	vec3 n_rock = texture(rock_nrm, uv * 1.3).xyz;
	vec3 n_road = texture(road_nrm, uv * 1.8).xyz;
	NORMAL_MAP = mix(mix(n_sand, n_rock, rock_w), n_road, road);
	ROUGHNESS = mix(texture(sand_rough, uv).r, 0.72, road);
	METALLIC = 0.02;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("sand_diff", load("res://assets/textures/aerial_sand/aerial_sand_diff_1k.jpg"))
	mat.set_shader_parameter("sand_nrm", load("res://assets/textures/aerial_sand/aerial_sand_nor_gl_1k.jpg"))
	mat.set_shader_parameter("sand_rough", load("res://assets/textures/aerial_sand/aerial_sand_rough_1k.jpg"))
	mat.set_shader_parameter("rock_diff", load("res://assets/textures/rock_boulder_dry/rock_boulder_dry_diff_1k.jpg"))
	mat.set_shader_parameter("rock_nrm", load("res://assets/textures/rock_boulder_dry/rock_boulder_dry_nor_gl_1k.jpg"))
	mat.set_shader_parameter("road_diff", load("res://assets/textures/asphalt_02/asphalt_02_diff_1k.jpg"))
	mat.set_shader_parameter("road_nrm", load("res://assets/textures/asphalt_02/asphalt_02_nor_gl_1k.jpg"))
	mat.set_shader_parameter("mud_diff", load("res://assets/textures/brown_mud_rocks_01/brown_mud_rocks_01_diff_1k.jpg"))
	return mat

func _add_roads() -> void:
	pass

func _scatter_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	var keys := ["boulder", "boulder_l", "boulder_m", "boulder_s", "saguaro", "cactus", "pear", "bush", "dead_bush"]
	for i in 90:
		var x := rng.randf_range(-HALF + 8.0, HALF - 8.0)
		var z := rng.randf_range(-HALF + 8.0, HALF - 8.0)
		if _road_factor(x, z) > 0.35:
			continue
		if Vector2(x + 72.0, z - 72.0).length() < 22.0:
			continue
		if Vector2(x - 72.0, z + 72.0).length() < 22.0:
			continue
		var key: String = keys[rng.randi_range(0, keys.size() - 1)]
		var inst := AssetLib.instantiate_model(key)
		var y := height_at(x, z)
		inst.position = Vector3(x, y, z)
		inst.rotation.y = rng.randf() * TAU
		var sc := rng.randf_range(0.85, 1.35)
		if key.begins_with("boulder"):
			AssetLib.fit_length(inst, rng.randf_range(2.4, 5.5))
		elif key == "saguaro":
			AssetLib.fit_height(inst, rng.randf_range(5.5, 8.5))
		else:
			inst.scale *= sc
		props.add_child(inst)
		if key.begins_with("boulder"):
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = 1.6
			cs.shape = sph
			cs.position.y = 0.8
			body.add_child(cs)
			body.position = inst.position
			props.add_child(body)
	# Base dressing
	_place_prop(props, "tower", Vector3(-84, 0, 62), 12.0)
	_place_prop(props, "tower", Vector3(84, 0, -62), 12.0)
	_place_prop(props, "bunker", Vector3(-60, 0, 80), 5.0)
	_place_prop(props, "bunker", Vector3(60, 0, -80), 5.0)
	_place_prop(props, "helipad", Vector3(-58, 0, 60), 10.0)
	_place_prop(props, "helipad", Vector3(58, 0, -60), 10.0)
	_place_prop(props, "radar", Vector3(-78, 0, 78), 6.0)
	_place_prop(props, "radar", Vector3(78, 0, -78), 6.0)
	_place_prop(props, "container", Vector3(-64, 0, 66), 6.0)
	_place_prop(props, "container", Vector3(64, 0, -66), 6.0)
	_place_prop(props, "sandbag_wall", Vector3(-68, 0, 64), 3.0)
	_place_prop(props, "sandbag_wall", Vector3(68, 0, -64), 3.0)

func _place_prop(parent: Node3D, key: String, pos: Vector3, length: float) -> void:
	var inst := AssetLib.instantiate_model(key)
	inst.position = Vector3(pos.x, height_at(pos.x, pos.z), pos.z)
	AssetLib.fit_length(inst, length)
	parent.add_child(inst)
