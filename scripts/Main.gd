extends Node3D

const BloodManagerScript = preload("res://scripts/BloodManager.gd")
const RagdollEnemyScript = preload("res://scripts/RagdollEnemy.gd")
const PlayerControllerScript = preload("res://scripts/PlayerController.gd")
const TouchHUDScript = preload("res://scripts/TouchHUD.gd")

var blood_manager: Node3D
var player: CharacterBody3D
var hud: CanvasLayer
var enemies: Array[Node3D] = []

func _ready() -> void:
	_setup_environment()
	_build_arena()

	blood_manager = BloodManagerScript.new()
	add_child(blood_manager)

	hud = TouchHUDScript.new()
	add_child(hud)

	player = PlayerControllerScript.new()
	add_child(player)
	player.position = Vector3(0, 0.2, 4.5)
	player.setup(blood_manager, hud)

	hud.fire_pressed.connect(player.set_firing)
	hud.switch_weapon_pressed.connect(player.cycle_weapon)
	hud.reload_pressed.connect(player.start_reload)
	hud.spawn_one_pressed.connect(_spawn_dummy_in_front)
	hud.spawn_wave_pressed.connect(_spawn_wave)
	hud.clear_arena_pressed.connect(_clear_arena)

	player.weapon_changed.connect(hud.update_weapon_text)
	player.ammo_changed.connect(func(a, m): hud.update_weapon_text(player.weapons_data[player.current_weapon]["name"], a, m))
	player.hit_confirmed.connect(_on_player_hit)

	spawn_enemy(Vector3(-1.4, 0.05, -1.5))
	spawn_enemy(Vector3(1.4, 0.05, -2.2))

func _setup_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.06, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.30, 0.34)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.07, 0.09)
	env.fog_density = 0.022
	world_env.environment = env
	add_child(world_env)

	var dir_light := DirectionalLight3D.new()
	dir_light.rotation_degrees = Vector3(-52, 32, 0)
	dir_light.light_color = Color(0.95, 0.90, 0.86)
	dir_light.light_energy = 1.35
	dir_light.shadow_enabled = true
	add_child(dir_light)

func _build_arena() -> void:
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.24, 0.24, 0.27)
	floor_mat.roughness = 0.78

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.18, 0.19, 0.22)
	wall_mat.roughness = 0.85

	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.32, 0.14, 0.14)
	pillar_mat.roughness = 0.7

	_create_static_box(Vector3(0, -0.5, 0), Vector3(24, 1, 24), floor_mat)
	_create_static_box(Vector3(0, 2.5, -12), Vector3(24, 6, 1), wall_mat)
	_create_static_box(Vector3(0, 2.5, 12), Vector3(24, 6, 1), wall_mat)
	_create_static_box(Vector3(-12, 2.5, 0), Vector3(1, 6, 24), wall_mat)
	_create_static_box(Vector3(12, 2.5, 0), Vector3(1, 6, 24), wall_mat)

	_create_static_box(Vector3(0, 1.8, -5.5), Vector3(7.5, 3.6, 0.5), wall_mat)
	_create_static_box(Vector3(-4.2, 2.0, -2.5), Vector3(0.8, 4.0, 0.8), pillar_mat)
	_create_static_box(Vector3(4.2, 2.0, -2.5), Vector3(0.8, 4.0, 0.8), pillar_mat)

func _create_static_box(pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 1 | 2 | 4 | 8

	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	m.mesh = bm
	sb.add_child(m)

	var c := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	c.shape = bs
	sb.add_child(c)

	add_child(sb)
	sb.position = pos

func spawn_enemy(pos: Vector3) -> void:
	var enemy := RagdollEnemyScript.new()
	add_child(enemy)
	enemy.setup(blood_manager, pos)
	enemy.on_dismembered.connect(func(_is_head: bool):
		hud.flash_hit(true)
		_trigger_hitstop()
	)
	enemies.append(enemy)

func _spawn_dummy_in_front() -> void:
	var forward := -player.global_transform.basis.z
	forward.y = 0
	forward = forward.normalized()
	var pos := player.global_position + forward * 3.2
	pos.x = clampf(pos.x, -9.5, 9.5)
	pos.z = clampf(pos.z, -9.5, 9.5)
	pos.y = 0.05
	spawn_enemy(pos)

func _spawn_wave() -> void:
	var forward := -player.global_transform.basis.z
	forward.y = 0
	forward = forward.normalized()
	var right := player.global_transform.basis.x
	for i in range(-1, 2):
		var pos := player.global_position + forward * 3.8 + right * (i * 1.4)
		pos.x = clampf(pos.x, -9.5, 9.5)
		pos.z = clampf(pos.z, -9.5, 9.5)
		pos.y = 0.05
		spawn_enemy(pos)

func _clear_arena() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	blood_manager.clear_all()
	_spawn_dummy_in_front()

func _on_player_hit(is_dismember: bool, _is_headshot: bool) -> void:
	hud.flash_hit(is_dismember)

func _trigger_hitstop() -> void:
	Engine.time_scale = 0.22
	await get_tree().create_timer(0.035, true, false, true).timeout
	Engine.time_scale = 1.0
