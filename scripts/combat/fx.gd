class_name CombatFx
extends Node3D

static func muzzle(parent: Node, pos: Vector3, color: Color = Color(1.0, 0.82, 0.35)) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 4.5
	light.omni_range = 7.0
	light.position = pos
	parent.add_child(light)
	var mesh := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.18
	sph.height = 0.36
	mesh.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.4
	mesh.material_override = mat
	mesh.position = pos
	parent.add_child(mesh)
	var tw := mesh.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.08)
	tw.parallel().tween_property(mesh, "scale", Vector3.ZERO, 0.1)
	tw.tween_callback(func():
		if is_instance_valid(light):
			light.queue_free()
		if is_instance_valid(mesh):
			mesh.queue_free()
	)

static func explosion(parent: Node, pos: Vector3, heavy: bool = false) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.18)
	light.light_energy = 8.0 if heavy else 5.5
	light.omni_range = 16.0 if heavy else 10.0
	root.add_child(light)
	var particles := GPUParticles3D.new()
	particles.amount = 48 if heavy else 28
	particles.lifetime = 0.9
	particles.one_shot = true
	particles.explosiveness = 0.95
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 11.0 if heavy else 8.0
	pm.gravity = Vector3(0, -6, 0)
	pm.scale_min = 0.25
	pm.scale_max = 0.7 if heavy else 0.45
	pm.color = Color(1.0, 0.45, 0.12)
	particles.process_material = pm
	var draw := SphereMesh.new()
	draw.radius = 0.18
	draw.height = 0.36
	particles.draw_pass_1 = draw
	root.add_child(particles)
	particles.emitting = true
	var smoke := GPUParticles3D.new()
	smoke.amount = 22
	smoke.lifetime = 1.6
	smoke.one_shot = true
	smoke.explosiveness = 0.8
	var sm := ParticleProcessMaterial.new()
	sm.direction = Vector3(0, 1, 0)
	sm.spread = 40.0
	sm.initial_velocity_min = 1.2
	sm.initial_velocity_max = 3.0
	sm.gravity = Vector3(0, 0.4, 0)
	sm.scale_min = 0.6
	sm.scale_max = 1.6
	sm.color = Color(0.25, 0.22, 0.18, 0.7)
	smoke.process_material = sm
	var smesh := SphereMesh.new()
	smesh.radius = 0.4
	smesh.height = 0.8
	smoke.draw_pass_1 = smesh
	root.add_child(smoke)
	smoke.emitting = true
	var tw := root.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.35)
	tw.tween_interval(1.6)
	tw.tween_callback(func():
		if is_instance_valid(root):
			root.queue_free()
	)
	AudioManager.play("explode_heavy" if heavy else "explode", -2.0)

static func tracer(parent: Node, from: Vector3, to: Vector3, color: Color = Color(1.0, 0.85, 0.3)) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	var dist := from.distance_to(to)
	cyl.top_radius = 0.035
	cyl.bottom_radius = 0.035
	cyl.height = maxf(dist, 0.05)
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.8
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = (from + to) * 0.5
	if dist > 0.05:
		AssetLib.safe_look_at(mi, to, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var tw := mi.create_tween()
	tw.tween_interval(0.06)
	tw.tween_callback(func():
		if is_instance_valid(mi):
			mi.queue_free()
	)

static func order_marker(parent: Node, pos: Vector3, attack: bool) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.85
	mi.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.95, 0.25, 0.18) if attack else Color(0.25, 0.9, 0.4)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.position = pos + Vector3(0, 0.15, 0)
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.8, 1.8, 1.8), 0.45)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(func():
		if is_instance_valid(mi):
			mi.queue_free()
	)

static func target_lock(parent: Node, pos: Vector3) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.35
	torus.outer_radius = 1.72
	mi.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.12, 0.08, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.18, 0.1)
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mi.material_override = mat
	mi.position = pos + Vector3(0, 0.18, 0)
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.55, 1.55, 1.55), 0.28)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tw.tween_callback(func():
		if is_instance_valid(mi):
			mi.queue_free()
	)

static func smoke_fire(parent: Node3D) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 1.4
	p.emitting = true
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 18.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.5, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.1
	pm.color = Color(0.2, 0.18, 0.16, 0.75)
	p.process_material = pm
	var mesh := SphereMesh.new()
	mesh.radius = 0.35
	mesh.height = 0.7
	p.draw_pass_1 = mesh
	p.position = Vector3(0, 3.2, 0)
	parent.add_child(p)
	return p
