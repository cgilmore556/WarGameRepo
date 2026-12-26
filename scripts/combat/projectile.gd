class_name CombatProjectile
extends Node3D

var velocity: Vector3 = Vector3.ZERO
var damage: float = 20.0
var splash: float = 0.0
var team: int = 0
var target: Node3D
var life: float = 4.0
var arc: bool = false
var battlefield: Node
var trail: GPUParticles3D

func setup(from: Vector3, to: Vector3, dmg: float, splash_r: float, owner_team: int, tgt: Node3D, arcing: bool, battle: Node) -> void:
	global_position = from
	damage = dmg
	splash = splash_r
	team = owner_team
	target = tgt
	arc = arcing
	battlefield = battle
	var dir := (to - from)
	var dist := dir.length()
	dir = dir.normalized() if dist > 0.01 else Vector3.FORWARD
	if arc:
		velocity = dir * 22.0 + Vector3(0, 14.0 + dist * 0.08, 0)
	else:
		velocity = dir * 55.0
	look_at(from + velocity, Vector3.UP)
	var mesh := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.12 if not arc else 0.16
	sph.height = sph.radius * 2.0
	mesh.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.7, 0.2) if arc else Color(1.0, 0.9, 0.4)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mesh.material_override = mat
	add_child(mesh)
	if arc:
		trail = GPUParticles3D.new()
		trail.amount = 24
		trail.lifetime = 0.6
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 0, 1)
		pm.spread = 8.0
		pm.initial_velocity_min = 0.2
		pm.initial_velocity_max = 0.6
		pm.gravity = Vector3(0, 0.2, 0)
		pm.color = Color(0.7, 0.7, 0.65, 0.6)
		trail.process_material = pm
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		trail.draw_pass_1 = sm
		add_child(trail)

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if is_instance_valid(target):
		var aim := target.global_position + Vector3(0, 1.2, 0)
		if not arc:
			velocity = (aim - global_position).normalized() * 55.0
	if arc:
		velocity.y -= 18.0 * delta
	global_position += velocity * delta
	if velocity.length() > 0.1:
		look_at(global_position + velocity, Vector3.UP)
	var ground_y := 0.0
	if battlefield and battlefield.has_method("height_at"):
		ground_y = battlefield.height_at(global_position.x, global_position.z)
	var hit := false
	if is_instance_valid(target) and global_position.distance_to(target.global_position + Vector3(0, 1, 0)) < 1.6:
		hit = true
	if global_position.y <= ground_y + 0.2:
		hit = true
	if hit:
		_impact()

func _impact() -> void:
	if battlefield and battlefield.has_method("apply_splash"):
		battlefield.apply_splash(global_position, damage, splash, team, target)
	CombatFx.explosion(get_parent(), global_position, splash >= 4.0)
	if battlefield and battlefield.has_method("camera_shake"):
		battlefield.camera_shake(0.35 if splash >= 4.0 else 0.12)
	queue_free()
