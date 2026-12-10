extends Node3D

var sfx: SoundFX
var blood: BloodSystem
var player: FirstPersonPlayer
var ui: GameUI

var enemies: Array[GoreEnemy] = []
var barrels: Array[ExplosiveBarrel] = []
var wave_num: int = 1
var wave_spawning: bool = false

func _ready() -> void:
	_setup_lighting()
	_build_arena()

	sfx = SoundFX.new()
	add_child(sfx)

	blood = BloodSystem.new()
	add_child(blood)

	ui = GameUI.new()
	add_child(ui)

	player = FirstPersonPlayer.new()
	add_child(player)
	player.position = Vector3(0.0, 0.2, 6.0)
	player.setup(blood, sfx, ui)

	ui.fire_pressed.connect(player.set_firing)
	ui.switch_pressed.connect(player.cycle_weapon)
	ui.reload_pressed.connect(player.start_reload)
	ui.kick_pressed.connect(player.do_kick)
	ui.spawn_enemy_pressed.connect(_spawn_enemy_ahead)
	ui.spawn_barrel_pressed.connect(_spawn_barrel_ahead)
	ui.next_wave_pressed.connect(_start_next_wave)
	ui.clear_pressed.connect(_clear_arena)

	player.weapon_updated.connect(ui.set_weapon_info)
	player.hp_updated.connect(ui.set_hp)
	player.hit_event.connect(_on_hit_event)
	player.player_died.connect(_on_player_dead)

	_spawn_wave_pack(3)
	spawn_barrel(Vector3(0.0, 0.6, -1.5))
	spawn_barrel(Vector3(-3.2, 0.6, -3.5))

func _process(delta: float) -> void:
	# Clean dead references and auto-advance wave when arena is cleared
	for i in range(enemies.size() - 1, -1, -1):
		if not is_instance_valid(enemies[i]):
			enemies.remove_at(i)

	var alive_count := 0
	for e in enemies:
		if e.is_alive:
			alive_count += 1

	if alive_count == 0 and not wave_spawning and player.hp > 0:
		wave_spawning = true
		get_tree().create_timer(2.2).timeout.connect(func():
			if is_instance_valid(self):
				wave_num += 1
				ui.set_wave(wave_num)
				_spawn_wave_pack(mini(2 + wave_num, 8))
				if barrels.size() < 3:
					spawn_barrel(Vector3(randf_range(-5.0, 5.0), 0.6, randf_range(-5.0, 2.0)))
				wave_spawning = false
		)

func _setup_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.08, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.44, 0.50)
	env.ambient_light_energy = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.09, 0.12)
	env.fog_density = 0.018

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.88)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	add_child(sun)

func _build_arena() -> void:
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.26, 0.26, 0.29)
	floor_mat.roughness = 0.78

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.20, 0.21, 0.24)
	wall_mat.roughness = 0.85

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.38, 0.12, 0.12)
	trim_mat.roughness = 0.7

	# Main Floor
	_add_box(Vector3(0, -0.5, 0), Vector3(28, 1, 28), floor_mat)
	# Outer Walls
	_add_box(Vector3(0, 2.5, -14), Vector3(28, 6, 1), wall_mat)
	_add_box(Vector3(0, 2.5, 14), Vector3(28, 6, 1), wall_mat)
	_add_box(Vector3(-14, 2.5, 0), Vector3(1, 6, 28), wall_mat)
	_add_box(Vector3(14, 2.5, 0), Vector3(1, 6, 28), wall_mat)

	# Cover Walls & Pillars (great for wall blood splatters)
	_add_box(Vector3(0, 1.8, -7.5), Vector3(9.0, 3.6, 0.6), wall_mat)
	_add_box(Vector3(-5.0, 2.0, -2.5), Vector3(1.0, 4.0, 1.0), trim_mat)
	_add_box(Vector3(5.0, 2.0, -2.5), Vector3(1.0, 4.0, 1.0), trim_mat)
	_add_box(Vector3(-5.0, 2.0, 3.5), Vector3(1.0, 4.0, 1.0), trim_mat)
	_add_box(Vector3(5.0, 2.0, 3.5), Vector3(1.0, 4.0, 1.0), trim_mat)

func _add_box(pos: Vector3, sz: Vector3, mat: StandardMaterial3D) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 1 | 2 | 4 | 8

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	sb.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)

	add_child(sb)
	sb.position = pos

func spawn_enemy(pos: Vector3) -> void:
	var e := GoreEnemy.new()
	add_child(e)
	e.setup(blood, sfx, player, pos)
	e.dismembered.connect(func(_is_head: bool):
		ui.flash_hitmarker(true)
		_hitstop()
	)
	enemies.append(e)

func spawn_barrel(pos: Vector3) -> void:
	var b := ExplosiveBarrel.new()
	add_child(b)
	b.setup(blood, sfx, self, pos)
	barrels.append(b)

func detonate_at(center: Vector3, radius: float, max_dmg: float) -> void:
	player.add_camera_shake(0.08)
	for e in enemies:
		if is_instance_valid(e):
			e.apply_explosion(center, radius, max_dmg)
	for b in barrels:
		if is_instance_valid(b) and not b.exploded:
			if b.global_position.distance_to(center) < radius * 0.85:
				b.call_deferred("explode")

func _spawn_enemy_ahead() -> void:
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var pos := player.global_position + fwd * 4.5 + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
	pos.x = clampf(pos.x, -11.5, 11.5)
	pos.z = clampf(pos.z, -11.5, 11.5)
	pos.y = 0.05
	spawn_enemy(pos)

func _spawn_barrel_ahead() -> void:
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var pos := player.global_position + fwd * 3.2
	pos.x = clampf(pos.x, -11.5, 11.5)
	pos.z = clampf(pos.z, -11.5, 11.5)
	pos.y = 0.65
	spawn_barrel(pos)

func _spawn_wave_pack(count: int) -> void:
	var spots := [
		Vector3(-6.5, 0.05, -9.5),
		Vector3(0.0, 0.05, -10.5),
		Vector3(6.5, 0.05, -9.5),
		Vector3(-9.5, 0.05, -2.0),
		Vector3(9.5, 0.05, -2.0),
		Vector3(-8.0, 0.05, 6.0),
		Vector3(8.0, 0.05, 6.0),
		Vector3(0.0, 0.05, -5.0)
	]
	for i in range(count):
		var p: Vector3 = spots[i % spots.size()] + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
		if p.distance_to(player.global_position) < 3.5:
			p = -p
		spawn_enemy(p)

func _start_next_wave() -> void:
	wave_num += 1
	ui.set_wave(wave_num)
	_spawn_wave_pack(mini(2 + wave_num, 8))

func _clear_arena() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	for b in barrels:
		if is_instance_valid(b):
			b.queue_free()
	barrels.clear()
	blood.clear_all()
	wave_num = 1
	ui.set_wave(1)
	_spawn_wave_pack(2)
	spawn_barrel(Vector3(0.0, 0.6, -2.0))

func _on_hit_event(is_dismember: bool) -> void:
	ui.flash_hitmarker(is_dismember)

func _on_player_dead() -> void:
	ui.show_death_banner()
	get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(player):
			player.respawn(Vector3(0.0, 0.2, 6.5))
			ui.hide_death_banner()
			_clear_arena()
	)

func _hitstop() -> void:
	Engine.time_scale = 0.24
	await get_tree().create_timer(0.032, true, false, true).timeout
	Engine.time_scale = 1.0


# ==============================================================================
# 1. PROCEDURAL SOUND SYNTHESIZER (NO EXTERNAL AUDIO FILES REQUIRED)
# ==============================================================================
class SoundFX extends Node:
	var players: Array[AudioStreamPlayer] = []
	var next_idx: int = 0

	var wav_glock: AudioStreamWAV
	var wav_rifle: AudioStreamWAV
	var wav_reload: AudioStreamWAV
	var wav_flesh: AudioStreamWAV
	var wav_gore: AudioStreamWAV
	var wav_boom: AudioStreamWAV
	var wav_kick: AudioStreamWAV

	func _ready() -> void:
		for i in range(10):
			var p := AudioStreamPlayer.new()
			add_child(p)
			players.append(p)

		wav_glock = _make_gunshot(0.14, 150.0, 0.85)
		wav_rifle = _make_gunshot(0.19, 110.0, 1.0)
		wav_reload = _make_click(0.22)
		wav_flesh = _make_flesh(0.12)
		wav_gore = _make_gore_rip(0.28)
		wav_boom = _make_explosion(0.65)
		wav_kick = _make_gunshot(0.11, 85.0, 0.65)

	func play_sound(stream: AudioStreamWAV, vol_db: float = -4.0, pitch_var: float = 0.08) -> void:
		if stream == null or players.is_empty():
			return
		var p := players[next_idx]
		next_idx = (next_idx + 1) % players.size()
		p.stream = stream
		p.volume_db = vol_db
		p.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
		p.play()

	func _make_gunshot(dur: float, base_freq: float, punch: float) -> AudioStreamWAV:
		var rate := 22050
		var count := int(dur * rate)
		var data := PackedByteArray()
		data.resize(count)
		var lp := 0.0
		for i in range(count):
			var t := float(i) / float(rate)
			var env := exp(-t * 26.0)
			var noise := randf_range(-1.0, 1.0)
			lp = lerpf(lp, noise, 0.45)
			var thump := sin(TAU * base_freq * exp(-t * 18.0) * t) * exp(-t * 32.0) * punch
			var s := clampf((lp * 0.75 + thump) * env * 1.3, -1.0, 1.0)
			var b := int(s * 127.0)
			if b < 0:
				b += 256
			data[i] = b
		return _wrap_wav(data, rate)

	func _make_click(dur: float) -> AudioStreamWAV:
		var rate := 22050
		var count := int(dur * rate)
		var data := PackedByteArray()
		data.resize(count)
		for i in range(count):
			var t := float(i) / float(rate)
			var env1 := exp(-t * 65.0)
			var env2 := exp(-absf(t - 0.11) * 75.0) if t > 0.09 else 0.0
			var tone := sin(TAU * 920.0 * t) * 0.5 + randf_range(-0.5, 0.5)
			var s := clampf(tone * (env1 + env2) * 0.9, -1.0, 1.0)
			var b := int(s * 127.0)
			if b < 0:
				b += 256
			data[i] = b
		return _wrap_wav(data, rate)

	func _make_flesh(dur: float) -> AudioStreamWAV:
		var rate := 22050
		var count := int(dur * rate)
		var data := PackedByteArray()
		data.resize(count)
		var lp := 0.0
		for i in range(count):
			var t := float(i) / float(rate)
			var env := exp(-t * 35.0)
			lp = lerpf(lp, randf_range(-1.0, 1.0), 0.22)
			var s := clampf(lp * env * 1.4, -1.0, 1.0)
			var b := int(s * 127.0)
			if b < 0:
				b += 256
			data[i] = b
		return _wrap_wav(data, rate)

	func _make_gore_rip(dur: float) -> AudioStreamWAV:
		var rate := 22050
		var count := int(dur * rate)
		var data := PackedByteArray()
		data.resize(count)
		var lp := 0.0
		for i in range(count):
			var t := float(i) / float(rate)
			var env := exp(-t * 14.0)
			lp = lerpf(lp, randf_range(-1.0, 1.0), 0.32)
			var crunch := sin(TAU * (240.0 + sin(t * 90.0) * 110.0) * t) * 0.45
			var s := clampf((lp * 0.8 + crunch) * env * 1.3, -1.0, 1.0)
			var b := int(s * 127.0)
			if b < 0:
				b += 256
			data[i] = b
		return _wrap_wav(data, rate)

	func _make_explosion(dur: float) -> AudioStreamWAV:
		var rate := 22050
		var count := int(dur * rate)
		var data := PackedByteArray()
		data.resize(count)
		var lp := 0.0
		for i in range(count):
			var t := float(i) / float(rate)
			var env := exp(-t * 5.8)
			lp = lerpf(lp, randf_range(-1.0, 1.0), 0.14)
			var sub := sin(TAU * 52.0 * exp(-t * 3.0) * t) * 0.7
			var s := clampf((lp * 0.95 + sub) * env * 1.4, -1.0, 1.0)
			var b := int(s * 127.0)
			if b < 0:
				b += 256
			data[i] = b
		return _wrap_wav(data, rate)

	func _wrap_wav(bytes: PackedByteArray, rate: int) -> AudioStreamWAV:
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_8_BITS
		w.mix_rate = rate
		w.stereo = false
		w.data = bytes
		return w


# ==============================================================================
# 2. BLOOD, SPLATTER DECALS, ARTERIAL FOUNTAINS & GIBLETS
# ==============================================================================
class BloodSystem extends Node3D:
	const MAX_DECALS := 260
	const MAX_GIBLETS := 48

	var decals: Array[MeshInstance3D] = []
	var giblets: Array[RigidBody3D] = []

	var mat_drop: StandardMaterial3D
	var mat_pool: StandardMaterial3D
	var mat_scorch: StandardMaterial3D
	var mat_meat: StandardMaterial3D
	var mesh_drop: SphereMesh
	var mesh_pool: CylinderMesh

	func _ready() -> void:
		mat_drop = StandardMaterial3D.new()
		mat_drop.albedo_color = Color(0.62, 0.01, 0.01)
		mat_drop.roughness = 0.12

		mat_pool = StandardMaterial3D.new()
		mat_pool.albedo_color = Color(0.42, 0.0, 0.005, 0.96)
		mat_pool.roughness = 0.06
		mat_pool.metallic = 0.12
		mat_pool.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

		mat_scorch = StandardMaterial3D.new()
		mat_scorch.albedo_color = Color(0.05, 0.05, 0.05, 0.92)
		mat_scorch.roughness = 0.95
		mat_scorch.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

		mat_meat = StandardMaterial3D.new()
		mat_meat.albedo_color = Color(0.54, 0.02, 0.02)
		mat_meat.roughness = 0.18

		mesh_drop = SphereMesh.new()
		mesh_drop.radius = 0.042
		mesh_drop.height = 0.084
		mesh_drop.radial_segments = 6
		mesh_drop.rings = 4
		mesh_drop.material = mat_drop

		mesh_pool = CylinderMesh.new()
		mesh_pool.top_radius = 0.5
		mesh_pool.bottom_radius = 0.5
		mesh_pool.height = 0.006
		mesh_pool.radial_segments = 14
		mesh_pool.material = mat_pool

	func bullet_impact(pos: Vector3, dir: Vector3, power: float) -> void:
		_burst(pos, -dir, int(18 * power), 2.0, 5.0, 0.6)
		var exit_pos := pos + dir * 0.25
		_burst(exit_pos, dir, int(30 * power), 3.5, 8.2, 0.8)
		splatter_ray(exit_pos, dir, 5.0, randf_range(0.30, 0.62) * power)
		splatter_ray(pos, Vector3.DOWN, 4.0, randf_range(0.24, 0.48) * power)

	func dismember_explosion(pos: Vector3, dir: Vector3, is_head: bool) -> void:
		_burst(pos, (dir + Vector3.UP * 0.5).normalized(), 80 if is_head else 55, 3.0, 9.5, 1.0)
		splatter_ray(pos, Vector3.DOWN, 5.0, randf_range(0.75, 1.25))
		for i in range(4):
			var d := (dir + Vector3(randf_range(-0.7, 0.7), randf_range(-0.4, 0.5), randf_range(-0.7, 0.7))).normalized()
			splatter_ray(pos, d, 5.5, randf_range(0.4, 0.8))
		var g_count := 9 if is_head else 5
		for i in range(g_count):
			_spawn_giblet(pos, dir)

	func arterial_fountain(anchor: Node3D, duration: float = 3.4) -> void:
		if not is_instance_valid(anchor):
			return
		var p := CPUParticles3D.new()
		p.mesh = mesh_drop
		p.amount = 50
		p.lifetime = 0.72
		p.explosiveness = 0.15
		p.direction = Vector3(0, 1, 0)
		p.spread = 28.0
		p.initial_velocity_min = 2.4
		p.initial_velocity_max = 4.6
		p.gravity = Vector3(0, -13.5, 0)
		p.scale_amount_min = 0.55
		p.scale_amount_max = 1.2
		anchor.add_child(p)
		p.emitting = true

		get_tree().create_timer(duration).timeout.connect(func():
			if is_instance_valid(p):
				p.emitting = false
				if is_instance_valid(anchor):
					splatter_ray(anchor.global_position, Vector3.DOWN, 4.0, randf_range(0.6, 1.0))
				get_tree().create_timer(1.0).timeout.connect(func():
					if is_instance_valid(p):
						p.queue_free()
				)
		)

	func attach_wound(part: Node3D, pos: Vector3) -> void:
		if not is_instance_valid(part):
			return
		var w := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = randf_range(0.045, 0.072)
		s.height = s.radius * 1.25
		s.radial_segments = 8
		s.rings = 6
		s.material = mat_pool
		w.mesh = s
		part.add_child(w)
		w.global_position = pos

	func spawn_scorch(pos: Vector3, radius: float) -> void:
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.008
		cm.radial_segments = 16
		cm.material = mat_scorch
		m.mesh = cm
		add_child(m)
		m.global_position = Vector3(pos.x, 0.007, pos.z)
		decals.append(m)
		if decals.size() > MAX_DECALS:
			var old: MeshInstance3D = decals.pop_front()
			if is_instance_valid(old):
				old.queue_free()

	func splatter_ray(origin: Vector3, dir: Vector3, dist: float, radius: float) -> void:
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * dist)
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return
		var h_pos: Vector3 = hit["position"]
		var norm: Vector3 = hit["normal"]

		var puddle := MeshInstance3D.new()
		puddle.mesh = mesh_pool
		add_child(puddle)
		puddle.global_position = h_pos + norm * 0.006
		if absf(norm.dot(Vector3.UP)) < 0.99:
			puddle.look_at(puddle.global_position + norm, Vector3.UP)
			puddle.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		puddle.rotate_object_local(Vector3.UP, randf() * TAU)

		var target_scale := Vector3(radius * randf_range(0.85, 1.3), 1.0, radius * randf_range(0.85, 1.3))
		puddle.scale = target_scale * 0.25
		var tw := create_tween()
		tw.tween_property(puddle, "scale", target_scale, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

		decals.append(puddle)
		if decals.size() > MAX_DECALS:
			var old: MeshInstance3D = decals.pop_front()
			if is_instance_valid(old):
				old.queue_free()

	func _burst(pos: Vector3, dir: Vector3, count: int, v_min: float, v_max: float, life: float) -> void:
		var p := CPUParticles3D.new()
		p.mesh = mesh_drop
		p.amount = clampi(count, 8, 95)
		p.lifetime = life
		p.one_shot = true
		p.explosiveness = 0.92
		p.direction = dir if dir.length_squared() > 0.001 else Vector3.UP
		p.spread = 54.0
		p.initial_velocity_min = v_min
		p.initial_velocity_max = v_max
		p.gravity = Vector3(0, -14.5, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.4
		add_child(p)
		p.global_position = pos
		p.emitting = true
		p.finished.connect(p.queue_free)

	func _spawn_giblet(pos: Vector3, dir: Vector3) -> void:
		var gib := RigidBody3D.new()
		gib.collision_layer = 8
		gib.collision_mask = 1
		gib.mass = 0.25

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(0.05, 0.11), randf_range(0.04, 0.09), randf_range(0.05, 0.11))
		bm.material = mat_meat
		mi.mesh = bm
		gib.add_child(mi)

		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		gib.add_child(cs)

		add_child(gib)
		gib.global_position = pos + Vector3(randf_range(-0.1, 0.1), randf_range(0.0, 0.15), randf_range(-0.1, 0.1))
		var imp := (dir + Vector3(randf_range(-0.8, 0.8), randf_range(0.45, 1.35), randf_range(-0.8, 0.8))).normalized() * randf_range(2.8, 6.2)
		gib.apply_central_impulse(imp)
		gib.angular_velocity = Vector3(randf_range(-16, 16), randf_range(-16, 16), randf_range(-16, 16))

		giblets.append(gib)
		if giblets.size() > MAX_GIBLETS:
			var old: RigidBody3D = giblets.pop_front()
			if is_instance_valid(old):
				old.queue_free()

	func clear_all() -> void:
		for d in decals:
			if is_instance_valid(d):
				d.queue_free()
		decals.clear()
		for g in giblets:
			if is_instance_valid(g):
				g.queue_free()
		giblets.clear()


# ==============================================================================
# 3. ACTIVE AI ENEMY RAGDOLL WITH DISMEMBERMENT & EXPOSED BONES
# ==============================================================================
class GoreEnemy extends Node3D:
	signal dismembered(is_headshot: bool)

	var blood: BloodSystem
	var sfx: SoundFX
	var target_player: Node3D

	var is_alive: bool = true
	var legs_intact: int = 2
	var move_speed: float = 2.8
	var walk_phase: float = 0.0
	var attack_cd: float = 0.0

	var parts: Dictionary = {}
	var joints: Dictionary = {}
	var hp: Dictionary = {}
	var severed: Dictionary = {}
	var stumps: Dictionary = {}
	var anchors: Dictionary = {}

	var mat_skin: StandardMaterial3D
	var mat_shirt: StandardMaterial3D
	var mat_pants: StandardMaterial3D
	var mat_flesh: StandardMaterial3D
	var mat_bone: StandardMaterial3D

	func setup(bm: BloodSystem, sound: SoundFX, plr: Node3D, pos: Vector3) -> void:
		blood = bm
		sfx = sound
		target_player = plr
		global_position = pos
		move_speed = randf_range(2.3, 3.3)
		walk_phase = randf() * TAU

		var shirt_colors := [
			Color(0.24, 0.12, 0.12),
			Color(0.16, 0.22, 0.28),
			Color(0.26, 0.24, 0.16),
			Color(0.18, 0.18, 0.20)
		]

		mat_skin = StandardMaterial3D.new()
		mat_skin.albedo_color = Color(0.68, 0.72, 0.62)
		mat_skin.roughness = 0.7

		mat_shirt = StandardMaterial3D.new()
		mat_shirt.albedo_color = shirt_colors[randi() % shirt_colors.size()]
		mat_shirt.roughness = 0.85

		mat_pants = StandardMaterial3D.new()
		mat_pants.albedo_color = Color(0.13, 0.14, 0.17)
		mat_pants.roughness = 0.88

		mat_flesh = StandardMaterial3D.new()
		mat_flesh.albedo_color = Color(0.58, 0.01, 0.01)
		mat_flesh.roughness = 0.14

		mat_bone = StandardMaterial3D.new()
		mat_bone.albedo_color = Color(0.93, 0.89, 0.78)
		mat_bone.roughness = 0.35

		_build_body()

	func _build_body() -> void:
		var pelvis := _part("Pelvis", Vector3(0, 0.98, 0), Vector3(0.36, 0.22, 0.22), mat_pants, 8.0, 95.0, false)
		var chest := _part("Chest", Vector3(0, 1.32, 0), Vector3(0.42, 0.44, 0.24), mat_shirt, 12.0, 95.0, false)
		var head := _part("Head", Vector3(0, 1.70, 0), Vector3(0.24, 0.26, 0.24), mat_skin, 3.0, 36.0, true)
		_add_face(head)

		var u_arm_l := _part("UpperArmL", Vector3(-0.31, 1.38, 0), Vector3(0.13, 0.30, 0.13), mat_shirt, 2.0, 38.0, true)
		var f_arm_l := _part("ForearmL", Vector3(-0.31, 1.06, 0), Vector3(0.11, 0.30, 0.11), mat_skin, 1.5, 30.0, true)

		var u_arm_r := _part("UpperArmR", Vector3(0.31, 1.38, 0), Vector3(0.13, 0.30, 0.13), mat_shirt, 2.0, 38.0, true)
		var f_arm_r := _part("ForearmR", Vector3(0.31, 1.06, 0), Vector3(0.11, 0.30, 0.11), mat_skin, 1.5, 30.0, true)

		var thigh_l := _part("ThighL", Vector3(-0.12, 0.68, 0), Vector3(0.16, 0.38, 0.16), mat_pants, 3.6, 48.0, true)
		var shin_l := _part("ShinL", Vector3(-0.12, 0.28, 0), Vector3(0.13, 0.40, 0.13), mat_pants, 2.6, 38.0, true)

		var thigh_r := _part("ThighR", Vector3(0.12, 0.68, 0), Vector3(0.16, 0.38, 0.16), mat_pants, 3.6, 48.0, true)
		var shin_r := _part("ShinR", Vector3(0.12, 0.28, 0), Vector3(0.13, 0.40, 0.13), mat_pants, 2.6, 38.0, true)

		_joint("Chest", pelvis, chest, Vector3(0, 1.10, 0), 22.0)
		_joint("Head", chest, head, Vector3(0, 1.55, 0), 32.0)

		_joint("UpperArmL", chest, u_arm_l, Vector3(-0.24, 1.50, 0), 55.0)
		_joint("ForearmL", u_arm_l, f_arm_l, Vector3(-0.31, 1.22, 0), 45.0)

		_joint("UpperArmR", chest, u_arm_r, Vector3(0.24, 1.50, 0), 55.0)
		_joint("ForearmR", u_arm_r, f_arm_r, Vector3(0.31, 1.22, 0), 45.0)

		_joint("ThighL", pelvis, thigh_l, Vector3(-0.12, 0.87, 0), 42.0)
		_joint("ShinL", thigh_l, shin_l, Vector3(-0.12, 0.48, 0), 38.0)

		_joint("ThighR", pelvis, thigh_r, Vector3(0.12, 0.87, 0), 42.0)
		_joint("ShinR", thigh_r, shin_r, Vector3(0.12, 0.48, 0), 38.0)

	func _add_face(head_rb: RigidBody3D) -> void:
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = Color(0.95, 0.15, 0.1)
		eye_mat.emission_enabled = true
		eye_mat.emission = Color(0.9, 0.1, 0.05)
		eye_mat.emission_energy_multiplier = 2.0

		for side in [-1.0, 1.0]:
			var eye := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.018
			sm.height = 0.036
			sm.material = eye_mat
			eye.mesh = sm
			eye.position = Vector3(side * 0.045, 0.025, -0.115)
			head_rb.add_child(eye)

	func _part(p_name: String, l_pos: Vector3, sz: Vector3, mat: StandardMaterial3D, p_mass: float, p_hp: float, capsule: bool) -> RigidBody3D:
		var rb := RigidBody3D.new()
		rb.name = p_name
		rb.mass = p_mass
		rb.collision_layer = 2
		rb.collision_mask = 1
		rb.linear_damp = 0.8
		rb.angular_damp = 1.6
		rb.set_meta("enemy_root", self)
		rb.set_meta("part_name", p_name)

		var mi := MeshInstance3D.new()
		if p_name == "Head":
			var sm := SphereMesh.new()
			sm.radius = sz.x * 0.52
			sm.height = sz.y * 1.05
			sm.radial_segments = 12
			sm.rings = 8
			sm.material = mat
			mi.mesh = sm
		elif capsule:
			var cm := CapsuleMesh.new()
			cm.radius = sz.x * 0.5
			cm.height = maxf(sz.y, sz.x + 0.02)
			cm.radial_segments = 10
			cm.rings = 4
			cm.material = mat
			mi.mesh = cm
		else:
			var bm := BoxMesh.new()
			bm.size = sz
			bm.material = mat
			mi.mesh = bm
		rb.add_child(mi)

		var cs := CollisionShape3D.new()
		if p_name == "Head":
			var ss := SphereShape3D.new()
			ss.radius = sz.x * 0.52
			cs.shape = ss
		elif capsule:
			var csh := CapsuleShape3D.new()
			csh.radius = sz.x * 0.5
			csh.height = maxf(sz.y, sz.x + 0.02)
			cs.shape = csh
		else:
			var bs := BoxShape3D.new()
			bs.size = sz
			cs.shape = bs
		rb.add_child(cs)

		add_child(rb)
		rb.position = l_pos
		parts[p_name] = rb
		hp[p_name] = p_hp
		severed[p_name] = false
		stumps[p_name] = []
		return rb

	func _joint(child_name: String, parent_rb: RigidBody3D, child_rb: RigidBody3D, l_pos: Vector3, swing_deg: float) -> void:
		var j := ConeTwistJoint3D.new()
		add_child(j)
		j.position = l_pos
		j.node_a = parent_rb.get_path()
		j.node_b = child_rb.get_path()
		j.swing_span = deg_to_rad(swing_deg)
		j.twist_span = deg_to_rad(25.0)
		j.softness = 0.65
		joints[child_name] = j

		var w_pos := j.global_position
		var p_stump := _make_stump(true)
		parent_rb.add_child(p_stump)
		p_stump.global_position = w_pos
		stumps[child_name].append(p_stump)
		anchors[child_name] = p_stump

		var c_stump := _make_stump(false)
		child_rb.add_child(c_stump)
		c_stump.global_position = w_pos
		stumps[child_name].append(c_stump)

	func _make_stump(with_bone: bool) -> Node3D:
		var h := Node3D.new()
		h.visible = false

		var meat := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.068
		sm.height = 0.088
		sm.radial_segments = 8
		sm.rings = 6
		sm.material = mat_flesh
		meat.mesh = sm
		h.add_child(meat)

		if with_bone:
			var bone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.021
			cm.bottom_radius = 0.025
			cm.height = 0.085
			cm.radial_segments = 8
			cm.material = mat_bone
			bone.mesh = cm
			bone.position = Vector3(0, 0.03, 0)
			h.add_child(bone)
		return h

	func _physics_process(delta: float) -> void:
		if not is_alive or not is_instance_valid(target_player):
			return

		var chest: RigidBody3D = parts.get("Chest")
		var pelvis: RigidBody3D = parts.get("Pelvis")
		var head: RigidBody3D = parts.get("Head")
		if not is_instance_valid(chest) or not is_instance_valid(pelvis):
			is_alive = false
			return

		# Check intact legs
		var left_ok := not severed.get("ThighL", false) and not severed.get("ShinL", false)
		var right_ok := not severed.get("ThighR", false) and not severed.get("ShinR", false)
		legs_intact = (1 if left_ok else 0) + (1 if right_ok else 0)

		if legs_intact == 0:
			is_alive = false
			return

		# Upright posture spring (lower if limping on 1 leg)
		var desired_chest_y := 1.32 if legs_intact == 2 else 0.88
		var diff_y := desired_chest_y - chest.global_position.y
		chest.apply_central_force(Vector3(0, clampf(diff_y * 340.0, -80.0, 320.0), 0))
		if is_instance_valid(head) and not severed.get("Head", false):
			head.apply_central_force(Vector3(0, 48.0, 0))

		# Face & chase player
		var to_plr := target_player.global_position - chest.global_position
		to_plr.y = 0.0
		var dist := to_plr.length()
		if dist > 0.05:
			var dir := to_plr / dist
			var fwd := -chest.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			var turn := fwd.cross(dir).y
			chest.apply_torque(Vector3(0, turn * 48.0, 0))
			pelvis.apply_torque(Vector3(0, turn * 32.0, 0))

			# Keep chest upright against pitch/roll tilt
			var up_err := chest.global_transform.basis.y.cross(Vector3.UP)
			chest.apply_torque(up_err * 65.0)

			var spd := move_speed if legs_intact == 2 else move_speed * 0.48
			if dist > 1.25:
				chest.apply_central_force(dir * spd * 34.0)
				pelvis.apply_central_force(dir * spd * 24.0)

				# Leg stride animation
				walk_phase += delta * spd * 4.2
				var shin_l: RigidBody3D = parts.get("ShinL")
				var shin_r: RigidBody3D = parts.get("ShinR")
				if left_ok and is_instance_valid(shin_l):
					shin_l.apply_central_force(dir * sin(walk_phase) * 26.0)
				if right_ok and is_instance_valid(shin_r):
					shin_r.apply_central_force(dir * (-sin(walk_phase)) * 26.0)

				# Zombie arms raised forward
				var arm_l: RigidBody3D = parts.get("ForearmL")
				var arm_r: RigidBody3D = parts.get("ForearmR")
				if not severed.get("ForearmL", false) and is_instance_valid(arm_l):
					arm_l.apply_central_force(dir * 12.0 + Vector3.UP * 8.0)
				if not severed.get("ForearmR", false) and is_instance_valid(arm_r):
					arm_r.apply_central_force(dir * 12.0 + Vector3.UP * 8.0)

		# Melee attack when close
		attack_cd = maxf(0.0, attack_cd - delta)
		if dist <= 1.45 and attack_cd <= 0.0:
			attack_cd = 1.15
			var lunge := (target_player.global_position - chest.global_position).normalized()
			var arm_r: RigidBody3D = parts.get("ForearmR")
			if is_instance_valid(arm_r):
				arm_r.apply_central_impulse(lunge * 7.5)
			if target_player.has_method("take_damage"):
				target_player.take_damage(12.0)

	func take_bullet_hit(p_name: String, hit_pos: Vector3, dir: Vector3, dmg: float, impulse: float) -> bool:
		var rb: RigidBody3D = parts.get(p_name)
		if not is_instance_valid(rb):
			return false

		rb.apply_impulse(dir * impulse, hit_pos - rb.global_position)
		if blood:
			blood.bullet_impact(hit_pos, dir, clampf(dmg / 32.0, 0.75, 1.8))
			blood.attach_wound(rb, hit_pos)
		if sfx:
			sfx.play_sound(sfx.wav_flesh, -5.0, 0.12)

		if not hp.has(p_name):
			return false

		hp[p_name] -= dmg
		if hp[p_name] <= 0.0:
			if p_name == "Chest" or p_name == "Pelvis":
				is_alive = false
				# High-caliber torso kill can still rip off an arm or head!
				if dmg >= 35.0 and randf() < 0.45:
					var extra := ["Head", "UpperArmL", "UpperArmR"][randi() % 3]
					if not severed.get(extra, false):
						sever_part(extra, dir, impulse)
						return true
				return true
			elif not severed.get(p_name, false):
				sever_part(p_name, dir, impulse)
				return true
		return false

	func sever_part(p_name: String, dir: Vector3, force: float) -> void:
		if severed.get(p_name, false):
			return
		severed[p_name] = true
		if p_name == "Head":
			is_alive = false

		var rb: RigidBody3D = parts.get(p_name)
		var j: Joint3D = joints.get(p_name)
		var bleed_pos := rb.global_position if is_instance_valid(rb) else global_position

		if is_instance_valid(j):
			bleed_pos = j.global_position
			j.queue_free()
			joints.erase(p_name)

		for s in stumps.get(p_name, []):
			if is_instance_valid(s):
				s.visible = true

		var is_head := (p_name == "Head")
		if blood:
			blood.dismember_explosion(bleed_pos, dir, is_head)
			var anc: Node3D = anchors.get(p_name)
			if is_instance_valid(anc):
				blood.arterial_fountain(anc, 3.6)
		if sfx:
			sfx.play_sound(sfx.wav_gore, -2.0, 0.1)

		if is_instance_valid(rb):
			if is_head and force > 13.0:
				rb.visible = false
				rb.collision_layer = 0
				rb.freeze = true
			else:
				var launch := (dir + Vector3(randf_range(-0.35, 0.35), randf_range(0.4, 0.8), randf_range(-0.35, 0.35))).normalized() * maxf(force * 0.75, 7.0)
				rb.apply_central_impulse(launch)
				rb.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))

		dismembered.emit(is_head)

	func apply_explosion(center: Vector3, radius: float, max_dmg: float) -> void:
		var chest: RigidBody3D = parts.get("Chest")
		if not is_instance_valid(chest):
			return
		var diff := chest.global_position - center
		var dist := diff.length()
		if dist > radius:
			return
		var falloff := 1.0 - (dist / radius)
		var dir := (diff.normalized() + Vector3.UP * 0.45).normalized()

		for p_name in parts.keys():
			var rb: RigidBody3D = parts[p_name]
			if is_instance_valid(rb):
				rb.apply_central_impulse(dir * (24.0 * falloff))
				if hp.has(p_name):
					hp[p_name] -= max_dmg * falloff
					if hp[p_name] <= 0.0 and p_name != "Chest" and p_name != "Pelvis" and not severed.get(p_name, false):
						sever_part(p_name, dir, 22.0 * falloff)
		if falloff > 0.35:
			is_alive = false


# ==============================================================================
# 4. EXPLOSIVE FUEL BARREL
# ==============================================================================
class ExplosiveBarrel extends RigidBody3D:
	var blood: BloodSystem
	var sfx: SoundFX
	var arena: Node3D
	var hp: float = 42.0
	var exploded: bool = false

	func setup(bm: BloodSystem, sound: SoundFX, main_node: Node3D, pos: Vector3) -> void:
		blood = bm
		sfx = sound
		arena = main_node
		mass = 18.0
		collision_layer = 2
		collision_mask = 1 | 2
		set_meta("barrel_root", self)

		var red_mat := StandardMaterial3D.new()
		red_mat.albedo_color = Color(0.76, 0.08, 0.06)
		red_mat.metallic = 0.45
		red_mat.roughness = 0.38

		var stripe_mat := StandardMaterial3D.new()
		stripe_mat.albedo_color = Color(0.95, 0.78, 0.12)
		stripe_mat.roughness = 0.4

		var body_m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.34
		cyl.bottom_radius = 0.34
		cyl.height = 1.05
		cyl.radial_segments = 14
		cyl.material = red_mat
		body_m.mesh = cyl
		add_child(body_m)

		var stripe_m := MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = 0.346
		scyl.bottom_radius = 0.346
		scyl.height = 0.16
		scyl.radial_segments = 14
		scyl.material = stripe_mat
		stripe_m.mesh = scyl
		add_child(stripe_m)

		var cs := CollisionShape3D.new()
		var csh := CylinderShape3D.new()
		csh.radius = 0.34
		csh.height = 1.05
		cs.shape = csh
		add_child(cs)

		global_position = pos

	func take_bullet_hit(hit_pos: Vector3, dir: Vector3, dmg: float, imp: float) -> void:
		if exploded:
			return
		apply_impulse(dir * imp * 0.6, hit_pos - global_position)
		hp -= dmg
		if hp <= 0.0:
			explode()

	func explode() -> void:
		if exploded:
			return
		exploded = true
		var pos := global_position

		if sfx:
			sfx.play_sound(sfx.wav_boom, 1.0, 0.08)
		if blood:
			blood.spawn_scorch(pos, 1.8)

		# Fireball particles
		var fire := CPUParticles3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.18
		sm.height = 0.36
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.55, 0.1)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.4, 0.05)
		fmat.emission_energy_multiplier = 4.5
		sm.material = fmat
		fire.mesh = sm
		fire.amount = 42
		fire.lifetime = 0.55
		fire.one_shot = true
		fire.explosiveness = 0.95
		fire.direction = Vector3.UP
		fire.spread = 180.0
		fire.initial_velocity_min = 3.5
		fire.initial_velocity_max = 10.0
		fire.scale_amount_min = 0.8
		fire.scale_amount_max = 2.2
		arena.add_child(fire)
		fire.global_position = pos + Vector3.UP * 0.3
		fire.emitting = true
		fire.finished.connect(fire.queue_free)

		if arena and arena.has_method("detonate_at"):
			arena.detonate_at(pos, 5.8, 130.0)

		queue_free()


# ==============================================================================
# 5. FIRST PERSON PLAYER (GLOCK-17, AK-74M, KICK & TOUCH CONTROLS)
# ==============================================================================
class FirstPersonPlayer extends CharacterBody3D:
	signal weapon_updated(w_name: String, ammo: int, max_ammo: int)
	signal hp_updated(hp: float)
	signal hit_event(is_dismember: bool)
	signal player_died

	const SPEED := 6.0
	const GRAV := 18.0
	const SENS := 0.0044

	var cam: Camera3D
	var w_holder: Node3D
	var glock_grp: Node3D
	var glock_slide: MeshInstance3D
	var rifle_grp: Node3D
	var rifle_bolt: MeshInstance3D
	var flash_light: OmniLight3D
	var flash_mesh: MeshInstance3D

	var blood: BloodSystem
	var sfx: SoundFX
	var ui: GameUI

	var hp: float = 100.0
	var regen_delay: float = 0.0

	var move_idx: int = -1
	var move_start: Vector2 = Vector2.ZERO
	var move_vec: Vector2 = Vector2.ZERO
	var look_idx: int = -1
	var firing: bool = false
	var trigger_ready: bool = true

	var w_idx: int = 0
	var cd: float = 0.0
	var reloading: bool = false
	var reload_t: float = 0.0

	var weapons := [
		{
			"name": "GLOCK-17",
			"dmg": 26.0,
			"imp": 10.5,
			"rate": 0.16,
			"auto": false,
			"mag": 17,
			"ammo": 17,
			"reload": 1.05,
			"pitch": 0.03,
			"kick": 0.055,
			"spread": 0.007
		},
		{
			"name": "АВТОМАТ AK-74M",
			"dmg": 40.0,
			"imp": 17.5,
			"rate": 0.095,
			"auto": true,
			"mag": 30,
			"ammo": 30,
			"reload": 1.5,
			"pitch": 0.025,
			"kick": 0.075,
			"spread": 0.017
		}
	]

	var shell_mesh: CylinderMesh
	var shake: float = 0.0
	var cam_base := Vector3(0.0, 1.65, 0.0)

	func setup(bm: BloodSystem, sound: SoundFX, hud_node: GameUI) -> void:
		blood = bm
		sfx = sound
		ui = hud_node

		collision_layer = 4
		collision_mask = 1

		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.38
		cap.height = 1.75
		cs.shape = cap
		cs.position = Vector3(0, 0.875, 0)
		add_child(cs)

		cam = Camera3D.new()
		cam.fov = 75.0
		cam.position = cam_base
		add_child(cam)
		cam.current = true
		cam.make_current()

		w_holder = Node3D.new()
		w_holder.position = Vector3(0.24, -0.21, -0.38)
		cam.add_child(w_holder)

		_build_viewmodels()
		select_weapon(0)

	func _build_viewmodels() -> void:
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color(0.11, 0.12, 0.14)
		metal.metallic = 0.78
		metal.roughness = 0.28

		var poly := StandardMaterial3D.new()
		poly.albedo_color = Color(0.07, 0.07, 0.08)
		poly.roughness = 0.65

		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.38, 0.16, 0.07)
		wood.roughness = 0.55

		var brass := StandardMaterial3D.new()
		brass.albedo_color = Color(0.9, 0.74, 0.24)
		brass.metallic = 0.85
		brass.roughness = 0.25

		shell_mesh = CylinderMesh.new()
		shell_mesh.top_radius = 0.006
		shell_mesh.bottom_radius = 0.006
		shell_mesh.height = 0.026
		shell_mesh.radial_segments = 6
		shell_mesh.material = brass

		# GLOCK-17
		glock_grp = Node3D.new()
		w_holder.add_child(glock_grp)

		var gf := MeshInstance3D.new()
		var gfb := BoxMesh.new()
		gfb.size = Vector3(0.036, 0.032, 0.19)
		gfb.material = poly
		gf.mesh = gfb
		glock_grp.add_child(gf)

		var gg := MeshInstance3D.new()
		var ggb := BoxMesh.new()
		ggb.size = Vector3(0.034, 0.11, 0.048)
		ggb.material = poly
		gg.mesh = ggb
		gg.position = Vector3(0, -0.055, 0.058)
		gg.rotation_degrees = Vector3(14, 0, 0)
		glock_grp.add_child(gg)

		glock_slide = MeshInstance3D.new()
		var gsb := BoxMesh.new()
		gsb.size = Vector3(0.038, 0.034, 0.195)
		gsb.material = metal
		glock_slide.mesh = gsb
		glock_slide.position = Vector3(0, 0.026, 0.0)
		glock_grp.add_child(glock_slide)

		# AK-74M
		rifle_grp = Node3D.new()
		w_holder.add_child(rifle_grp)

		var rr := MeshInstance3D.new()
		var rrb := BoxMesh.new()
		rrb.size = Vector3(0.044, 0.068, 0.28)
		rrb.material = metal
		rr.mesh = rrb
		rifle_grp.add_child(rr)

		var rh := MeshInstance3D.new()
		var rhb := BoxMesh.new()
		rhb.size = Vector3(0.042, 0.056, 0.22)
		rhb.material = wood
		rh.mesh = rhb
		rh.position = Vector3(0, 0.004, -0.24)
		rifle_grp.add_child(rh)

		var rb := MeshInstance3D.new()
		var rbc := CylinderMesh.new()
		rbc.top_radius = 0.011
		rbc.bottom_radius = 0.012
		rbc.height = 0.26
		rbc.radial_segments = 8
		rbc.material = metal
		rb.mesh = rbc
		rb.rotation_degrees = Vector3(90, 0, 0)
		rb.position = Vector3(0, 0.012, -0.44)
		rifle_grp.add_child(rb)

		var rmag := MeshInstance3D.new()
		var rmb := BoxMesh.new()
		rmb.size = Vector3(0.034, 0.18, 0.065)
		rmb.material = poly
		rmag.mesh = rmb
		rmag.position = Vector3(0, -0.105, -0.05)
		rmag.rotation_degrees = Vector3(-18, 0, 0)
		rifle_grp.add_child(rmag)

		rifle_bolt = MeshInstance3D.new()
		var rblt := BoxMesh.new()
		rblt.size = Vector3(0.052, 0.018, 0.09)
		rblt.material = metal
		rifle_bolt.mesh = rblt
		rifle_bolt.position = Vector3(0.012, 0.015, -0.02)
		rifle_grp.add_child(rifle_bolt)

		# Muzzle flash
		flash_light = OmniLight3D.new()
		flash_light.light_color = Color(1.0, 0.72, 0.28)
		flash_light.light_energy = 0.0
		flash_light.omni_range = 6.0
		w_holder.add_child(flash_light)

		flash_mesh = MeshInstance3D.new()
		var fs := SphereMesh.new()
		fs.radius = 0.065
		fs.height = 0.13
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(1.0, 0.85, 0.35)
		fm.emission_enabled = true
		fm.emission = Color(1.0, 0.65, 0.15)
		fm.emission_energy_multiplier = 4.5
		fs.material = fm
		flash_mesh.mesh = fs
		flash_mesh.visible = false
		w_holder.add_child(flash_mesh)

	func select_weapon(idx: int) -> void:
		w_idx = idx % weapons.size()
		reloading = false
		reload_t = 0.0
		glock_grp.visible = (w_idx == 0)
		rifle_grp.visible = (w_idx == 1)
		flash_mesh.position = Vector3(0, 0.03, -0.14 if w_idx == 0 else -0.60)
		var w: Dictionary = weapons[w_idx]
		weapon_updated.emit(w["name"], w["ammo"], w["mag"])

	func cycle_weapon() -> void:
		select_weapon(w_idx + 1)
		if sfx:
			sfx.play_sound(sfx.wav_reload, -6.0, 0.05)

	func start_reload() -> void:
		var w: Dictionary = weapons[w_idx]
		if reloading or w["ammo"] == w["mag"]:
			return
		reloading = true
		reload_t = w["reload"]
		if sfx:
			sfx.play_sound(sfx.wav_reload, -3.0, 0.05)

	func set_firing(active: bool) -> void:
		firing = active
		if not active:
			trigger_ready = true

	func do_kick() -> void:
		if sfx:
			sfx.play_sound(sfx.wav_kick, -2.0, 0.1)
		add_camera_shake(0.035)
		var origin := cam.global_position
		var fwd := -cam.global_transform.basis.z
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * 2.8)
		q.collision_mask = 2
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var col: Object = hit["collider"]
			if col is RigidBody3D:
				col.apply_central_impulse((fwd + Vector3.UP * 0.35).normalized() * 28.0)
				if col.has_meta("enemy_root"):
					var en: GoreEnemy = col.get_meta("enemy_root")
					var pn: String = col.get_meta("part_name")
					if is_instance_valid(en):
						en.take_bullet_hit(pn, hit["position"], fwd, 32.0, 26.0)
						hit_event.emit(false)

	func take_damage(amount: float) -> void:
		if hp <= 0.0:
			return
		hp = maxf(0.0, hp - amount)
		regen_delay = 4.0
		hp_updated.emit(hp)
		add_camera_shake(0.04)
		if ui:
			ui.flash_damage()
		if hp <= 0.0:
			player_died.emit()

	func respawn(pos: Vector3) -> void:
		global_position = pos
		hp = 100.0
		hp_updated.emit(hp)
		for w in weapons:
			w["ammo"] = w["mag"]
		select_weapon(w_idx)

	func add_camera_shake(val: float) -> void:
		shake = maxf(shake, val)

	func _unhandled_input(event: InputEvent) -> void:
		var vp_w := get_viewport().get_visible_rect().size.x
		if event is InputEventScreenTouch:
			if event.pressed:
				if event.position.x < vp_w * 0.42 and move_idx == -1:
					move_idx = event.index
					move_start = event.position
					move_vec = Vector2.ZERO
					if ui:
						ui.set_joystick(true, move_start, move_start)
				elif event.position.x >= vp_w * 0.42 and look_idx == -1:
					look_idx = event.index
			else:
				if event.index == move_idx:
					move_idx = -1
					move_vec = Vector2.ZERO
					if ui:
						ui.set_joystick(false, Vector2.ZERO, Vector2.ZERO)
				elif event.index == look_idx:
					look_idx = -1
		elif event is InputEventScreenDrag:
			if event.index == move_idx:
				var d := event.position - move_start
				var max_r := 68.0
				if d.length() > max_r:
					d = d.normalized() * max_r
				move_vec = d / max_r
				if ui:
					ui.set_joystick(true, move_start, move_start + d)
			elif event.index == look_idx or (look_idx == -1 and event.position.x >= vp_w * 0.42):
				rotate_y(-event.relative.x * SENS)
				cam.rotate_x(-event.relative.y * SENS)
				cam.rotation.x = clampf(cam.rotation.x, -1.35, 1.35)

	func _physics_process(delta: float) -> void:
		if not is_on_floor():
			velocity.y -= GRAV * delta

		if hp > 0.0 and hp < 100.0:
			regen_delay -= delta
			if regen_delay <= 0.0:
				hp = minf(100.0, hp + delta * 12.0)
				hp_updated.emit(hp)

		var fwd := -global_transform.basis.z
		var right := global_transform.basis.x
		var wish := right * move_vec.x + fwd * (-move_vec.y)
		if wish.length() > 1.0:
			wish = wish.normalized()

		velocity.x = wish.x * SPEED
		velocity.z = wish.z * SPEED
		move_and_slide()

		w_holder.position = w_holder.position.lerp(Vector3(0.24, -0.21, -0.38), delta * 16.0)
		w_holder.rotation.x = lerpf(w_holder.rotation.x, -0.45 if reloading else 0.0, delta * 14.0)
		glock_slide.position.z = lerpf(glock_slide.position.z, 0.0, delta * 24.0)
		rifle_bolt.position.z = lerpf(rifle_bolt.position.z, -0.02, delta * 24.0)

		if flash_light.light_energy > 0.0:
			flash_light.light_energy = maxf(0.0, flash_light.light_energy - delta * 45.0)
			if flash_light.light_energy <= 0.1:
				flash_mesh.visible = false

		if shake > 0.0:
			cam.position = cam_base + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake
			shake = maxf(0.0, shake - delta * 0.26)
		else:
			cam.position = cam_base

		if reloading:
			reload_t -= delta
			if reload_t <= 0.0:
				reloading = false
				var w: Dictionary = weapons[w_idx]
				w["ammo"] = w["mag"]
				weapon_updated.emit(w["name"], w["ammo"], w["mag"])
			return

		cd = maxf(0.0, cd - delta)
		if firing and cd <= 0.0 and hp > 0.0:
			var w: Dictionary = weapons[w_idx]
			if not w["auto"] and not trigger_ready:
				return
			if w["ammo"] <= 0:
				start_reload()
				return
			_shoot()

	func _shoot() -> void:
		var w: Dictionary = weapons[w_idx]
		w["ammo"] -= 1
		cd = w["rate"]
		trigger_ready = false
		weapon_updated.emit(w["name"], w["ammo"], w["mag"])

		if sfx:
			sfx.play_sound(sfx.wav_glock if w_idx == 0 else sfx.wav_rifle, -2.5, 0.07)

		w_holder.position.z += w["kick"]
		w_holder.rotation.x += w["pitch"] * 2.2
		cam.rotate_x(w["pitch"])
		cam.rotation.x = clampf(cam.rotation.x, -1.35, 1.35)
		add_camera_shake(0.015 if w_idx == 0 else 0.024)

		flash_light.light_energy = 3.5
		flash_mesh.visible = true
		flash_mesh.rotation.z = randf() * TAU

		if w_idx == 0:
			glock_slide.position.z = 0.055
		else:
			rifle_bolt.position.z = 0.055

		_eject_brass()

		var sp: float = w["spread"]
		var origin := cam.global_position
		var dir := (-cam.global_transform.basis.z + Vector3(
			randf_range(-sp, sp), randf_range(-sp, sp), randf_range(-sp, sp)
		)).normalized()

		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 65.0)
		q.collision_mask = 1 | 2
		var hit := space.intersect_ray(q)

		if not hit.is_empty():
			var col: Object = hit["collider"]
			var h_pos: Vector3 = hit["position"]
			if col is RigidBody3D:
				if col.has_meta("enemy_root"):
					var en: GoreEnemy = col.get_meta("enemy_root")
					var pn: String = col.get_meta("part_name")
					if is_instance_valid(en):
						var sev := en.take_bullet_hit(pn, h_pos, dir, w["dmg"], w["imp"])
						hit_event.emit(sev)
				elif col.has_meta("barrel_root"):
					var br: ExplosiveBarrel = col.get_meta("barrel_root")
					if is_instance_valid(br):
						br.take_bullet_hit(h_pos, dir, w["dmg"], w["imp"])
						hit_event.emit(false)

	func _eject_brass() -> void:
		if not is_instance_valid(blood):
			return
		var sh := RigidBody3D.new()
		sh.collision_layer = 8
		sh.collision_mask = 1
		sh.mass = 0.04

		var m := MeshInstance3D.new()
		m.mesh = shell_mesh
		sh.add_child(m)

		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(0.012, 0.026, 0.012)
		c.shape = s
		sh.add_child(c)

		blood.add_child(sh)
		sh.global_position = w_holder.global_position + cam.global_transform.basis.x * 0.05
		var ej := (cam.global_transform.basis.x * 1.4 + Vector3.UP * 1.2 - cam.global_transform.basis.z * 0.2).normalized()
		sh.apply_central_impulse(ej * randf_range(1.6, 2.5))
		sh.angular_velocity = Vector3(randf_range(-25, 25), randf_range(-25, 25), randf_range(-25, 25))
		get_tree().create_timer(2.8).timeout.connect(func():
			if is_instance_valid(sh):
				sh.queue_free()
		)


# ==============================================================================
# 6. MOBILE TOUCH HUD & FEEDBACK
# ==============================================================================
class GameUI extends CanvasLayer:
	signal fire_pressed(active: bool)
	signal switch_pressed
	signal reload_pressed
	signal kick_pressed
	signal spawn_enemy_pressed
	signal spawn_barrel_pressed
	signal next_wave_pressed
	signal clear_pressed

	var root: Control
	var joy_outer: Panel
	var joy_knob: Panel
	var hit_x: Label
	var dmg_flash: ColorRect
	var death_lbl: Label
	var w_lbl: Label
	var hp_lbl: Label
	var stat_lbl: Label

	var wave_num: int = 1
	var dism_count: int = 0

	func _ready() -> void:
		root = Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root)

		# Damage red vignette flash
		dmg_flash = ColorRect.new()
		dmg_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		dmg_flash.color = Color(0.85, 0.02, 0.02, 0.0)
		dmg_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(dmg_flash)

		# Crosshair
		var center := Control.new()
		center.set_anchors_preset(Control.PRESET_CENTER)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(center)

		var offs := [Vector2(-14, -1.5), Vector2(6, -1.5), Vector2(-1.5, -14), Vector2(-1.5, 6)]
		var szs := [Vector2(8, 3), Vector2(8, 3), Vector2(3, 8), Vector2(3, 8)]
		for i in range(4):
			var l := ColorRect.new()
			l.color = Color(1, 1, 1, 0.88)
			l.position = offs[i]
			l.size = szs[i]
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			center.add_child(l)

		hit_x = Label.new()
		hit_x.text = "X"
		hit_x.add_theme_font_size_override("font_size", 30)
		hit_x.add_theme_color_override("font_color", Color(1.0, 0.1, 0.1))
		hit_x.modulate.a = 0.0
		hit_x.position = Vector2(-11, -21)
		hit_x.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(hit_x)

		death_lbl = Label.new()
		death_lbl.text = "ТЕБЯ РАЗОРВАЛИ\nВОЗРОЖДЕНИЕ..."
		death_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		death_lbl.add_theme_font_size_override("font_size", 36)
		death_lbl.add_theme_color_override("font_color", Color(1.0, 0.12, 0.12))
		death_lbl.position = Vector2(-160, -80)
		death_lbl.visible = false
		death_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(death_lbl)

		# Left Joystick
		joy_outer = Panel.new()
		joy_outer.size = Vector2(130, 130)
		joy_outer.position = Vector2(50, 510)
		joy_outer.modulate = Color(1, 1, 1, 0.3)
		joy_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(joy_outer)

		joy_knob = Panel.new()
		joy_knob.size = Vector2(54, 54)
		joy_knob.position = Vector2(38, 38)
		joy_knob.modulate = Color(0.95, 0.15, 0.15, 0.85)
		joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
		joy_outer.add_child(joy_knob)

		# Top-Left Stats
		var info := VBoxContainer.new()
		info.position = Vector2(22, 16)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(info)

		w_lbl = Label.new()
		w_lbl.text = "GLOCK-17  |  17 / 17"
		w_lbl.add_theme_font_size_override("font_size", 24)
		info.add_child(w_lbl)

		hp_lbl = Label.new()
		hp_lbl.text = "ЗДОРОВЬЕ: 100"
		hp_lbl.add_theme_font_size_override("font_size", 20)
		hp_lbl.add_theme_color_override("font_color", Color(0.35, 0.95, 0.45))
		info.add_child(hp_lbl)

		stat_lbl = Label.new()
		stat_lbl.text = "ВОЛНА: 1  |  ОТОРВАНО КОНЕЧНОСТЕЙ: 0"
		stat_lbl.add_theme_font_size_override("font_size", 17)
		stat_lbl.add_theme_color_override("font_color", Color(0.95, 0.22, 0.22))
		info.add_child(stat_lbl)

		# Top-Right Arena Controls
		var top_r := HBoxContainer.new()
		top_r.anchor_left = 1.0
		top_r.anchor_right = 1.0
		top_r.offset_left = -520
		top_r.offset_right = -18
		top_r.offset_top = 16
		top_r.offset_bottom = 68
		top_r.add_theme_constant_override("separation", 8)
		root.add_child(top_r)

		var b_en := _btn("+ ВРАГ", Vector2(115, 50), Color(0.35, 0.10, 0.10))
		b_en.pressed.connect(func(): spawn_enemy_pressed.emit())
		top_r.add_child(b_en)

		var b_bar := _btn("+ БОЧКА", Vector2(115, 50), Color(0.55, 0.22, 0.05))
		b_bar.pressed.connect(func(): spawn_barrel_pressed.emit())
		top_r.add_child(b_bar)

		var b_wv := _btn("+ ВОЛНА", Vector2(115, 50), Color(0.22, 0.22, 0.28))
		b_wv.pressed.connect(func(): next_wave_pressed.emit())
		top_r.add_child(b_wv)

		var b_cl := _btn("ОЧИСТИТЬ", Vector2(120, 50), Color(0.15, 0.15, 0.18))
		b_cl.pressed.connect(func(): clear_pressed.emit())
		top_r.add_child(b_cl)

		# Bottom-Right Action Controls
		var b_fire := _btn("ОГОНЬ", Vector2(165, 165), Color(0.78, 0.06, 0.06))
		b_fire.anchor_left = 1.0
		b_fire.anchor_right = 1.0
		b_fire.anchor_top = 1.0
		b_fire.anchor_bottom = 1.0
		b_fire.offset_left = -200
		b_fire.offset_right = -35
		b_fire.offset_top = -200
		b_fire.offset_bottom = -35
		b_fire.add_theme_font_size_override("font_size", 26)
		b_fire.button_down.connect(func(): fire_pressed.emit(true))
		b_fire.button_up.connect(func(): fire_pressed.emit(false))
		root.add_child(b_fire)

		var b_sw := _btn("СМЕНА\nОРУЖИЯ", Vector2(125, 76), Color(0.20, 0.22, 0.28))
		b_sw.anchor_left = 1.0
		b_sw.anchor_right = 1.0
		b_sw.anchor_top = 1.0
		b_sw.anchor_bottom = 1.0
		b_sw.offset_left = -342
		b_sw.offset_right = -217
		b_sw.offset_top = -111
		b_sw.offset_bottom = -35
		b_sw.pressed.connect(func(): switch_pressed.emit())
		root.add_child(b_sw)

		var b_rel := _btn("ПЕРЕЗАРЯДКА", Vector2(125, 68), Color(0.18, 0.18, 0.22))
		b_rel.anchor_left = 1.0
		b_rel.anchor_right = 1.0
		b_rel.anchor_top = 1.0
		b_rel.anchor_bottom = 1.0
		b_rel.offset_left = -342
		b_rel.offset_right = -217
		b_rel.offset_top = -195
		b_rel.offset_bottom = -127
		b_rel.pressed.connect(func(): reload_pressed.emit())
		root.add_child(b_rel)

		var b_kick := _btn("ПИНОК", Vector2(115, 76), Color(0.28, 0.20, 0.14))
		b_kick.anchor_left = 1.0
		b_kick.anchor_right = 1.0
		b_kick.anchor_top = 1.0
		b_kick.anchor_bottom = 1.0
		b_kick.offset_left = -472
		b_kick.offset_right = -357
		b_kick.offset_top = -111
		b_kick.offset_bottom = -35
		b_kick.pressed.connect(func(): kick_pressed.emit())
		root.add_child(b_kick)

	func _btn(txt: String, sz: Vector2, col: Color) -> Button:
		var b := Button.new()
		b.text = txt
		b.custom_minimum_size = sz
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)

		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.corner_radius_top_left = 14
		sb.corner_radius_top_right = 14
		sb.corner_radius_bottom_left = 14
		sb.corner_radius_bottom_right = 14
		sb.border_width_left = 2
		sb.border_width_top = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 2
		sb.border_color = Color(1, 1, 1, 0.24)
		b.add_theme_stylebox_override("normal", sb)

		var sbp := sb.duplicate()
		sbp.bg_color = col.lightened(0.25)
		b.add_theme_stylebox_override("pressed", sbp)
		b.add_theme_stylebox_override("hover", sb)
		return b

	func set_joystick(active: bool, orig: Vector2, curr: Vector2) -> void:
		if active:
			joy_outer.position = orig - joy_outer.size * 0.5
			joy_outer.modulate = Color(1, 1, 1, 0.65)
			joy_knob.position = (joy_outer.size - joy_knob.size) * 0.5 + (curr - orig)
		else:
			joy_outer.modulate = Color(1, 1, 1, 0.25)
			joy_knob.position = (joy_outer.size - joy_knob.size) * 0.5

	func set_weapon_info(w_name: String, ammo: int, max_a: int) -> void:
		w_lbl.text = "%s  |  %d / %d" % [w_name, ammo, max_a]

	func set_hp(val: float) -> void:
		hp_lbl.text = "ЗДОРОВЬЕ: %d" % int(ceilf(val))
		hp_lbl.add_theme_color_override("font_color", Color(0.95, 0.2, 0.2) if val < 35.0 else Color(0.35, 0.95, 0.45))

	func set_wave(w: int) -> void:
		wave_num = w
		stat_lbl.text = "ВОЛНА: %d  |  ОТОРВАНО КОНЕЧНОСТЕЙ: %d" % [wave_num, dism_count]

	func flash_hitmarker(is_dism: bool) -> void:
		hit_x.add_theme_color_override("font_color", Color(1.0, 0.05, 0.05) if is_dism else Color(1.0, 0.85, 0.2))
		hit_x.modulate.a = 1.0
		var tw := create_tween()
		tw.tween_property(hit_x, "modulate:a", 0.0, 0.22)
		if is_dism:
			dism_count += 1
			stat_lbl.text = "ВОЛНА: %d  |  ОТОРВАНО КОНЕЧНОСТЕЙ: %d" % [wave_num, dism_count]

	func flash_damage() -> void:
		dmg_flash.color.a = 0.42
		var tw := create_tween()
		tw.tween_property(dmg_flash, "color:a", 0.0, 0.35)

	func show_death_banner() -> void:
		death_lbl.visible = true

	func hide_death_banner() -> void:
		death_lbl.visible = false
