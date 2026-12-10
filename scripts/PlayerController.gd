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
	camera.current = true
	camera.make_current()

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
	r_grip.position = Vector3(0,
