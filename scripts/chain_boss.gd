class_name ChainBoss
extends ShadowDog
## «Цепной» — злодей мира Глеба: чёрный пёс размером с дом на тяжёлой цепи.
## Пока корень страха не найден, его закрывает тёмная оболочка (удары кормят страх).
## В бою он бросается рывками (перед рывком гремит цепь) и бьёт лаем-волной.
## Телепатией по столбу Андрей обматывает цепь — пёс скован, и только тогда удары ранят.

signal fear_changed(value: float)
signal fed_by_attack
signal ready_for_words
signal shell_broken
signal bound_changed(bound: bool)

enum B { DORMANT, STALK, WINDUP, LUNGE, RECOVER, BARK, BOUND, PAUSED, DONE }

var fear := 100.0
var shell := true
var fighting := false
var paused := false
var posts: Array[Node3D] = []
var _b := B.DORMANT
var _bt := 0.0
var _cycle := 0
var _lunge_to := Vector3.ZERO
var _bound_post: Node3D
var _post_cd := {}
var _shell_mesh: MeshInstance3D
var _shell_mat: StandardMaterial3D
var _bind_chain: MeshInstance3D
var _waves: Array = []
var _barked := false
var _touch_cd := 0.0
var _summon_cd := 6.0
var _lunges_left := 0
const POST_REACH := 9.0  # пёс должен быть рядом со столбом, чтобы цепь за него зацепилась


func _ready() -> void:
	mode = Mode.CALM
	shadow = true
	super._ready()
	remove_from_group("dogs")
	_build_chain_post()
	# Точка прицеливания (центр тела) для помощи в наведении.
	var aim := Node3D.new()
	aim.position = Vector3(0, 0.75 * size, -0.2 * size)
	add_child(aim)
	aim.add_to_group("telepathy_targets")
	var shm := SphereMesh.new()
	shm.radius = 1.9 * size
	shm.height = 2.8 * size
	_shell_mat = StandardMaterial3D.new()
	_shell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shell_mat.albedo_color = Color(0.03, 0.01, 0.05, 0.55)
	_shell_mat.emission_enabled = true
	_shell_mat.emission = Color("#3A0A2A")
	_shell_mat.emission_energy_multiplier = 0.6
	_shell_mat.rim_enabled = true
	_shell_mat.rim = 1.0
	_shell_mesh = Build.mesh(self, shm, Vector3(0, 0.8 * size, 0), _shell_mat)
	_bind_chain = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.06
	cm.height = 1.0
	_bind_chain.mesh = cm
	_bind_chain.material_override = Build.glow_mat(Game.RED, 2.5)
	_bind_chain.visible = false
	get_parent().add_child.call_deferred(_bind_chain)


func break_shell() -> void:
	if not shell:
		return
	shell = false
	Sfx.play("shell_break", 0.0)
	Sfx.play("roar_big", 2.0)
	var tw := create_tween()
	tw.tween_property(_shell_mesh, "scale", Vector3.ONE * 1.5, 0.8)
	tw.parallel().tween_property(_shell_mat, "albedo_color:a", 0.0, 0.8)
	tw.tween_callback(_shell_mesh.queue_free)
	shell_broken.emit()


func start_fight() -> void:
	fighting = true
	paused = false
	_go(B.STALK)


func _go(b: B) -> void:
	_b = b
	_bt = 0.0
	_barked = false


## Попадание телепатией: в оболочку — кормит страх; по скованному — ранит.
func on_telepathy_hit(_proj: Node) -> void:
	if shell:
		fear = minf(100.0, fear + 8.0)
		fed_by_attack.emit()
		Sfx.play_at("growl_big", global_position, get_parent(), 4.0, 0.1)
	elif fighting and not paused:
		if _b == B.BOUND:
			fear = maxf(0.0, fear - 7.0)
			Sfx.play("boss_hit", 0.0, 0.1)
			Sfx.play_at("yelp", global_position, get_parent(), 2.0, 0.2)
			if fear <= 20.0:
				paused = true
				clear_pups()
				for w in _waves:
					(w["node"] as Node).queue_free()
				_waves.clear()
				_go(B.PAUSED)
				_release_bind()
				ready_for_words.emit()
		else:
			Sfx.play_at("growl_big", global_position, get_parent(), 2.0, 0.1)
	fear_changed.emit(fear)


## Удар телепатией по столбу: цепь обматывается вокруг него, пёс скован.
func bind_to(post: Node3D) -> bool:
	if not fighting or paused or _b == B.BOUND:
		return false
	if _post_cd.get(post, 0.0) > 0.0:
		return false
	var d := Vector2(post.global_position.x - global_position.x, post.global_position.z - global_position.z).length()
	if d > POST_REACH:
		return false
	_post_cd[post] = 9.0
	_bound_post = post
	_go(B.BOUND)
	bound_changed.emit(true)
	Sfx.play("chain_yank", 2.0)
	Sfx.play("chain", 0.0)
	return true


func _release_bind() -> void:
	if _bound_post != null:
		_bound_post = null
		bound_changed.emit(false)
	_bind_chain.visible = false


func wrong_words() -> void:
	fear = minf(100.0, fear + 20.0)
	paused = false
	_go(B.STALK)
	fear_changed.emit(fear)


## Победа: исполин сжимается до старой овчарки и ложится к щенкам.
func shrink_to_dog(lie_at: Vector3) -> void:
	fighting = false
	paused = true
	_go(B.DONE)
	_release_bind()
	if _chain:
		_chain.visible = false
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * (1.0 / size), 2.2).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(self, "global_position", lie_at, 2.2)
	become_real(Color("#5A3E26"), 2.2)
	tw.tween_callback(func() -> void:
		lie_down()
		_face(lie_at + Vector3(0, 0, 3), 1.0))


## После победы: старая овчарка тянется мордой к руке мальчика и лижет её.
func lick_toward(target: Vector3) -> void:
	_face(target, 1.0)
	hold_head = true
	var tw := create_tween()
	for i in 3:
		tw.tween_property(_head, "rotation:x", -0.25, 0.18)
		tw.tween_property(_jaw, "rotation:x", 0.25, 0.1)
		tw.tween_property(_head, "rotation:x", 0.05, 0.2)
		tw.tween_property(_jaw, "rotation:x", 0.0, 0.1)
	tw.tween_callback(func() -> void: hold_head = false)


func _physics_process(delta: float) -> void:
	_t += delta
	_bt += delta
	for k in _post_cd.keys():
		_post_cd[k] = maxf(0.0, _post_cd[k] - delta)
	_update_waves(delta)
	_touch_cd -= delta
	var p := _player()
	if fighting and not paused and p and _b != B.BOUND and _b != B.DONE:
		# Задел лапой или телом — больно в любой момент боя.
		var pd := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if pd < 1.25 * size and _touch_cd <= 0.0 and p.grace <= 0.0 and p.controls_enabled:
			_touch_cd = 1.0
			p.take_composure_damage(14.0)
			p.velocity += (p.global_position - global_position).normalized() * 10.0 + Vector3(0, 3.5, 0)
		# Зовёт стаю псов-теней, если герой держится далеко.
		_summon_cd -= delta
		if _summon_cd <= 0.0:
			_summon_cd = 9.0 if fear > 55.0 else 6.5
			if get_tree().get_nodes_in_group("boss_pups").size() < 3:
				_summon_pups(2 if fear > 55.0 else 3)
	if _b == B.DONE:
		_animate(delta, 0.0)
		if _lying:
			super._physics_process(delta)
		return
	var pp := p.global_position if p else global_position
	var speed := 0.0
	var active := p != null and p.controls_enabled and p.grace <= 0.0
	match _b:
		B.DORMANT:
			# Спит и рычит во сне; дышит тяжело.
			_head.rotation.x = 0.4
			_animate(delta, 0.0)
			_body.position.y = -0.25 * size + sin(_t * 1.2) * 0.03 * size
			_head.rotation.x = 0.45
			_update_chain()
			if p and global_position.distance_to(pp) < 9.0 and _bark_cd <= 0.0:
				_bark_cd = 4.0
				Sfx.play_at("growl_big", global_position, get_parent(), 2.0, 0.1)
			_bark_cd -= delta
			return
		B.STALK:
			# Кружит на натянутой цепи, следит за героем.
			var off := global_position - anchor
			off.y = 0.0
			# Подходит к герою, насколько пускает цепь.
			var goal := pp.lerp(anchor, 0.25)
			_move_to(goal, 3.6 if fear > 55.0 else 4.6, delta)
			_face(pp, delta * 6.0)
			speed = 3.6
			if _bt > (1.3 if fear > 55.0 else 0.9):
				_cycle += 1
				if _cycle % 3 == 0:
					_go(B.BARK)
				else:
					_lunges_left = 1 if fear > 55.0 else 2
					_go(B.WINDUP)
					Sfx.play_at("chain", global_position, get_parent(), 6.0, 0.05)
					Sfx.play_at("growl_big", global_position, get_parent(), 4.0, 0.05)
		B.WINDUP:
			# Пригибается, гремит цепью — сигнал «сейчас прыгнет».
			_face(pp, delta * 8.0)
			_lunge_to = pp + (pp - global_position).normalized() * 3.0
			_animate(delta, 0.0)
			_body.position.y = -0.12 * size
			_head.rotation.x = 0.35
			_update_chain()
			if _bt > (0.75 if fear > 55.0 else 0.55):
				_go(B.LUNGE)
				Sfx.play_at("roar_big", global_position, get_parent(), 6.0, 0.05)
			return
		B.LUNGE:
			var to := _lunge_to - global_position
			to.y = 0.0
			# Прыжок дальше цели — проскакивает сквозь место, где стоял герой.
			var reached := _move_to(_lunge_to, 16.0, delta)
			speed = 16.0
			if active and Vector2(pp.x - global_position.x, pp.z - global_position.z).length() < 1.45 * size:
				p.take_composure_damage(28.0)
				p.velocity += (pp - global_position).normalized() * 14.0 + Vector3(0, 5.0, 0)
				Sfx.play("smeshok", 0.0)
				_touch_cd = 1.2
				_go(B.RECOVER)
			elif reached or _bt > 1.0:
				_lunges_left -= 1
				Sfx.play_at("chain_yank", global_position, get_parent(), 4.0, 0.1)
				if _lunges_left > 0:
					_go(B.WINDUP)
				else:
					_go(B.RECOVER)
		B.RECOVER:
			_animate(delta, 0.0)
			_head.rotation.x = -0.1
			_jaw.rotation.x = 0.3 * absf(sin(_t * 6.0))  # тяжело дышит
			_update_chain()
			if _bt > (1.4 if fear > 55.0 else 1.0):
				_go(B.STALK)
			return
		B.BARK:
			_face(pp, delta * 8.0)
			_animate(delta, 0.0)
			_head.rotation.x = -0.4
			_jaw.rotation.x = 0.5
			_update_chain()
			if _bt >= 0.6 and not _barked:
				_barked = true
				_spawn_wave()
				if fear <= 55.0:
					get_tree().create_timer(0.7).timeout.connect(func() -> void:
						if fighting and not paused:
							_spawn_wave())
			if _bt > 1.4:
				_go(B.STALK)
			return
		B.BOUND:
			# Тянется к столбу, цепь светится красным; удары телепатией ранят.
			if _bound_post == null:
				_go(B.STALK)
				return
			var pt := _bound_post.global_position
			_move_to(pt + (global_position - pt).normalized() * 2.2 * size * 0.5, 4.0, delta)
			_animate(delta, 0.0)
			_body.rotation.z = sin(_t * 18.0) * 0.05
			_head.rotation.x = -0.3
			_update_bind_chain()
			_update_chain()
			if _bt > 4.0:
				_release_bind()
				_go(B.STALK)
				Sfx.play_at("chain_yank", global_position, get_parent(), 4.0, 0.1)
			return
		B.PAUSED:
			_animate(delta, 0.0)
			_head.rotation.x = 0.2
			_update_chain()
			return
	_animate(delta, speed)
	_update_chain()


## Шаг к цели с ограничением цепью. Возвращает true, если цель достигнута.
func _move_to(goal: Vector3, speed: float, delta: float) -> bool:
	var to := goal - global_position
	to.y = 0.0
	if to.length() < 0.2:
		return true
	var np := global_position + to.normalized() * minf(speed * delta, to.length())
	var off := np - anchor
	off.y = 0.0
	if off.length() > chain_len:
		np = anchor + off.normalized() * chain_len
		np.y = global_position.y
		global_position = np
		return true
	global_position = np
	if _b != B.STALK:
		_face(global_position + to, delta * 10.0)
	return false


## Призыв псов-теней: выскакивают из темноты у забора и бегут к герою.
func _summon_pups(n: int) -> void:
	Sfx.play_at("roar_big", global_position, get_parent(), 6.0, 0.1)
	for i in n:
		var d := ShadowDog.new()
		d.mode = ShadowDog.Mode.PATROL
		d.size = 0.9
		d.bite_damage = 12.0
		var a := randf() * TAU
		var spawn := anchor + Vector3(sin(a), 0, cos(a)) * 10.0
		d.patrol = [spawn]
		d.position = spawn
		get_parent().add_child(d)
		d.add_to_group("boss_pups")
		d.state = ShadowDog.St.CHASE
		# Живут недолго — тени рассеиваются.
		get_tree().create_timer(9.0).timeout.connect(func() -> void:
			if is_instance_valid(d):
				d.queue_free())


func clear_pups() -> void:
	get_tree().call_group("boss_pups", "queue_free")


func _update_bind_chain() -> void:
	if _bound_post == null:
		return
	_bind_chain.visible = true
	var a := _bound_post.global_position + Vector3(0, 0.8, 0)
	var b := global_position + Vector3(0, 0.9 * size, 0)
	var mid := (a + b) * 0.5
	var len := a.distance_to(b)
	var dir := (b - a).normalized()
	var bs := Basis()
	bs.y = dir
	bs.x = dir.cross(Vector3.FORWARD).normalized()
	bs.z = bs.x.cross(bs.y).normalized()
	_bind_chain.global_transform = Transform3D(bs.scaled(Vector3(1, len, 1)), mid)


# --- Лай-волна: кольцо по земле, через него надо перепрыгнуть -----------------

func _spawn_wave() -> void:
	Sfx.play_at("roar_big", global_position, get_parent(), 8.0, 0.05)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	ring.mesh = tm
	ring.material_override = Build.glow_mat(Color("#B01A3A"), 2.5)
	get_parent().add_child(ring)
	ring.global_position = Vector3(global_position.x, 0.25, global_position.z)
	_waves.append({"node": ring, "r": 1.0, "hit": false})


func _update_waves(delta: float) -> void:
	var p := _player()
	for w in _waves.duplicate():
		var ring: MeshInstance3D = w["node"]
		w["r"] += delta * 10.0
		var r: float = w["r"]
		ring.scale = Vector3(r, 1.0, r)
		if p and not w["hit"] and p.grace <= 0.0 and p.controls_enabled:
			var d := Vector2(p.global_position.x - ring.global_position.x, p.global_position.z - ring.global_position.z).length()
			if absf(d - r * 0.93) < 0.5 and p.global_position.y < 0.6:
				w["hit"] = true
				p.take_composure_damage(18.0)
				p.velocity += Vector3(0, 3.0, 0) + (p.global_position - ring.global_position).normalized() * 6.0
				Sfx.play("smeshok", -2.0)
		if r > 20.0:
			ring.queue_free()
			_waves.erase(w)
