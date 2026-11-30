class_name SpectatorBoss
extends StaticBody3D
## «Зритель» — злодей мира Софии: огромная шипастая тварь из сотен глаз с пастью.
## Летает по всему залу и следит за героем. Пока корень страха не найден,
## её защищает тёмная оболочка: удары телепатией только делают её сильнее.

signal fear_changed(value: float)
signal fed_by_attack
signal ready_for_words
signal shell_broken

const SMESHOK := preload("res://scripts/smeshok.gd")
const BOSS_LAYER := 4

## Точки, между которыми Зритель летает по залу (над рядами, у сцены, под балконом).
const ROUTE := [
	Vector3(0, 8.0, 10.0), Vector3(-9, 7.0, 6.0), Vector3(-10, 6.5, -4.0), Vector3(-4, 8.5, -8.5),
	Vector3(4, 7.0, -8.5), Vector3(10, 6.5, -3.0), Vector3(9, 7.5, 6.0), Vector3(0, 6.0, 2.0),
	Vector3(-6, 5.5, 0.0), Vector3(6, 5.5, 3.0),
]

var fear := 100.0
var shell := true
var fighting := false
var paused := false
var _t := 0.0
var _attack_timer := 3.0
var _body: Node3D
var _shell_mesh: MeshInstance3D
var _shell_mat: StandardMaterial3D
var _eyes: Array[MeshInstance3D] = []
var _big_eye: Node3D
var _jaw: Node3D
var _jaw_open := 0.0
var _base_scale := 1.0
var _hit_flash := 0.0
var _core_mat: StandardMaterial3D
var _dissolving := false
var _route_i := 0
var _swoop := 0.0
var _swoop_cd := 6.0
var _velocity := Vector3.ZERO
var _facing := Basis.IDENTITY


func _ready() -> void:
	collision_layer = BOSS_LAYER
	collision_mask = 0
	add_to_group("telepathy_targets")
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 2.3
	shape.shape = s
	add_child(shape)

	_body = Node3D.new()
	add_child(_body)
	_core_mat = Build.mat(Color("#1E1022"), Color("#4A0614"), 0.35, 0.7)
	_core_mat.rim_enabled = true
	_core_mat.rim = 1.0
	_core_mat.rim_tint = 0.0
	# Тело — слипшиеся бугристые шары.
	for p in [Vector3(0, 0, 0), Vector3(-1.1, -0.6, 0.3), Vector3(1.2, -0.5, 0.2), Vector3(0, 1.0, 0.3), Vector3(-0.7, 0.8, 0.5), Vector3(0.8, 0.7, 0.4), Vector3(0, -1.0, 0.4)]:
		var sm := SphereMesh.new()
		sm.radius = 1.4 if p == Vector3.ZERO else 0.95
		sm.height = sm.radius * 2.0
		Build.mesh(_body, sm, p, _core_mat)

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Шипы во все стороны — костяные, с раскалёнными концами.
	var spike_mat := Build.mat(Color("#4A363C"), Color("#FF1A30"), 0.35, 0.5)
	var tip_mat := Build.glow_mat(Color("#FF2A3A"), 2.5)
	for i in 30:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 1), rng.randf_range(-0.3, 1)).normalized()
		var h := rng.randf_range(0.8, 1.9)
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0
		spike.bottom_radius = rng.randf_range(0.1, 0.2)
		spike.height = h
		var at: Vector3 = dir * (1.25 + h * 0.5)
		var mi := Build.mesh(_body, spike, at, spike_mat)
		_orient(mi, at, dir)
		mi.rotate_object_local(Vector3.RIGHT, -PI / 2)
		var tip := SphereMesh.new()
		tip.radius = 0.04
		tip.height = 0.08
		Build.mesh(mi, tip, Vector3(0, h * 0.45, 0), tip_mat)
	# Рога.
	var horn_mat := Build.mat(Color("#2A1C20"), Color("#8A0A1A"), 0.4, 0.4)
	for side in [-1.0, 1.0]:
		var base := Vector3(side * 0.75, 1.2, -0.4)
		var dir := Vector3(side * 0.55, 0.8, -0.2).normalized()
		var rad := 0.24
		for k in 6:
			var seg := CylinderMesh.new()
			seg.bottom_radius = rad
			seg.top_radius = rad * 0.72
			seg.height = 0.42
			var mi := Build.mesh(_body, seg, base + dir * 0.21, horn_mat)
			_orient(mi, base + dir * 0.21, dir)
			mi.rotate_object_local(Vector3.RIGHT, -PI / 2)
			base += dir * 0.38
			rad *= 0.72
			dir = (dir + Vector3(side * 0.12, -0.05, -0.32)).normalized()  # загибаются вперёд, к герою
	# Красные трещины-вены по телу.
	var vein_mat := Build.glow_mat(Color("#E0102A"), 1.6)
	for i in 14:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 0.3)).normalized()
		var vein := CapsuleMesh.new()
		vein.radius = 0.035
		vein.height = rng.randf_range(0.5, 1.1)
		var mi := Build.mesh(_body, vein, dir * 1.38, vein_mat)
		_orient(mi, dir * 1.38, -dir)
		mi.rotate_object_local(Vector3.FORWARD, rng.randf_range(0, TAU))

	# Глаза с узкими красными зрачками.
	var eye_mat := Build.glow_mat(Color("#FFD23F"), 3.0)
	var iris := Build.glow_mat(Color("#C0101A"), 2.0)
	var slit := Build.mat(Color.BLACK)
	for i in 46:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 0.1)).normalized()
		if dir.y < -0.1 and absf(dir.x) < 0.5:
			continue  # не загораживаем пасть
		var r := rng.randf_range(0.12, 0.24)
		var e := SphereMesh.new()
		e.radius = r
		e.height = r * 1.3
		var mi := Build.mesh(_body, e, dir * 1.42, eye_mat)
		_orient(mi, dir * 1.42, dir)
		var ir := SphereMesh.new()
		ir.radius = r * 0.55
		ir.height = r * 0.5
		var irm := Build.mesh(mi, ir, Vector3(0, 0, -r * 0.5), iris)
		var pm := BoxMesh.new()
		pm.size = Vector3(r * 0.16, r * 0.85, r * 0.1)
		Build.mesh(irm, pm, Vector3(0, 0, -r * 0.2), slit)
		_eyes.append(mi)

	# Большой центральный глаз с нахмуренными «бровями».
	_big_eye = Node3D.new()
	_big_eye.position = Vector3(0, 0.55, -1.25)
	_body.add_child(_big_eye)
	var be := SphereMesh.new()
	be.radius = 0.5
	be.height = 0.62
	Build.mesh(_big_eye, be, Vector3.ZERO, Build.glow_mat(Color("#FFD23F"), 4.0))
	var bir := SphereMesh.new()
	bir.radius = 0.28
	bir.height = 0.2
	var big_iris := Build.mesh(_big_eye, bir, Vector3(0, 0, -0.24), Build.glow_mat(Color("#E0101A"), 3.0))
	var bslit := BoxMesh.new()
	bslit.size = Vector3(0.06, 0.42, 0.05)
	Build.mesh(big_iris, bslit, Vector3(0, 0, -0.08), slit)
	for side in [-1.0, 1.0]:
		var brow := BoxMesh.new()
		brow.size = Vector3(0.75, 0.16, 0.25)
		var b := Build.mesh(_big_eye, brow, Vector3(side * 0.34, 0.4, -0.18), horn_mat)
		b.rotation.z = side * 0.5

	# Пасть с зубами.
	var mouth := Node3D.new()
	mouth.position = Vector3(0, -0.55, -1.15)
	_body.add_child(mouth)
	var maw := SphereMesh.new()
	maw.radius = 0.6
	maw.height = 0.5
	var mw := Build.mesh(mouth, maw, Vector3.ZERO, Build.mat(Color("#2A0006"), Color("#8A0010"), 1.2))
	mw.scale = Vector3(1.6, 0.6, 0.5)
	var tooth_mat := Build.mat(Color("#E8E0CC"), Color.BLACK, 0.0, 0.4)
	for i in 9:
		var x := -0.8 + i * 0.2
		var tooth := CylinderMesh.new()
		tooth.top_radius = 0.0
		tooth.bottom_radius = 0.07
		tooth.height = 0.28 - absf(x) * 0.1
		var t := Build.mesh(mouth, tooth, Vector3(x, 0.15, -0.22), tooth_mat)
		t.rotation.x = PI
	_jaw = Node3D.new()
	mouth.add_child(_jaw)
	for i in 8:
		var x := -0.7 + i * 0.2
		var tooth := CylinderMesh.new()
		tooth.top_radius = 0.0
		tooth.bottom_radius = 0.07
		tooth.height = 0.26 - absf(x) * 0.1
		Build.mesh(_jaw, tooth, Vector3(x, -0.15, -0.22), tooth_mat)

	# Тёмный дым вокруг.
	var smoke := GPUParticles3D.new()
	smoke.amount = 40
	smoke.lifetime = 2.5
	smoke.local_coords = false
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spm.emission_sphere_radius = 1.8
	spm.gravity = Vector3(0, 0.4, 0)
	spm.initial_velocity_min = 0.1
	spm.initial_velocity_max = 0.4
	spm.scale_min = 1.5
	spm.scale_max = 3.0
	smoke.process_material = spm
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.albedo_color = Color(0.12, 0.02, 0.1, 0.35)
	q.material = qm
	smoke.draw_pass_1 = q
	add_child(smoke)

	var glow := OmniLight3D.new()
	glow.light_color = Color("#C0102A")
	glow.light_energy = 2.5
	glow.omni_range = 8.0
	add_child(glow)

	# Оболочка.
	var shm := SphereMesh.new()
	shm.radius = 2.9
	shm.height = 5.8
	_shell_mat = StandardMaterial3D.new()
	_shell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shell_mat.albedo_color = Color(0.03, 0.01, 0.05, 0.6)
	_shell_mat.emission_enabled = true
	_shell_mat.emission = Color("#3A0A5A")
	_shell_mat.emission_energy_multiplier = 0.6
	_shell_mat.rim_enabled = true
	_shell_mat.rim = 1.0
	_shell_mesh = Build.mesh(self, shm, Vector3.ZERO, _shell_mat)


## Ставит деталь в локальную точку и разворачивает её -Z по направлению dir.
static func _orient(mi: Node3D, at: Vector3, dir: Vector3) -> void:
	var up := Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at(dir, up), at)


## Корень страха найден: оболочка трескается, начинается битва.
func break_shell() -> void:
	if not shell:
		return
	shell = false
	Sfx.play("shell_break", 0.0)
	Sfx.play("boss_wake", -2.0)
	var tw := create_tween()
	tw.tween_property(_shell_mesh, "scale", Vector3.ONE * 1.6, 0.8)
	tw.parallel().tween_property(_shell_mat, "albedo_color:a", 0.0, 0.8)
	tw.tween_callback(_shell_mesh.queue_free)
	shell_broken.emit()


func start_fight() -> void:
	fighting = true
	paused = false
	_attack_timer = 2.5


func on_telepathy_hit(_proj: Node) -> void:
	_hit_flash = 1.0
	if shell:
		# Удар до понимания только кормит страх.
		fear = minf(100.0, fear + 10.0)
		_base_scale = minf(1.6, _base_scale + 0.08)
		_jaw_open = 1.0
		Sfx.play("smeshok", 0.0, 0.1)
		fed_by_attack.emit()
	elif fighting and not paused:
		fear = maxf(0.0, fear - 8.0)
		Sfx.play("boss_hit", 0.0, 0.1)
		if fear <= 20.0:
			paused = true
			ready_for_words.emit()
	fear_changed.emit(fear)


## Неверные слова: страх снова растёт, битва продолжается.
func wrong_words() -> void:
	fear = minf(100.0, fear + 20.0)
	_base_scale = minf(1.6, _base_scale + 0.1)
	_jaw_open = 1.0
	paused = false
	_attack_timer = 1.5
	fear_changed.emit(fear)


## Верные слова: Зритель рассыпается.
func dissolve() -> void:
	fighting = false
	paused = true
	_dissolving = true
	var burst := GPUParticles3D.new()
	burst.amount = 200
	burst.lifetime = 2.0
	burst.one_shot = true
	burst.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 2.0
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 4.0
	pm.gravity = Vector3(0, 0.5, 0)
	burst.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var qm := Build.glow_mat(Color("#FFD23F"), 4.0)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = qm
	burst.draw_pass_1 = q
	get_parent().add_child(burst)
	burst.global_position = global_position
	burst.emitting = true
	collision_layer = 0
	remove_from_group("telepathy_targets")
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3.ONE * 0.01, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: visible = false)


func _physics_process(delta: float) -> void:
	_t += delta
	var awake := fighting or not shell
	var p := get_tree().get_first_node_in_group("player") as Player

	if not _dissolving:
		_move(delta, p, awake)
		var breath := 1.0 + sin(_t * (2.2 if awake else 0.9)) * 0.04
		var sc := _base_scale * breath * (1.0 + _hit_flash * 0.08)
		# Всегда поворачивается мордой к герою.
		if p != null:
			var to_p := p.global_position + Vector3(0, 1.2, 0) - global_position
			if to_p.length() > 0.1:
				var want := Basis.looking_at(to_p.normalized(), Vector3.UP)
				_facing = _facing.slerp(want, clampf(delta * 3.0, 0.0, 1.0)).orthonormalized()
		_body.basis = _facing.scaled(Vector3.ONE * sc)

	_hit_flash = maxf(0.0, _hit_flash - delta * 3.0)
	_core_mat.emission_energy_multiplier = 0.5 + _hit_flash * 3.0 + (0.3 if awake else 0.0)
	# Пасть: открывается при смехе и атаке, иначе медленно «жуёт».
	_jaw_open = maxf(0.0, _jaw_open - delta * 1.5)
	var chew := (sin(_t * 3.0) * 0.5 + 0.5) * (0.25 if awake else 0.1)
	_jaw.position.y = -(chew + _jaw_open * 0.45)
	# Глаза моргают.
	for i in _eyes.size():
		var e := _eyes[i]
		var ph := fmod(_t * (0.8 if awake else 0.25) + i * 0.29, 3.0)
		var open := 0.1 if ph < 0.12 else (1.0 if awake else 0.5)
		e.scale.y = lerpf(e.scale.y, open, clampf(delta * 18.0, 0.0, 1.0))
	_big_eye.scale.y = lerpf(_big_eye.scale.y, 1.0 if awake else 0.55, clampf(delta * 4.0, 0.0, 1.0))
	# Атаки.
	if fighting and not paused and p != null:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_attack_timer = lerpf(1.1, 2.2, fear / 100.0)
			_throw(p)


## Полёт по залу: между точками маршрута, в бою — быстрее и с бросками к герою.
func _move(delta: float, p: Player, awake: bool) -> void:
	if paused:
		_velocity = _velocity.lerp(Vector3.ZERO, clampf(delta * 2.0, 0.0, 1.0))
		global_position += _velocity * delta
		return
	var speed := 4.0 if fighting else (2.0 if awake else 1.2)
	var goal: Vector3 = ROUTE[_route_i]
	if fighting and p != null:
		_swoop_cd -= delta
		if _swoop_cd <= 0.0 and _swoop <= 0.0:
			_swoop = 2.0
			_swoop_cd = randf_range(7.0, 11.0)
			_jaw_open = 1.0
			Sfx.play("laugh", -4.0, 0.15)
		if _swoop > 0.0:
			# Пикирует к герою, но остаётся над головой.
			_swoop -= delta
			goal = p.global_position + Vector3(0, 4.6, 0)
			speed = 7.0
	goal.x = clampf(goal.x, -11.0, 11.0)
	goal.z = clampf(goal.z, -9.5, 12.5)
	goal.y = clampf(goal.y, 4.6, 9.0)
	var to := goal - global_position
	if to.length() < 1.0 and _swoop <= 0.0:
		_route_i = (_route_i + 1 + (randi() % 3 if fighting else 0)) % ROUTE.size()
	var want := to.normalized() * speed if to.length() > 0.05 else Vector3.ZERO
	_velocity = _velocity.lerp(want, clampf(delta * 1.5, 0.0, 1.0))
	global_position += _velocity * delta
	# Лёгкое покачивание в полёте.
	global_position.y += sin(_t * 1.7) * 0.004


func _throw(p: Player) -> void:
	_jaw_open = 1.0
	var s: Area3D = SMESHOK.new()
	get_parent().add_child(s)
	var from := _jaw.global_position
	s.global_position = from
	s.velocity = (p.global_position + Vector3(0, 1.1, 0) - from).normalized() * 9.0
	Sfx.play_at("smeshok", from, get_parent(), 2.0, 0.15)
