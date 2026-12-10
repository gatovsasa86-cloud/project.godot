extends Node3D

const MAX_DECALS := 260
const MAX_GIBLETS := 45

var decal_pool: Array[MeshInstance3D] = []
var giblet_pool: Array[RigidBody3D] = []

var blood_particle_mat: StandardMaterial3D
var decal_mat: StandardMaterial3D
var giblet_mat: StandardMaterial3D
var droplet_mesh: SphereMesh
var puddle_mesh: CylinderMesh

func _ready() -> void:
	blood_particle_mat = StandardMaterial3D.new()
	blood_particle_mat.albedo_color = Color(0.58, 0.01, 0.01, 1.0)
	blood_particle_mat.roughness = 0.12
	blood_particle_mat.metallic = 0.08
	blood_particle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL

	decal_mat = StandardMaterial3D.new()
	decal_mat.albedo_color = Color(0.42, 0.0, 0.005, 0.96)
	decal_mat.roughness = 0.07
	decal_mat.metallic = 0.12
	decal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	giblet_mat = StandardMaterial3D.new()
	giblet_mat.albedo_color = Color(0.5, 0.02, 0.02, 1.0)
	giblet_mat.roughness = 0.18

	droplet_mesh = SphereMesh.new()
	droplet_mesh.radius = 0.042
	droplet_mesh.height = 0.084
	droplet_mesh.radial_segments = 6
	droplet_mesh.rings = 4
	droplet_mesh.material = blood_particle_mat

	puddle_mesh = CylinderMesh.new()
	puddle_mesh.top_radius = 0.5
	puddle_mesh.bottom_radius = 0.5
	puddle_mesh.height = 0.006
	puddle_mesh.radial_segments = 14
	puddle_mesh.material = decal_mat

func spawn_bullet_impact(hit_pos: Vector3, hit_normal: Vector3, bullet_dir: Vector3, power: float = 1.0) -> void:
	_spawn_particle_burst(hit_pos, (hit_normal - bullet_dir * 0.4).normalized(), int(22 * power), 2.2, 5.5, 0.65)
	var exit_pos := hit_pos + bullet_dir * 0.24
	_spawn_particle_burst(exit_pos, bullet_dir, int(34 * power), 3.5, 8.5, 0.85)

	_raycast_splatter(exit_pos, bullet_dir, 4.5, randf_range(0.28, 0.58) * power)
	_raycast_splatter(hit_pos, Vector3.DOWN, 4.0, randf_range(0.22, 0.45) * power)

func spawn_dismemberment_explosion(pos: Vector3, blast_dir: Vector3, is_headshot: bool = false) -> void:
	var count := 85 if is_headshot else 60
	_spawn_particle_burst(pos, (blast_dir + Vector3.UP * 0.5).normalized(), count, 3.0, 9.5, 1.05)

	_raycast_splatter(pos, Vector3.DOWN, 5.0, randf_range(0.65, 1.15))
	for i in range(4):
		var spread_dir := (blast_dir + Vector3(randf_range(-0.7, 0.7), randf_range(-0.5, 0.5), randf_range(-0.7, 0.7))).normalized()
		_raycast_splatter(pos, spread_dir, 5.5, randf_range(0.35, 0.75))

	var gib_count := 9 if is_headshot else 5
	for i in range(gib_count):
		_spawn_giblet(pos, blast_dir)

func spawn_arterial_fountain(target_node: Node3D, duration: float = 3.2) -> void:
	if not is_instance_valid(target_node):
		return
	var particles := CPUParticles3D.new()
	particles.mesh = droplet_mesh
	particles.amount = 55
	particles.lifetime = 0.75
	particles.explosiveness = 0.15
	particles.direction = Vector3(0, 1, 0)
	particles.spread = 28.0
	particles.initial_velocity_min = 2.4
	particles.initial_velocity_max = 4.8
	particles.gravity = Vector3(0, -13.5, 0)
	particles.scale_amount_min = 0.55
	particles.scale_amount_max = 1.25
	target_node.add_child(particles)
	particles.emitting = true

	var timer := get_tree().create_timer(duration)
	timer.timeout.connect(func():
		if is_instance_valid(particles):
			particles.emitting = false
			if is_instance_valid(target_node):
				_raycast_splatter(target_node.global_position, Vector3.DOWN, 4.0, randf_range(0.55, 0.95))
			get_tree().create_timer(1.0).timeout.connect(func():
				if is_instance_valid(particles):
					particles.queue_free()
			)
	)

func attach_body_wound(body_part: Node3D, world_hit_pos: Vector3) -> void:
	if not is_instance_valid(body_part):
		return
	var wound := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = randf_range(0.045, 0.075)
	s.height = s.radius * 1.3
	s.radial_segments = 8
	s.rings = 6
	s.material = decal_mat
	wound.mesh = s
	body_part.add_child(wound)
	wound.global_position = world_hit_pos

func _spawn_particle_burst(pos: Vector3, dir: Vector3, count: int, min_vel: float, max_vel: float, life: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = droplet_mesh
	p.amount = clampi(count, 8, 100)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	p.direction = dir if dir.length_squared() > 0.001 else Vector3.UP
	p.spread = 52.0
	p.initial_velocity_min = min_vel
	p.initial_velocity_max = max_vel
	p.gravity = Vector3(0, -14.5, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.45
	add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)

func _raycast_splatter(origin: Vector3, dir: Vector3, max_dist: float, radius: float) -> void:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_dist)
	query.collision_mask = 1
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return

	var hit_pos: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]

	var puddle := MeshInstance3D.new()
	puddle.mesh = puddle_mesh
	add_child(puddle)

	puddle.global_position = hit_pos + normal * 0.006
	if abs(normal.dot(Vector3.UP)) < 0.99:
		puddle.look_at(puddle.global_position + normal, Vector3.UP)
		puddle.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	puddle.rotate_object_local(Vector3.UP, randf() * TAU)
	var final_scale := Vector3(radius * randf_range(0.85, 1.3), 1.0, radius * randf_range(0.85, 1.3))
	puddle.scale = final_scale * 0.25

	var tw := create_tween()
	tw.tween_property(puddle, "scale", final_scale, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	decal_pool.append(puddle)
	if decal_pool.size() > MAX_DECALS:
		var oldest: MeshInstance3D = decal_pool.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

func _spawn_giblet(pos: Vector3, blast_dir: Vector3) -> void:
	var gib := RigidBody3D.new()
	gib.collision_layer = 8
	gib.collision_mask = 1
	gib.mass = 0.25

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(randf_range(0.05, 0.11), randf_range(0.04, 0.09), randf_range(0.05, 0.11))
	box.material = giblet_mat
	mesh_inst.mesh = box
	gib.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	gib.add_child(col)

	add_child(gib)
	gib.global_position = pos + Vector3(randf_range(-0.1, 0.1), randf_range(-0.05, 0.12), randf_range(-0.1, 0.1))

	var impulse := (blast_dir + Vector3(randf_range(-0.8, 0.8), randf_range(0.4, 1.3), randf_range(-0.8, 0.8))).normalized() * randf_range(2.5, 6.0)
	gib.apply_central_impulse(impulse)
	gib.angular_velocity = Vector3(randf_range(-15, 15), randf_range(-15, 15), randf_range(-15, 15))

	giblet_pool.append(gib)
	if giblet_pool.size() > MAX_GIBLETS:
		var old_gib: RigidBody3D = giblet_pool.pop_front()
		if is_instance_valid(old_gib):
			old_gib.queue_free()

func clear_all() -> void:
	for d in decal_pool:
		if is_instance_valid(d):
			d.queue_free()
	decal_pool.clear()
	for g in giblet_pool:
		if is_instance_valid(g):
			g.queue_free()
	giblet_pool.clear()
