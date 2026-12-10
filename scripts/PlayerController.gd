extends CharacterBody3D

signal weapon_changed(weapon_name: String, ammo: int, max_ammo: int)
signal ammo_changed(ammo: int, max_ammo: int)
signal hit_confirmed(is_dismember: bool, is_headshot: bool)

const MOVE_SPEED := 5.8
const GRAVITY := 18.0
const LOOK_SENSITIVITY := 0.0042

var camera: Camera3D
var weapon_holder: Node3D
var glock_node: Node3D
var glock_slide: MeshInstance3D
var rifle_node: Node3D
var rifle_bolt: MeshInstance3D
var muzzle_light: OmniLight3D
var muzzle_flash_mesh: MeshInstance3D

var blood_manager: Node3D
var hud: CanvasLayer

var move_touch_idx: int = -1
var move_origin: Vector2 = Vector2.ZERO
var move_vector: Vector2 = Vector2.ZERO
var look_touch_idx: int = -1
var is_firing: bool = false

var current_weapon: int = 0
var fire_cooldown: float = 0.0
var reload_timer: float = 0.0
var is_reloading: bool = false
var trigger_released: bool = true

var weapons_data := [
	{
		"name": "GLOCK-17",
		"damage": 24.0,
		"impulse": 9.5,
		"fire_rate": 0.17,
		"auto": false,
		"mag_size": 17,
		"ammo": 17,
		"reload_time": 1.1,
		"recoil_pitch": 0.032,
		"recoil_kick": 0.055,
		"spread": 0.008
	},
	{
		"name": "АВТОМАТ AK-74M",
		"damage": 38.0,
		"impulse": 16.5,
		"fire_rate": 0.095,
		"auto": true,
		"mag_size": 30,
		"ammo": 30,
		"reload_time": 1.55,
		"recoil_pitch": 0.026,
		"recoil_kick": 0.075,
		"spread": 0.018
	}
]

var shell_mat: StandardMaterial3D
var shell_mesh: CylinderMesh
var shake_intensity: float = 0.0
var base_cam_pos := Vector3(0, 1.65, 0)

func setup(bm: Node3D, ui: CanvasLayer) -> void:
	blood_manager = bm
	hud = ui

	collision_layer = 4
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0, 0.875, 0)
	add_child(col)

	camera = Camera3D.new()
	camera.fov = 74.0
	camera.position = base_cam_pos
	add_child(camera)

	weapon_holder = Node3D.new()
	weapon_holder.position = Vector3(0.24, -0.21, -0.38)
	camera.add_child(weapon_holder)

	_build_weapons()
	switch_weapon(0)

func _build_weapons() -> void:
	var dark_metal := StandardMaterial3D.new()
	dark_metal.albedo_color = Color(0.11, 0.12, 0.14)
	dark_metal.metallic = 0.78
	dark_metal.roughness = 0.28

	var polymer := StandardMaterial3D.new()
	polymer.albedo_color = Color(0.07, 0.07, 0.08)
	polymer.roughness = 0.65

	var wood_accent := StandardMaterial3D.new()
	wood_accent.albedo_color = Color(0.36, 0.16, 0.07)
	wood_accent.roughness = 0.55

	shell_mat = StandardMaterial3D.new()
	shell_mat.albedo_color = Color(0.88, 0.72, 0.25)
	shell_mat.metallic = 0.85
	shell_mat.roughness = 0.25

	shell_mesh = CylinderMesh.new()
	shell_mesh.top_radius = 0.006
	shell_mesh.bottom_radius = 0.006
	shell_mesh.height = 0.026
	shell_mesh.radial_segments = 6
	shell_mesh.material = shell_mat

	# GLOCK-17
	glock_node = Node3D.new()
	weapon_holder.add_child(glock_node)

	var g_frame := MeshInstance3D.new()
	var gf_box := BoxMesh.new()
	gf_box.size = Vector3(0.036, 0.032, 0.19)
	gf_box.material = polymer
	g_frame.mesh = gf_box
	glock_node.add_child(g_frame)

	var g_grip := MeshInstance3D.new()
	var gg_box := BoxMesh.new()
	gg_box.size = Vector3(0.034, 0.11, 0.048)
	gg_box.material = polymer
	g_grip.mesh = gg_box
	g_grip.position = Vector3(0, -0.055, 0.058)
	g_grip.rotation_degrees = Vector3(14, 0, 0)
	glock_node.add_child(g_grip)

	glock_slide = MeshInstance3D.new()
	var gs_box := BoxMesh.new()
	gs_box.size = Vector3(0.038, 0.034, 0.195)
	gs_box.material = dark_metal
	glock_slide.mesh = gs_box
	glock_slide.position = Vector3(0, 0.026, 0.0)
	glock_node.add_child(glock_slide)

	# AK-74M
	rifle_node = Node3D.new()
	weapon_holder.add_child(rifle_node)

	var r_receiver := MeshInstance3D.new()
	var rr_box := BoxMesh.new()
	rr_box.size = Vector3(0.044, 0.068, 0.28)
	rr_box.material = dark_metal
	r_receiver.mesh = rr_box
	rifle_node.add_child(r_receiver)

	var r_handguard := MeshInstance3D.new()
	var rh_box := BoxMesh.new()
	rh_box.size = Vector3(0.042, 0.056, 0.22)
	rh_box.material = wood_accent
	r_handguard.mesh = rh_box
	r_handguard.position = Vector3(0, 0.004, -0.24)
	rifle_node.add_child(r_handguard)

	var r_barrel := MeshInstance3D.new()
	var rb_cyl := CylinderMesh.new()
	rb_cyl.top_radius = 0.011
	rb_cyl.bottom_radius = 0.012
	rb_cyl.height = 0.26
	rb_cyl.radial_segments = 8
	rb_cyl.material = dark_metal
	r_barrel.mesh = rb_cyl
	r_barrel.rotation_degrees = Vector3(90, 0, 0)
	r_barrel.position = Vector3(0, 0.012, -0.44)
	rifle_node.add_child(r_barrel)

	var r_mag := MeshInstance3D.new()
	var rm_box := BoxMesh.new()
	rm_box.size = Vector3(0.034, 0.18, 0.065)
	rm_box.material = polymer
	r_mag.mesh = rm_box
	r_mag.position = Vector3(0, -0.105, -0.05)
	r_mag.rotation_degrees = Vector3(-18, 0, 0)
	rifle_node.add_child(r_mag)

	var r_grip := MeshInstance3D.new()
	var rg_box := BoxMesh.new()
	rg_box.size = Vector3(0.034, 0.10, 0.045)
	rg_box.material = polymer
	r_grip.mesh = rg_box
	r_grip.position = Vector3(0, -0.068, 0.08)
	r_grip.rotation_degrees = Vector3(16, 0, 0)
	rifle_node.add_child(r_grip)

	rifle_bolt = MeshInstance3D.new()
	var rbolt_box := BoxMesh.new()
	rbolt_box.size = Vector3(0.052, 0.018, 0.09)
	rbolt_box.material = dark_metal
	rifle_bolt.mesh = rbolt_box
	rifle_bolt.position = Vector3(0.012, 0.015, -0.02)
	rifle_node.add_child(rifle_bolt)

	# Muzzle Flash
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.72, 0.28)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 6.0
	muzzle_light.position = Vector3(0, 0.03, -0.62)
	weapon_holder.add_child(muzzle_light)

	muzzle_flash_mesh = MeshInstance3D.new()
	var flash_sphere := SphereMesh.new()
	flash_sphere.radius = 0.065
	flash_sphere.height = 0.13
	var flash_mat := StandardMaterial3D.new()
	flash_mat.albedo_color = Color(1.0, 0.85, 0.35)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(1.0, 0.65, 0.15)
	flash_mat.emission_energy_multiplier = 4.5
	flash_sphere.material = flash_mat
	muzzle_flash_mesh.mesh = flash_sphere
	muzzle_flash_mesh.position = Vector3(0, 0.03, -0.58)
	muzzle_flash_mesh.visible = false
	weapon_holder.add_child(muzzle_flash_mesh)

func switch_weapon(idx: int) -> void:
	current_weapon = idx % weapons_data.size()
	is_reloading = false
	reload_timer = 0.0
	glock_node.visible = (current_weapon == 0)
	rifle_node.visible = (current_weapon == 1)
	muzzle_flash_mesh.position = Vector3(0, 0.03, -0.14 if current_weapon == 0 else -0.60)
	var w: Dictionary = weapons_data[current_weapon]
	weapon_changed.emit(w["name"], w["ammo"], w["mag_size"])

func cycle_weapon() -> void:
	switch_weapon(current_weapon + 1)

func start_reload() -> void:
	var w: Dictionary = weapons_data[current_weapon]
	if is_reloading or w["ammo"] == w["mag_size"]:
		return
	is_reloading = true
	reload_timer = w["reload_time"]

func set_firing(active: bool) -> void:
	is_firing = active
	if not active:
		trigger_released = true

func _input(event: InputEvent) -> void:
	var vp_width := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < vp_width * 0.42 and move_touch_idx == -1:
				move_touch_idx = event.index
				move_origin = event.position
				move_vector = Vector2.ZERO
				if hud and hud.has_method("update_joystick"):
					hud.update_joystick(true, move_origin, move_origin)
			elif event.position.x >= vp_width * 0.42 and look_touch_idx == -1:
				look_touch_idx = event.index
		else:
			if event.index == move_touch_idx:
				move_touch_idx = -1
				move_vector = Vector2.ZERO
				if hud and hud.has_method("update_joystick"):
					hud.update_joystick(false, Vector2.ZERO, Vector2.ZERO)
			elif event.index == look_touch_idx:
				look_touch_idx = -1

	elif event is InputEventScreenDrag:
		if event.index == move_touch_idx:
			var delta := event.position - move_origin
			var max_r := 68.0
			if delta.length() > max_r:
				delta = delta.normalized() * max_r
			move_vector = delta / max_r
			if hud and hud.has_method("update_joystick"):
				hud.update_joystick(true, move_origin, move_origin + delta)
		elif event.index == look_touch_idx or (look_touch_idx == -1 and event.position.x >= vp_width * 0.42):
			rotate_y(-event.relative.x * LOOK_SENSITIVITY)
			camera.rotate_x(-event.relative.y * LOOK_SENSITIVITY)
			camera.rotation.x = clampf(camera.rotation.x, -1.35, 1.35)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var wish_dir := (right * move_vector.x + forward * (-move_vector.y))
	if wish_dir.length() > 1.0:
		wish_dir = wish_dir.normalized()

	velocity.x = wish_dir.x * MOVE_SPEED
	velocity.z = wish_dir.z * MOVE_SPEED
	move_and_slide()

	weapon_holder.position = weapon_holder.position.lerp(Vector3(0.24, -0.21, -0.38), delta * 16.0)
	weapon_holder.rotation.x = lerpf(weapon_holder.rotation.x, -0.45 if is_reloading else 0.0, delta * 14.0)
	glock_slide.position.z = lerpf(glock_slide.position.z, 0.0, delta * 24.0)
	rifle_bolt.position.z = lerpf(rifle_bolt.position.z, -0.02, delta * 24.0)

	if muzzle_light.light_energy > 0.0:
		muzzle_light.light_energy = maxf(0.0, muzzle_light.light_energy - delta * 45.0)
		if muzzle_light.light_energy <= 0.1:
			muzzle_flash_mesh.visible = false

	if shake_intensity > 0.0:
		camera.position = base_cam_pos + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake_intensity
		shake_intensity = maxf(0.0, shake_intensity - delta * 0.25)
	else:
		camera.position = base_cam_pos

	if is_reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			is_reloading = false
			var w: Dictionary = weapons_data[current_weapon]
			w["ammo"] = w["mag_size"]
			ammo_changed.emit(w["ammo"], w["mag_size"])
		return

	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if is_firing and fire_cooldown <= 0.0:
		var w: Dictionary = weapons_data[current_weapon]
		if not w["auto"] and not trigger_released:
			return
		if w["ammo"] <= 0:
			start_reload()
			return
		_fire_weapon()

func _fire_weapon() -> void:
	var w: Dictionary = weapons_data[current_weapon]
	w["ammo"] -= 1
	fire_cooldown = w["fire_rate"]
	trigger_released = false
	ammo_changed.emit(w["ammo"], w["mag_size"])

	weapon_holder.position.z += w["recoil_kick"]
	weapon_holder.rotation.x += w["recoil_pitch"] * 2.2
	camera.rotate_x(w["recoil_pitch"])
	camera.rotation.x = clampf(camera.rotation.x, -1.35, 1.35)
	shake_intensity = 0.016 if current_weapon == 0 else 0.024

	muzzle_light.light_energy = 3.5
	muzzle_flash_mesh.visible = true
	muzzle_flash_mesh.rotation.z = randf() * TAU

	if current_weapon == 0:
		glock_slide.position.z = 0.055
	else:
		rifle_bolt.position.z = 0.055

	_eject_shell()

	var spread: float = w["spread"]
	var ray_origin := camera.global_position
	var ray_dir := (-camera.global_transform.basis.z + Vector3(
		randf_range(-spread, spread),
		randf_range(-spread, spread),
		randf_range(-spread, spread)
	)).normalized()

	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 65.0)
	query.collision_mask = 1 | 2
	var hit := space.intersect_ray(query)

	if not hit.is_empty():
		var collider: Object = hit["collider"]
		var hit_pos: Vector3 = hit["position"]
		var hit_normal: Vector3 = hit["normal"]

		if collider is RigidBody3D and collider.has_meta("ragdoll_root"):
			var ragdoll: Node3D = collider.get_meta("ragdoll_root")
			var part_name: String = collider.get_meta("part_name")
			if is_instance_valid(ragdoll) and ragdoll.has_method("take_bullet_hit"):
				var severed: bool = ragdoll.take_bullet_hit(part_name, hit_pos, ray_dir, w["damage"], w["impulse"])
				hit_confirmed.emit(severed, part_name == "Head")
		else:
			_spawn_wall_spark(hit_pos, hit_normal)

func _eject_shell() -> void:
	if not is_instance_valid(blood_manager):
		return
	var shell := RigidBody3D.new()
	shell.collision_layer = 8
	shell.collision_mask = 1
	shell.mass = 0.04

	var m := MeshInstance3D.new()
	m.mesh = shell_mesh
	shell.add_child(m)

	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.012, 0.026, 0.012)
	c.shape = s
	shell.add_child(c)

	blood_manager.add_child(shell)
	shell.global_position = weapon_holder.global_position + camera.global_transform.basis.x * 0.05
	var eject_dir := (camera.global_transform.basis.x * 1.4 + Vector3.UP * 1.2 - camera.global_transform.basis.z * 0.2).normalized()
	shell.apply_central_impulse(eject_dir * randf_range(1.6, 2.5))
	shell.angular_velocity = Vector3(randf_range(-25, 25), randf_range(-25, 25), randf_range(-25, 25))

	get_tree().create_timer(3.0).timeout.connect(func():
		if is_instance_valid(shell):
			shell.queue_free()
	)

func _spawn_wall_spark(pos: Vector3, normal: Vector3) -> void:
	if not is_instance_valid(blood_manager):
		return
	var p := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.02
	sm.height = 0.04
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.45)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.7, 0.2)
	mat.emission_energy_multiplier = 3.0
	sm.material = mat
	p.mesh = sm
	p.amount = 8
	p.lifetime = 0.22
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = normal
	p.spread = 45.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	blood_manager.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
