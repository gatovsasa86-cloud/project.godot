extends Node3D

signal on_dismembered(is_headshot: bool)

var blood_manager: Node3D
var is_collapsed: bool = false
var parts: Dictionary = {}
var joints: Dictionary = {}
var part_hp: Dictionary = {}
var part_severed: Dictionary = {}
var stump_nodes: Dictionary = {}
var arterial_anchors: Dictionary = {}

var skin_mat: StandardMaterial3D
var shirt_mat: StandardMaterial3D
var pants_mat: StandardMaterial3D
var flesh_mat: StandardMaterial3D
var bone_mat: StandardMaterial3D

func setup(bm: Node3D, spawn_pos: Vector3) -> void:
	blood_manager = bm
	global_position = spawn_pos

	skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.84, 0.68, 0.56)
	skin_mat.roughness = 0.65

	shirt_mat = StandardMaterial3D.new()
	shirt_mat.albedo_color = Color(0.22, 0.25, 0.30)
	shirt_mat.roughness = 0.8

	pants_mat = StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.14, 0.16, 0.20)
	pants_mat.roughness = 0.85

	flesh_mat = StandardMaterial3D.new()
	flesh_mat.albedo_color = Color(0.55, 0.01, 0.01)
	flesh_mat.roughness = 0.15

	bone_mat = StandardMaterial3D.new()
	bone_mat.albedo_color = Color(0.92, 0.88, 0.78)
	bone_mat.roughness = 0.4

	_build_ragdoll()

func _build_ragdoll() -> void:
	var pelvis := _create_part("Pelvis", Vector3(0, 0.98, 0), Vector3(0.36, 0.22, 0.22), pants_mat, 8.0, 120.0, false)
	var chest := _create_part("Chest", Vector3(0, 1.32, 0), Vector3(0.42, 0.44, 0.24), shirt_mat, 12.0, 110.0, false)
	var head := _create_part("Head", Vector3(0, 1.70, 0), Vector3(0.24, 0.26, 0.24), skin_mat, 3.2, 42.0, true)

	var u_arm_l := _create_part("UpperArmL", Vector3(-0.31, 1.38, 0), Vector3(0.13, 0.30, 0.13), shirt_mat, 2.2, 45.0, true)
	var f_arm_l := _create_part("ForearmL", Vector3(-0.31, 1.06, 0), Vector3(0.11, 0.30, 0.11), skin_mat, 1.6, 36.0, true)

	var u_arm_r := _create_part("UpperArmR", Vector3(0.31, 1.38, 0), Vector3(0.13, 0.30, 0.13), shirt_mat, 2.2, 45.0, true)
	var f_arm_r := _create_part("ForearmR", Vector3(0.31, 1.06, 0), Vector3(0.11, 0.30, 0.11), skin_mat, 1.6, 36.0, true)

	var thigh_l := _create_part("ThighL", Vector3(-0.12, 0.68, 0), Vector3(0.16, 0.38, 0.16), pants_mat, 3.8, 58.0, true)
	var shin_l := _create_part("ShinL", Vector3(-0.12, 0.28, 0), Vector3(0.13, 0.40, 0.13), pants_mat, 2.8, 45.0, true)

	var thigh_r := _create_part("ThighR", Vector3(0.12, 0.68, 0), Vector3(0.16, 0.38, 0.16), pants_mat, 3.8, 58.0, true)
	var shin_r := _create_part("ShinR", Vector3(0.12, 0.28, 0), Vector3(0.13, 0.40, 0.13), pants_mat, 2.8, 45.0, true)

	_create_joint("Chest", pelvis, chest, Vector3(0, 1.10, 0), 25.0)
	_create_joint("Head", chest, head, Vector3(0, 1.55, 0), 35.0)

	_create_joint("UpperArmL", chest, u_arm_l, Vector3(-0.24, 1.50, 0), 55.0)
	_create_joint("ForearmL", u_arm_l, f_arm_l, Vector3(-0.31, 1.22, 0), 45.0)

	_create_joint("UpperArmR", chest, u_arm_r, Vector3(0.24, 1.50, 0), 55.0)
	_create_joint("ForearmR", u_arm_r, f_arm_r, Vector3(0.31, 1.22, 0), 45.0)

	_create_joint("ThighL", pelvis, thigh_l, Vector3(-0.12, 0.87, 0), 45.0)
	_create_joint("ShinL", thigh_l, shin_l, Vector3(-0.12, 0.48, 0), 40.0)

	_create_joint("ThighR", pelvis, thigh_r, Vector3(0.12, 0.87, 0), 45.0)
	_create_joint("ShinR", thigh_r, shin_r, Vector3(0.12, 0.48, 0), 40.0)

func _create_part(part_name: String, local_pos: Vector3, size: Vector3, mat: StandardMaterial3D, part_mass: float, hp: float, is_sphere_cap: bool) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = part_name
	rb.mass = part_mass
	rb.collision_layer = 2
	rb.collision_mask = 1
	rb.linear_damp = 0.6
	rb.angular_damp = 1.2
	rb.set_meta("ragdoll_root", self)
	rb.set_meta("part_name", part_name)

	var mesh_inst := MeshInstance3D.new()
	if part_name == "Head":
		var sm := SphereMesh.new()
		sm.radius = size.x * 0.52
		sm.height = size.y * 1.05
		sm.radial_segments = 14
		sm.rings = 10
		sm.material = mat
		mesh_inst.mesh = sm
	elif is_sphere_cap:
		var cm := CapsuleMesh.new()
		cm.radius = size.x * 0.5
		cm.height = max(size.y, size.x + 0.02)
		cm.radial_segments = 12
		cm.rings = 4
		cm.material = mat
		mesh_inst.mesh = cm
	else:
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = mat
		mesh_inst.mesh = bm

	rb.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	if part_name == "Head":
		var ss := SphereShape3D.new()
		ss.radius = size.x * 0.52
		col.shape = ss
	elif is_sphere_cap:
		var cs := CapsuleShape3D.new()
		cs.radius = size.x * 0.5
		cs.height = max(size.y, size.x + 0.02)
		col.shape = cs
	else:
		var bs := BoxShape3D.new()
		bs.size = size
		col.shape = bs

	rb.add_child(col)
	add_child(rb)
	rb.position = local_pos

	parts[part_name] = rb
	part_hp[part_name] = hp
	part_severed[part_name] = false
	stump_nodes[part_name] = []
	return rb

func _create_joint(child_part_name: String, parent_rb: RigidBody3D, child_rb: RigidBody3D, local_joint_pos: Vector3, swing_deg: float) -> void:
	var joint := ConeTwistJoint3D.new()
	add_child(joint)
	joint.position = local_joint_pos
	joint.node_a = parent_rb.get_path()
	joint.node_b = child_rb.get_path()
	joint.swing_span = deg_to_rad(swing_deg)
	joint.twist_span = deg_to_rad(25.0)
	joint.softness = 0.6
	joints[child_part_name] = joint

	var world_joint_pos := joint.global_position

	var parent_stump := _make_gore_stump(true)
	parent_rb.add_child(parent_stump)
	parent_stump.global_position = world_joint_pos
	stump_nodes[child_part_name].append(parent_stump)
	arterial_anchors[child_part_name] = parent_stump

	var child_stump := _make_gore_stump(false)
	child_rb.add_child(child_stump)
	child_stump.global_position = world_joint_pos
	stump_nodes[child_part_name].append(child_stump)

func _make_gore_stump(with_bone: bool) -> Node3D:
	var holder := Node3D.new()
	holder.visible = false

	var meat := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.068
	sm.height = 0.09
	sm.radial_segments = 10
	sm.rings = 6
	sm.material = flesh_mat
	meat.mesh = sm
	holder.add_child(meat)

	if with_bone:
		var bone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.022
		cm.bottom_radius = 0.026
		cm.height = 0.085
		cm.radial_segments = 8
		cm.material = bone_mat
		bone.mesh = cm
		bone.position = Vector3(0, 0.03, 0)
		holder.add_child(bone)

	return holder

func _physics_process(_delta: float) -> void:
	if is_collapsed:
		return
	var chest: RigidBody3D = parts.get("Chest")
	var head: RigidBody3D = parts.get("Head")
	if is_instance_valid(chest):
		var target_y := global_position.y + 1.32
		var diff_y := target_y - chest.global_position.y
		if diff_y > -0.35:
			chest.apply_central_force(Vector3(0, clampf(diff_y * 280.0, -50.0, 260.0), 0))
		else:
			is_collapsed = true
	if is_instance_valid(head) and not part_severed.get("Head", false):
		head.apply_central_force(Vector3(0, 38.0, 0))

func take_bullet_hit(part_name: String, hit_pos: Vector3, bullet_dir: Vector3, damage: float, impulse_strength: float) -> bool:
	var rb: RigidBody3D = parts.get(part_name)
	if not is_instance_valid(rb):
		return false

	rb.apply_impulse(bullet_dir * impulse_strength, hit_pos - rb.global_position)

	if blood_manager:
		blood_manager.spawn_bullet_impact(hit_pos, -bullet_dir, bullet_dir, clampf(damage / 35.0, 0.7, 1.8))
		blood_manager.attach_body_wound(rb, hit_pos)

	if part_name == "Head" or part_name == "Chest" or part_name == "Pelvis":
		is_collapsed = true

	if not part_hp.has(part_name):
		return false

	part_hp[part_name] -= damage
	if part_hp[part_name] <= 0.0 and not part_severed.get(part_name, false):
		sever_part(part_name, bullet_dir, impulse_strength)
		return true

	return false

func sever_part(part_name: String, blast_dir: Vector3, force: float) -> void:
	if part_severed.get(part_name, false):
		return
	part_severed[part_name] = true
	is_collapsed = true

	var rb: RigidBody3D = parts.get(part_name)
	var joint: Joint3D = joints.get(part_name)
	var bleed_pos := rb.global_position if is_instance_valid(rb) else global_position

	if is_instance_valid(joint):
		bleed_pos = joint.global_position
		joint.queue_free()
		joints.erase(part_name)

	for s in stump_nodes.get(part_name, []):
		if is_instance_valid(s):
			s.visible = true

	var is_head := (part_name == "Head")

	if blood_manager:
		blood_manager.spawn_dismemberment_explosion(bleed_pos, blast_dir, is_head)
		var anchor: Node3D = arterial_anchors.get(part_name)
		if is_instance_valid(anchor):
			blood_manager.spawn_arterial_fountain(anchor, 3.8)

	if is_instance_valid(rb):
		if is_head and force > 13.0:
			rb.visible = false
			rb.collision_layer = 0
			rb.freeze = true
		else:
			var launch := (blast_dir + Vector3(randf_range(-0.35, 0.35), randf_range(0.35, 0.75), randf_range(-0.35, 0.35))).normalized() * max(force * 0.65, 6.5)
			rb.apply_central_impulse(launch)
			rb.angular_velocity = Vector3(randf_range(-18, 18), randf_range(-18, 18), randf_range(-18, 18))

	on_dismembered.emit(is_head)
