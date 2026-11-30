class_name ShadowDog
extends Node3D
## Пёс-тень из мира Глеба. Режимы: на цепи (бросается, если подойти) или бродячий
## (патрулирует улицу, замечает бег и шум, гонится). Отвлекается на брошенную палку,
## телепатический удар оглушает его. Можно использовать и как «хорошую» собаку.

signal bit_player

enum Mode { CHAINED, PATROL, CALM }
enum St { IDLE, ALERT, CHASE, BITE_BACK, STUNNED, DISTRACTED }

var mode := Mode.PATROL
var size := 1.0
var anchor := Vector3.ZERO          # для цепного: где вбит кол
var chain_len := 3.5
var patrol: Array = []              # точки маршрута
var shadow := true                  # тень (тёмная, красные глаза) или обычная собака
var fur := Color("#6A4A2A")
var bite_damage := 22.0
var hold_head := false  # голову двигает сценка (например, лижет руку)
var _yank_cd := 0.0

var state := St.IDLE
var _t := 0.0
var _st_t := 0.0
var _gait := 0.0
var _speed := 0.0
var _route_i := 0
var _lost := 0.0
var _bark_cd := 0.0
var _target := Vector3.ZERO
var _distract: Node3D
var _lying := false
var _lie_k := 0.0

var _body: Node3D
var _head: Node3D
var _jaw: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []      # [верх, низ] x4: FL, FR, BL, BR
var _chain: MeshInstance3D
var _hit_shape: StaticBody3D
var _eye_mat: StandardMaterial3D
var _mats: Array[StandardMaterial3D] = []
var _smoke: GPUParticles3D
var _glow: OmniLight3D


func _ready() -> void:
	add_to_group("dogs")
	_build()
	if mode == Mode.CHAINED:
		_build_chain_post()
	_hit_shape = StaticBody3D.new()
	_hit_shape.collision_layer = 4
	_hit_shape.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.55 * size
	cs.shape = sh
	cs.position = Vector3(0, 0.6 * size, 0)
	_hit_shape.add_child(cs)
	add_child(_hit_shape)
	# Удар телепатией по этому телу передаётся псу (см. projectile.gd).
	_hit_shape.set_meta("hit_target", self)
	_t = randf() * 10.0
	if patrol.size() > 0:
		global_position = patrol[0]


# --- Внешний вид ---------------------------------------------------------------

func _mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if shadow:
		m.albedo_color = Color("#0C0A10")
		m.roughness = 0.95
		m.rim_enabled = true
		m.rim = 0.8
		m.rim_tint = 0.2
		m.emission_enabled = true
		m.emission = Color("#2A0A1A")
		m.emission_energy_multiplier = 0.35
	else:
		m.albedo_color = fur
		m.roughness = 0.9
	_mats.append(m)
	return m


func _cap(parent: Node3D, r: float, h: float, pos: Vector3, rot := Vector3.ZERO, m: Material = null) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	var mi := Build.mesh(parent, c, pos, m)
	mi.rotation = rot
	return mi


func _sph(parent: Node3D, r: float, pos: Vector3, m: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	var mi := Build.mesh(parent, s, pos, m)
	mi.scale = sc
	return mi


func _build() -> void:
	var s := size
	var m := _mat()
	_body = Node3D.new()
	add_child(_body)
	# Туловище, грудь, загривок.
	_cap(_body, 0.2 * s, 0.95 * s, Vector3(0, 0.62 * s, 0.05 * s), Vector3(PI / 2, 0, 0), m)
	_sph(_body, 0.25 * s, Vector3(0, 0.66 * s, -0.3 * s), m, Vector3(1.0, 1.05, 1.1))
	_sph(_body, 0.2 * s, Vector3(0, 0.64 * s, 0.38 * s), m)
	_cap(_body, 0.12 * s, 0.42 * s, Vector3(0, 0.86 * s, -0.46 * s), Vector3(-0.7, 0, 0), m)
	# Голова.
	_head = Node3D.new()
	_head.position = Vector3(0, 1.0 * s, -0.6 * s)
	_body.add_child(_head)
	_sph(_head, 0.15 * s, Vector3.ZERO, m, Vector3(1.0, 0.95, 1.1))
	_cap(_head, 0.075 * s, 0.3 * s, Vector3(0, -0.04 * s, -0.17 * s), Vector3(PI / 2, 0, 0), m)
	_sph(_head, 0.035 * s, Vector3(0, -0.02 * s, -0.31 * s), Build.mat(Color("#050505"), Color.BLACK, 0.0, 0.3))
	for side in [-1.0, 1.0]:
		var ear := CylinderMesh.new()
		ear.top_radius = 0.0
		ear.bottom_radius = 0.055 * s
		ear.height = 0.16 * s
		var e := Build.mesh(_head, ear, Vector3(side * 0.08 * s, 0.15 * s, 0.03 * s), m)
		e.rotation = Vector3(-0.2, 0, -side * 0.25)
	_eye_mat = Build.glow_mat(Color("#FF2A2A") if shadow else Color("#2A1A0A"), 3.0 if shadow else 0.0)
	if not shadow:
		_eye_mat = Build.mat(Color("#1A0E06"), Color.BLACK, 0.0, 0.2)
	for side in [-1.0, 1.0]:
		_sph(_head, 0.026 * s, Vector3(side * 0.065 * s, 0.04 * s, -0.11 * s), _eye_mat)
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.08 * s, -0.05 * s)
	_head.add_child(_jaw)
	_cap(_jaw, 0.05 * s, 0.24 * s, Vector3(0, 0, -0.12 * s), Vector3(PI / 2, 0, 0), m)
	if shadow:
		# Белые клыки.
		var fang := CylinderMesh.new()
		fang.top_radius = 0.0
		fang.bottom_radius = 0.012 * s
		fang.height = 0.05 * s
		var fm := Build.mat(Color("#E8E0D0"))
		for side in [-1.0, 1.0]:
			var f := Build.mesh(_head, fang, Vector3(side * 0.04 * s, -0.09 * s, -0.27 * s), fm)
			f.rotation.x = PI
	# Ноги: передние и задние.
	for p in [Vector3(-0.13, 0.58, -0.32), Vector3(0.13, 0.58, -0.32), Vector3(-0.13, 0.58, 0.36), Vector3(0.13, 0.58, 0.36)]:
		var up := Node3D.new()
		up.position = p * s
		_body.add_child(up)
		_cap(up, 0.065 * s, 0.32 * s, Vector3(0, -0.15 * s, 0), Vector3.ZERO, m)
		var lo := Node3D.new()
		lo.position = Vector3(0, -0.29 * s, 0)
		up.add_child(lo)
		_cap(lo, 0.045 * s, 0.3 * s, Vector3(0, -0.13 * s, 0), Vector3.ZERO, m)
		_sph(lo, 0.055 * s, Vector3(0, -0.27 * s, -0.03 * s), m, Vector3(1.0, 0.6, 1.4))
		_legs.append(up)
		_legs.append(lo)
	# Хвост.
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.72 * s, 0.52 * s)
	_body.add_child(_tail)
	_cap(_tail, 0.045 * s, 0.45 * s, Vector3(0, 0, 0.2 * s), Vector3(PI / 2 - 0.3, 0, 0), m)
	if shadow:
		# Клубящаяся тень вокруг пса.
		var smoke := GPUParticles3D.new()
		smoke.amount = 18
		smoke.lifetime = 1.4
		smoke.local_coords = false
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.25, 0.25, 0.5) * s
		pm.gravity = Vector3(0, 0.5, 0)
		pm.initial_velocity_min = 0.05
		pm.initial_velocity_max = 0.2
		pm.scale_min = 1.0
		pm.scale_max = 2.2
		smoke.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.35, 0.35) * s
		var qm := StandardMaterial3D.new()
		qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qm.albedo_color = Color(0.05, 0.02, 0.06, 0.4)
		q.material = qm
		smoke.draw_pass_1 = q
		smoke.position = Vector3(0, 0.6 * s, 0)
		add_child(smoke)
		_smoke = smoke
		var l := OmniLight3D.new()
		_glow = l
		l.light_color = Color("#FF2A2A")
		l.light_energy = 0.5
		l.omni_range = 1.6 * s
		l.position = Vector3(0, 1.0 * s, -0.75 * s)
		_body.add_child(l)


func _build_chain_post() -> void:
	var post := Build.sbox(get_parent(), Vector3(0.14, 0.9, 0.14), anchor + Vector3(0, 0.45, 0), "wood", Color("#3A2A1A"), true)
	post.name = "ChainPost"
	_chain = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.018 * size
	cm.bottom_radius = 0.018 * size
	cm.height = 1.0
	_chain.mesh = cm
	_chain.material_override = Build.surface("metal", Color("#4A4A50"))
	get_parent().add_child.call_deferred(_chain)


# --- Поведение -----------------------------------------------------------------

## Превратить тень в обычную собаку (после победы над страхом).
func become_real(color: Color, t := 2.0) -> void:
	shadow = false
	var tw := create_tween().set_parallel(true)
	for m in _mats:
		tw.tween_property(m, "albedo_color", color, t)
		tw.tween_property(m, "emission_energy_multiplier", 0.0, t)
		tw.tween_property(m, "rim", 0.1, t)
	tw.tween_property(_eye_mat, "albedo_color", Color("#1A0E06"), t)
	tw.tween_property(_eye_mat, "emission_energy_multiplier", 0.0, t)
	if _glow:
		tw.tween_property(_glow, "light_energy", 0.0, t)
	if _smoke:
		_smoke.emitting = false


## Поза «лёжа»: лапы подогнуты, тело опущено.
func lie_down() -> void:
	mode = Mode.CALM
	_lying = true


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _can_see(p: Player) -> bool:
	var from := global_position + Vector3(0, 0.9 * size, 0)
	var to := p.global_position + Vector3(0, 1.2, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func on_telepathy_hit(_proj: Node) -> void:
	if state == St.STUNNED:
		return
	_set_state(St.STUNNED)
	Sfx.play_at("yelp", global_position, get_parent(), 0.0, 0.1)


func _set_state(s: St) -> void:
	state = s
	_st_t = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	_st_t += delta
	_bark_cd -= delta
	_yank_cd -= delta
	var p := _player()
	var want_speed := 0.0
	var goal := global_position
	if mode == Mode.CALM:
		_animate(delta, 0.0)
		if _lying:
			_lie_k = move_toward(_lie_k, 1.0, delta * 0.8)
			_body.position.y = -0.28 * size * _lie_k
			for i in 4:
				_legs[i * 2].rotation.x = (1.45 if i < 2 else -1.2) * _lie_k
				_legs[i * 2 + 1].rotation.x = (0.3 if i < 2 else -0.3) * _lie_k
		return
	var pp := p.global_position if p else global_position
	var dist := Vector2(pp.x - global_position.x, pp.z - global_position.z).length()
	var active := p != null and p.controls_enabled and p.grace <= 0.0
	var running := p != null and Vector2(p.velocity.x, p.velocity.z).length() > 4.0
	_check_distraction()

	match state:
		St.IDLE:
			if mode == Mode.PATROL and patrol.size() > 0:
				goal = patrol[_route_i]
				want_speed = 1.6
				if Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 0.6:
					_route_i = (_route_i + 1) % patrol.size()
			elif mode == Mode.CHAINED:
				goal = anchor + Vector3(sin(_t * 0.3), 0, cos(_t * 0.23)) * chain_len * 0.4
				want_speed = 0.8
			if active:
				var fwd := -global_basis.z
				var to_p := (pp - global_position).normalized()
				var sees := dist < 10.0 and fwd.dot(to_p) > 0.35 and _can_see(p)
				var hears := dist < (8.0 if running else 3.0)
				var near_chain := mode == Mode.CHAINED and anchor.distance_to(pp) < chain_len + 3.5
				if (mode == Mode.PATROL and (sees or hears)) or near_chain:
					_set_state(St.ALERT)
					_bark()
		St.ALERT:
			goal = global_position
			_face(pp, delta * 6.0)
			if _st_t > 0.5:
				if mode == Mode.CHAINED and anchor.distance_to(pp) > chain_len + 4.5:
					_set_state(St.IDLE)
				else:
					_set_state(St.CHASE)
		St.CHASE:
			goal = pp
			want_speed = 5.4 if mode == Mode.PATROL else 6.5
			if _bark_cd <= 0.0:
				_bark()
			if not active:
				_set_state(St.BITE_BACK)
			elif mode == Mode.PATROL:
				_lost = _lost + delta if not _can_see(p) else 0.0
				if _lost > 1.6 or dist > 16.0 or _st_t > 7.0:
					_set_state(St.IDLE)
			elif anchor.distance_to(pp) > chain_len + 4.5:
				_set_state(St.IDLE)
			if dist < 1.05 * size + 0.2 and active:
				p.take_composure_damage(bite_damage)
				p.velocity += (pp - global_position).normalized() * 9.0 + Vector3(0, 3.0, 0)
				Sfx.play_at("growl", global_position, get_parent(), 0.0, 0.1)
				bit_player.emit()
				_set_state(St.BITE_BACK)
		St.BITE_BACK:
			goal = global_position + (global_position - pp).normalized() * 3.0
			want_speed = 2.5
			if _st_t > 2.0:
				_set_state(St.IDLE)
		St.STUNNED:
			want_speed = 0.0
			if _st_t > 2.8:
				_set_state(St.IDLE)
		St.DISTRACTED:
			if _distract == null or not is_instance_valid(_distract):
				_set_state(St.IDLE)
			else:
				goal = _distract.global_position
				want_speed = 5.0 if _st_t < 2.0 else 0.0
				if _st_t > 4.5:
					_distract = null
					_set_state(St.IDLE)

	# Движение.
	var to := goal - global_position
	to.y = 0.0
	if to.length() < 0.3:
		want_speed = minf(want_speed, to.length() * 3.0)
	_speed = lerpf(_speed, want_speed, clampf(delta * 6.0, 0.0, 1.0))
	if to.length() > 0.05 and _speed > 0.05:
		var step := to.normalized() * _speed * delta
		var np := global_position + step
		if mode == Mode.CHAINED:
			var off := np - anchor
			off.y = 0.0
			if off.length() > chain_len:
				off = off.normalized() * chain_len
				np = anchor + off
				# Цепь натянулась — звякнет, но не чаще раза в 2 секунды.
				if state == St.CHASE and _yank_cd <= 0.0:
					_yank_cd = 2.0
					Sfx.play_at("chain_yank", np, get_parent(), -10.0, 0.15)
		np = _avoid_walls(global_position, np)
		global_position = np
		if state != St.ALERT and state != St.STUNNED:
			_face(global_position + to, delta * 8.0)
	_animate(delta, _speed)
	_update_chain()


func _avoid_walls(from: Vector3, to: Vector3) -> Vector3:
	var a := from + Vector3(0, 0.5 * size, 0)
	var b := to + Vector3(0, 0.5 * size, 0) + (to - from).normalized() * 0.4 * size
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return to
	# Скользим вдоль препятствия.
	var n: Vector3 = hit.normal
	n.y = 0.0
	var mv := to - from
	mv -= n.normalized() * mv.dot(n.normalized())
	return from + mv


func _face(target: Vector3, k: float) -> void:
	var d := target - global_position
	d.y = 0.0
	if d.length() < 0.01:
		return
	var yaw := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(k, 0.0, 1.0))


func _bark() -> void:
	_bark_cd = randf_range(1.2, 2.2)
	Sfx.play_at("bark" if randf() < 0.5 else "bark2", global_position, get_parent(), 0.0 if size < 2.0 else 6.0, 0.12)



func _check_distraction() -> void:
	if state == St.DISTRACTED or state == St.STUNNED:
		return
	for n in get_tree().get_nodes_in_group("movable"):
		var b := n as RigidBody3D
		if b and b.has_meta("stick") and b.linear_velocity.length() > 3.0 and b.global_position.distance_to(global_position) < 14.0:
			if mode == Mode.CHAINED and anchor.distance_to(b.global_position) > chain_len + 1.0:
				continue
			_distract = b
			_set_state(St.DISTRACTED)
			return


func _update_chain() -> void:
	if _chain == null or not _chain.is_inside_tree():
		return
	var a := anchor + Vector3(0, 0.85, 0)
	var b := _head.global_position + Vector3(0, -0.25 * size, 0.1 * size)
	var mid := (a + b) * 0.5
	var len := a.distance_to(b)
	_chain.global_position = mid
	_chain.scale = Vector3(1, len, 1)
	var dir := (b - a).normalized()
	if absf(dir.dot(Vector3.UP)) > 0.999:
		return
	var basis := Basis()
	basis.y = dir
	basis.x = dir.cross(Vector3.FORWARD).normalized()
	basis.z = basis.x.cross(basis.y).normalized()
	_chain.global_basis = basis.scaled(Vector3(1, len, 1))


func _animate(delta: float, speed: float) -> void:
	var s := size
	_gait += speed * delta * (3.2 / s)
	var k := clampf(speed / 3.0, 0.0, 1.0)
	var gallop := speed > 4.0
	for i in 4:
		var up := _legs[i * 2]
		var lo := _legs[i * 2 + 1]
		# Рысь: диагональные пары в фазе; галоп — передние и задние парами.
		var ph := _gait + (0.0 if i in [0, 3] else PI)
		if gallop:
			ph = _gait + (0.0 if i < 2 else PI * 0.8) + (0.25 if i % 2 == 0 else 0.0)
		up.rotation.x = sin(ph) * 0.65 * k
		lo.rotation.x = maxf(0.0, -cos(ph)) * 0.8 * k * (1.0 if i < 2 else -1.0)
	_body.position.y = absf(sin(_gait)) * 0.05 * s * k
	_body.rotation.x = sin(_gait) * 0.05 * k if gallop else 0.0
	# Голова: при лае/рычании опущена, пасть открывается.
	var aggressive := state in [St.ALERT, St.CHASE]
	if hold_head:
		return
	_head.rotation.x = lerpf(_head.rotation.x, 0.25 if aggressive else -0.1 + sin(_t * 1.3) * 0.05, clampf(delta * 6.0, 0.0, 1.0))
	var open := 0.0
	if aggressive:
		open = 0.35 * maxf(0.0, sin(_t * 12.0))
	_jaw.rotation.x = open
	if state == St.STUNNED:
		_body.rotation.z = sin(_t * 20.0) * 0.08
		_head.rotation.x = -0.35
	else:
		_body.rotation.z = 0.0
	# Хвост: у теней поджат, у обычной собаки виляет.
	if shadow:
		_tail.rotation = Vector3(0.6 if aggressive else 0.2, sin(_t * 3.0) * 0.1, 0)
	else:
		_tail.rotation = Vector3(-0.4, sin(_t * 9.0) * 0.6, 0)
