extends Level
## Мир Глеба: тёмный осенний посёлок. Высокие заборы, будки, звон цепей, туман.
## Квест: мяч → три куска того дня → будка со щенками → битва с «Цепным».

const ROAD := Color("#3A3A3C")
const DIRT := Color("#3A3020")
const FENCE := Color("#4A3A2C")
const HOUSE := Color("#6A6058")
const ARENA_C := Vector3(0, 0, -37.0)

enum Step { BALL, PIECES, KENNEL, BOSS, DONE }

var step := Step.BALL
var boss: ChainBoss
var boss_title := "ЦЕПНОЙ — сила страха"
var pieces := 0
var _arena_gate: Node3D
var _kennel_item: MemoryItem
var _puppies: Array[ShadowDog] = []
var _little_gleb: Node3D
var _posts: Array[Node3D] = []


class PostTarget:
	var post: Node3D
	var level: Node
	func on_telepathy_hit(_p: Node) -> void:
		level._on_post_hit(post)


func _ready() -> void:
	ambient_loop = "amb_village"
	make_environment(Color("#121620"), Color("#8A9AB8"), 0.5, 0.022, 0.03)
	env.fog_light_color = Color("#2A3040")
	_build_ground()
	_build_fences()
	_build_houses()
	_build_trees()
	_build_lamps()
	_build_props()
	_build_dogs()
	_build_arena()
	_build_quest()
	spawn_position = Vector3(0, 0.1, 32.0)
	spawn_yaw = 0.0


func on_player_ready(_player: Player) -> void:
	Sfx.play_at("bark2", Vector3(-5, 0.8, 24), self, -2.0, 0.08)
	show_message.emit("Посёлок Глеба. Псы-тени слышат бег и шум: иди шагом, прячься за заборами.\nБрось палку телекинезом (ПКМ), чтобы отвлечь пса, или оглуши его ударом (ЛКМ).")
	_start_step(Step.BALL)


func get_arrival_transform() -> Variant:
	var t := Transform3D(Basis(), Vector3(0, 12.0, 44.0))
	return t.looking_at(Vector3(0, 0.0, 14.0), Vector3.UP)


# --- Мир -----------------------------------------------------------------------

func _build_ground() -> void:
	Build.sbox(self, Vector3(40, 0.2, 100), Vector3(0, -0.1, -6), "carpet", DIRT, true, 0.6)
	Build.sbox(self, Vector3(6.0, 0.02, 64), Vector3(0, 0.01, 6), "plaster", ROAD, false, 0.5)
	# Лужи (отражают фонари).
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.1, 0.12, 0.16)
	pm.roughness = 0.04
	pm.metallic = 0.6
	for p in [Vector3(-1.2, 0.025, 20), Vector3(1.5, 0.025, 4), Vector3(-0.8, 0.025, -12), Vector3(2.0, 0.025, -20)]:
		var c := CylinderMesh.new()
		c.top_radius = 0.9
		c.bottom_radius = 0.9
		c.height = 0.01
		var mi := Build.mesh(self, c, p, pm)
		mi.scale = Vector3(1.4, 1, 0.8)
	# Луна и холодный свет.
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("#8A9AC8")
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	moon.rotation = Vector3(-0.9, 0.6, 0)
	add_child(moon)
	# Падающие листья.
	var leaves := GPUParticles3D.new()
	leaves.amount = 160
	leaves.lifetime = 7.0
	leaves.visibility_aabb = AABB(Vector3(-20, -5, -60), Vector3(40, 20, 110))
	var lp := ParticleProcessMaterial.new()
	lp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lp.emission_box_extents = Vector3(14, 1, 40)
	lp.gravity = Vector3(0.6, -0.9, 0.2)
	lp.initial_velocity_min = 0.2
	lp.initial_velocity_max = 0.6
	lp.angular_velocity_min = -180
	lp.angular_velocity_max = 180
	lp.turbulence_enabled = true
	lp.turbulence_noise_strength = 1.5
	lp.color = Color("#C8701E")
	leaves.process_material = lp
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.06)
	var qm := StandardMaterial3D.new()
	qm.albedo_color = Color("#B8601A")
	qm.cull_mode = BaseMaterial3D.CULL_DISABLED
	qm.vertex_color_use_as_albedo = true
	q.material = qm
	leaves.draw_pass_1 = q
	leaves.position = Vector3(0, 7, 0)
	add_child(leaves)


## Забор из досок между точками a и b (по прямой X или Z) с проёмами gaps = [[from, to], ...].
func _fence(a: Vector3, b: Vector3, gaps: Array = [], h := 1.8) -> void:
	var along_z := absf(b.z - a.z) > absf(b.x - a.x)
	var s0 := a.z if along_z else a.x
	var s1 := b.z if along_z else b.x
	if s0 > s1:
		var tmp := s0
		s0 = s1
		s1 = tmp
	var segs := [[s0, s1]]
	for g in gaps:
		var out := []
		for sg in segs:
			if g[1] <= sg[0] or g[0] >= sg[1]:
				out.append(sg)
			else:
				if g[0] > sg[0]:
					out.append([sg[0], g[0]])
				if g[1] < sg[1]:
					out.append([g[1], sg[1]])
		segs = out
	for sg in segs:
		var l: float = sg[1] - sg[0]
		if l < 0.05:
			continue
		var mid: float = (sg[0] + sg[1]) / 2.0
		var pos := Vector3(a.x, h / 2, mid) if along_z else Vector3(mid, h / 2, a.z)
		var size := Vector3(0.12, h, l) if along_z else Vector3(l, h, 0.12)
		Build.sbox(self, size, pos, "wood", FENCE, true, 0.7)
		# Доски-штакетины поверх (неровный верх).
		var n := int(l / 0.35)
		for i in n:
			var t: float = sg[0] + (i + 0.5) * l / n
			var hh := h + 0.12 + fmod(i * 0.37, 0.18)
			var bp := Vector3(a.x + 0.07 * (1 if a.x >= 0 else -1), hh / 2, t) if along_z else Vector3(t, hh / 2, a.z + 0.07)
			var bs := Vector3(0.03, hh, 0.22) if along_z else Vector3(0.22, hh, 0.03)
			Build.sbox(self, bs, bp, "wood", FENCE.lightened(0.06 * (i % 3)), false, 0.7)
		# Столбы.
		for e in [sg[0], sg[1]]:
			var pp := Vector3(a.x, (h + 0.3) / 2, e) if along_z else Vector3(e, (h + 0.3) / 2, a.z)
			Build.sbox(self, Vector3(0.18, h + 0.3, 0.18), pp, "wood", Color("#2A2018"), false, 0.7)


func _build_fences() -> void:
	# Вдоль улицы (с калитками во дворы).
	_fence(Vector3(-4.5, 0, 36), Vector3(-4.5, 0, -26), [[24.2, 25.8], [1.2, 2.8]])
	_fence(Vector3(4.5, 0, 36), Vector3(4.5, 0, -26), [[15.2, 16.8], [-13.8, -12.2]])
	# Задние заборы дворов.
	_fence(Vector3(-14, 0, 36), Vector3(-14, 0, -26))
	_fence(Vector3(14, 0, 36), Vector3(14, 0, -26))
	# Поперечные заборы между дворами.
	for z in [36.0, 20.0, 7.0, -7.0]:
		_fence(Vector3(-14, 0, z), Vector3(-4.5, 0, z))
		_fence(Vector3(4.5, 0, z), Vector3(14, 0, z))
	_fence(Vector3(-4.5, 0, 36), Vector3(4.5, 0, 36))
	# Тот самый двор (арена) в конце улицы.
	_fence(Vector3(-14, 0, -26), Vector3(14, 0, -26), [[-1.6, 1.6]], 2.4)
	_fence(Vector3(-14, 0, -26), Vector3(-14, 0, -50), [], 2.4)
	_fence(Vector3(14, 0, -26), Vector3(14, 0, -50), [], 2.4)
	_fence(Vector3(-14, 0, -50), Vector3(14, 0, -50), [], 2.4)
	# Ворота в арену (закрыты до третьего шага).
	_arena_gate = Build.sbox(self, Vector3(3.2, 2.4, 0.15), Vector3(0, 1.2, -26), "wood", FENCE.darkened(0.2), true, 0.7)
	for i in 3:
		Build.sbox(_arena_gate, Vector3(3.0, 0.08, 0.05), Vector3(0, -0.8 + i * 0.8, 0.1), "metal", Color("#3A3A40"), false)


func _house(pos: Vector3, facing_x: float, w := 6.0, d := 5.0) -> void:
	var h := Node3D.new()
	h.position = pos
	add_child(h)
	Build.sbox(h, Vector3(d, 3.0, w), Vector3(0, 1.5, 0), "plaster", HOUSE, true, 0.6)
	# Двускатная крыша.
	for side in [-1.0, 1.0]:
		var r := Build.sbox(h, Vector3(d * 0.62, 0.12, w + 0.4), Vector3(side * d * 0.24, 3.55, 0), "wood", Color("#3A2A26"), false, 0.6)
		r.rotation.z = -side * 0.62
	Build.sbox(h, Vector3(0.12, 1.2, w - 0.2), Vector3(0, 3.55, 0), "plaster", HOUSE.darkened(0.1), false)
	# Окна, светящиеся тёплым (кто-то не спит).
	for z in [-w * 0.28, w * 0.28]:
		var lit := randf() < 0.6
		var wm := Build.glow_mat(Color("#FFB45A"), 1.6) if lit else Build.mat(Color("#101418"), Color.BLACK, 0.0, 0.1)
		Build.box(h, Vector3(0.06, 0.8, 0.7), Vector3(facing_x * d / 2, 1.7, z), Color.BLACK, false).get_child(0).material_override = wm
		Build.sbox(h, Vector3(0.1, 0.9, 0.08), Vector3(facing_x * (d / 2 + 0.02), 1.7, z), "wood", Color("#E0D8C8"), false)
		if lit:
			var l := OmniLight3D.new()
			l.light_color = Color("#FFB45A")
			l.light_energy = 0.6
			l.omni_range = 4.0
			l.position = Vector3(facing_x * (d / 2 + 0.8), 1.7, z)
			h.add_child(l)
	Build.sbox(h, Vector3(0.08, 2.0, 1.0), Vector3(facing_x * (d / 2 + 0.02), 1.0, 0), "wood", Color("#3A2418"), false)


func _build_houses() -> void:
	# Дома только в тех дворах, где нет псов и предметов квеста.
	_house(Vector3(-11.0, 0, 30.0), 1.0, 5.0)
	_house(Vector3(-11.0, 0, 13.5), 1.0)
	_house(Vector3(11.0, 0, 28.0), -1.0)
	_house(Vector3(11.0, 0, 0.0), -1.0)
	_house(Vector3(-11.0, 0, -16.5), 1.0)
	_house(Vector3(-9.0, 0, -45.0), 1.0, 5.0, 4.0)


func _tree(pos: Vector3, s := 1.0) -> void:
	var bark := Build.surface("wood", Color("#2A2018"))
	Build.mesh(self, _cyl(0.22 * s, 3.4 * s), pos + Vector3(0, 1.7 * s, 0), bark)
	# Ветви.
	for i in 4:
		var a := i * 1.6 + pos.x
		var br := Build.mesh(self, _cyl(0.07 * s, 1.6 * s), pos + Vector3(cos(a) * 0.5 * s, 3.2 * s, sin(a) * 0.5 * s), bark)
		br.rotation = Vector3(sin(a) * 0.8, 0, -cos(a) * 0.8)
	var cols := [Color("#B8501A"), Color("#C8801E"), Color("#8A3A18"), Color("#A86A20"), Color("#6A5A20")]
	for i in 14:
		var a := i * 2.399
		var rr := (0.4 + fmod(i * 0.37, 1.0)) * s
		var sm := SphereMesh.new()
		sm.radius = (0.45 + fmod(i * 0.29, 0.35)) * s
		sm.height = sm.radius * 1.5
		var m := Build.mesh(self, sm, pos + Vector3(cos(a) * rr * 1.3, (3.3 + fmod(i * 0.53, 1.6)) * s, sin(a) * rr * 1.3), Build.surface("leaf", cols[i % 5], 0.3))
		m.rotation.y = a


func _build_trees() -> void:
	for p in [Vector3(-8, 0, 33), Vector3(9, 0, 31), Vector3(-12, 0, 17), Vector3(12, 0, 4), Vector3(-7, 0, -10), Vector3(9, 0, -9), Vector3(-11, 0, -30), Vector3(11, 0, -47), Vector3(-12, 0, -40)]:
		_tree(p, 1.0 + fmod(absf(p.z) * 0.07, 0.4))


func _build_lamps() -> void:
	var i := 0
	for z in [30.0, 18.0, 6.0, -6.0, -18.0]:
		var x := 3.7 if i % 2 == 0 else -3.7
		Build.mesh(self, _cyl(0.06, 4.2), Vector3(x, 2.1, z), Build.surface("metal", Color("#2A2A2E")))
		Build.sbox(self, Vector3(0.9, 0.06, 0.08), Vector3(x - signf(x) * 0.45, 4.15, z), "metal", Color("#2A2A2E"), false)
		var cap := CylinderMesh.new()
		cap.top_radius = 0.08
		cap.bottom_radius = 0.25
		cap.height = 0.2
		Build.mesh(self, cap, Vector3(x - signf(x) * 0.85, 4.0, z), Build.mat(Color("#FFD08A"), Color("#FFC870"), 2.0))
		var l := SpotLight3D.new()
		l.light_color = Color("#FFC27A")
		l.light_energy = 3.0
		l.spot_range = 9.0
		l.spot_angle = 50.0
		l.shadow_enabled = i < 3
		l.position = Vector3(x - signf(x) * 0.85, 3.9, z)
		l.rotation.x = -PI / 2
		add_child(l)
		i += 1


func _build_props() -> void:
	# Палки, которые можно бросить телекинезом, чтобы отвлечь пса.
	for p in [Vector3(1.5, 0.2, 27), Vector3(-2.0, 0.2, 17), Vector3(2.2, 0.2, 9), Vector3(-1.5, 0.2, -1), Vector3(2.4, 0.2, -9), Vector3(-2.2, 0.2, -18), Vector3(-9, 0.2, 5.5), Vector3(7, 0.2, -10)]:
		var st := Build.prop(self, Vector3(0.08, 0.08, 0.9), p, Color("#6A4A2A"), 1.0)
		st.set_meta("stick", true)
		st.rotation.y = p.x
	# Сарай во дворе с бродячим псом — укрытие.
	Build.sbox(self, Vector3(2.6, 2.2, 2.0), Vector3(-9.5, 1.1, 0), "wood", Color("#5A4030"), true, 0.7)
	Build.sbox(self, Vector3(2.9, 0.1, 2.4), Vector3(-9.5, 2.25, 0), "metal", Color("#4A4A4E"), false)
	# Поленница, бочка, лавочка.
	Build.sbox(self, Vector3(1.6, 0.9, 0.6), Vector3(8.0, 0.45, 18.8), "wood", Color("#6A4A2A"), true)
	Build.mesh(self, _cyl(0.35, 0.9), Vector3(-6.0, 0.45, 9.5), Build.surface("metal", Color("#3A4A3A")))
	Build.sbox(self, Vector3(1.8, 0.08, 0.4), Vector3(-3.2, 0.45, 12.0), "wood", Color("#5A4030"), false)
	# Будки в дворах с цепными псами.
	_kennel(Vector3(10.5, 0, 17.5), 1.0, PI / 2)
	_kennel(Vector3(11.5, 0, -12.0), 1.0, PI / 2)


func _kennel(pos: Vector3, s: float, rot: float) -> Node3D:
	var k := Node3D.new()
	k.position = pos
	k.rotation.y = rot
	add_child(k)
	Build.sbox(k, Vector3(1.2, 0.9, 1.4) * s, Vector3(0, 0.45 * s, 0), "wood", Color("#5A3E26"), true, 0.5)
	for side in [-1.0, 1.0]:
		var r := Build.sbox(k, Vector3(0.85 * s, 0.07, 1.55 * s), Vector3(side * 0.3 * s, 1.08 * s, 0), "wood", Color("#3A2A1A"), false, 0.5)
		r.rotation.z = -side * 0.75
	Build.box(k, Vector3(0.5, 0.55, 0.05) * s, Vector3(0, 0.35 * s, -0.71 * s), Color("#050404"), false)
	return k


func _build_dogs() -> void:
	# Двор 1 (справа): пёс на цепи у будки.
	_dog(ShadowDog.Mode.CHAINED, Vector3(9.0, 0, 15.0), 3.5, [], 1.05)
	# Двор 2 (слева): бродячий пёс обходит двор.
	_dog(ShadowDog.Mode.PATROL, Vector3.ZERO, 0, [Vector3(-6.5, 0, 4.5), Vector3(-12.5, 0, 4.5), Vector3(-12.5, 0, -5.0), Vector3(-6.5, 0, -5.0)], 1.0)
	# Двор 3 (справа): два пса на цепях.
	_dog(ShadowDog.Mode.CHAINED, Vector3(8.0, 0, -14.0), 3.8, [], 1.1)
	_dog(ShadowDog.Mode.CHAINED, Vector3(12.0, 0, -19.0), 2.8, [], 0.95)
	# Улица: бродячий пёс между дворами.
	_dog(ShadowDog.Mode.PATROL, Vector3.ZERO, 0, [Vector3(0.5, 0, 10.0), Vector3(-0.5, 0, -20.0), Vector3(1.5, 0, -4.0), Vector3(-1.5, 0, 4.0)], 1.0)


func _dog(m: int, anchor: Vector3, chain: float, route: Array, s: float) -> ShadowDog:
	var d := ShadowDog.new()
	d.mode = m
	d.size = s
	d.anchor = anchor
	d.chain_len = chain
	d.patrol = route
	d.position = anchor if m == ShadowDog.Mode.CHAINED else (route[0] as Vector3)
	add_child(d)
	d.bit_player.connect(func() -> void: show_message.emit("Пёс-тень вцепился! Оглуши его ударом (ЛКМ) или отвлеки палкой (ПКМ)."))
	return d


func _build_arena() -> void:
	# Тот самый двор: будка, кол с цепью, три столба для «Цепного».
	var k := _kennel(ARENA_C + Vector3(0, 0, -9.0), 1.5, 0.0)
	k.name = "BaronKennel"
	var l := OmniLight3D.new()
	l.light_color = Color("#8A2A3A")
	l.light_energy = 1.2
	l.omni_range = 16.0
	l.position = ARENA_C + Vector3(0, 6, 0)
	add_child(l)
	boss = ChainBoss.new()
	boss.size = 3.2
	boss.anchor = ARENA_C
	boss.chain_len = 11.5
	boss.position = ARENA_C + Vector3(0, 0, -2.0)
	boss.rotation.y = 0.0
	add_child(boss)
	boss.fed_by_attack.connect(func() -> void:
		show_message.emit("Страх нельзя победить, не поняв его.\nКаждый удар только кормит «Цепного»."))
	boss.ready_for_words.connect(_on_boss_ready_for_words)
	for i in 3:
		var a := i * TAU / 3.0 + PI / 3.0
		var pos := ARENA_C + Vector3(sin(a), 0, cos(a)) * 7.0
		var post := Build.sbox(self, Vector3(0.45, 2.6, 0.45), pos + Vector3(0, 1.3, 0), "wood", Color("#4A2E1E"), true, 0.5)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.28
		ring.outer_radius = 0.36
		var rm := Build.glow_mat(Game.RED, 0.0)
		var r := Build.mesh(post, ring, Vector3(0, 0.9, 0), rm)
		post.set_meta("ring_mat", rm)
		var pt := PostTarget.new()
		pt.post = post
		pt.level = self
		post.set_meta("hit_target", pt)
		post.set_meta("pt", pt)
		var aim := Node3D.new()
		aim.position = Vector3(0, 0.8, 0)
		post.add_child(aim)
		_posts.append(post)
	boss.posts = _posts
	# Щенки в будке (появятся в воспоминании).
	for i in 3:
		var p := ShadowDog.new()
		p.mode = ShadowDog.Mode.CALM
		p.shadow = false
		p.size = 0.32
		p.fur = [Color("#6A4A2A"), Color("#3A2A1A"), Color("#8A6A3A")][i]
		p.position = ARENA_C + Vector3(-0.6 + i * 0.6, 0, -7.6)
		p.rotation.y = PI + (i - 1) * 0.4
		p.visible = false
		add_child(p)
		_puppies.append(p)


# --- Квест ---------------------------------------------------------------------

func _build_quest() -> void:
	# Шаг 1: мяч во дворе слева у начала улицы.
	var ball := MemoryItem.new()
	ball.hidden_until_vision = false
	ball.visual = "none"
	ball.prompt = "Поднять мяч"
	ball.radius = 2.0
	ball.position = Vector3(-7.5, 0, 23.0)
	add_child(ball)
	var bm := SphereMesh.new()
	bm.radius = 0.18
	bm.height = 0.36
	var bmat := Build.mat(Color("#C83A2A"), Color("#FF6A3A"), 0.6, 0.5)
	Build.mesh(ball, bm, Vector3(0, 0.18, 0), bmat)
	var bstripe := CylinderMesh.new()
	bstripe.top_radius = 0.185
	bstripe.bottom_radius = 0.185
	bstripe.height = 0.07
	Build.mesh(ball, bstripe, Vector3(0, 0.18, 0), Build.mat(Color("#2A5AC8")))
	var bl := OmniLight3D.new()
	bl.light_color = Color("#FFB070")
	bl.light_energy = 1.6
	bl.omni_range = 4.0
	bl.position = Vector3(0, 0.6, 0)
	ball.add_child(bl)
	ball.interacted.connect(func() -> void:
		ball.enabled = false
		ball.queue_free()
		Sfx.play("memory", -2.0)
		_show_little_gleb(Vector3(-4.9, 0, 24.0), PI / 2, true)
		request_dialogue.emit([
			{"name": "Глеб, 8 лет", "text": "Мяч! Он перелетел к соседям… Мама не разрешает туда ходить. Но я быстро — туда и обратно."},
			{"name": "Андрей", "text": "Мальчик лезет через забор. Тот самый день. Нужно собрать его целиком — куски разбросаны по дворам."},
		], func() -> void:
			_hide_little_gleb()
			_start_step(Step.PIECES))
	)

	# Шаг 2: три куска воспоминания во дворах с псами (видны при Q).
	var lines := [
		[{"name": "Глеб, 8 лет", "text": "Двор пустой… Мяч у будки. Только бы собака спала."}, {"name": "Андрей", "text": "Он слышит рычание из будки, но мяч уже так близко."}],
		[{"name": "Глеб, 8 лет", "text": "Нет! Не надо! Мама!.."}, {"name": "Андрей", "text": "Овчарка бросилась на него и порвала руку. Шрам у Глеба до сих пор."}],
		[{"name": "Отец Глеба", "text": "Сам виноват. Нечего было лезть. Не реви."}, {"name": "Андрей", "text": "Его никто не пожалел. Он запомнил главное: большое существо нападает без причины — а виноват всегда он сам."}],
	]
	var spots := [Vector3(12.2, 0, 10.5), Vector3(-12.3, 0, -5.3), Vector3(12.7, 0, -22.3)]
	for i in 3:
		var it := MemoryItem.new()
		it.visual = "orb"
		it.hidden_until_vision = true
		it.prompt = "Вспомнить"
		it.position = spots[i]
		it.enabled = false
		it.set_meta("piece", true)
		add_child(it)
		var idx := i
		it.interacted.connect(func() -> void:
			it.enabled = false
			it.queue_free()
			Sfx.play("page", -2.0)
			pieces += 1
			player_checkpoint(it.position)
			request_dialogue.emit(lines[idx], func() -> void:
				if pieces >= 3:
					_start_step(Step.KENNEL)
				else:
					_update_pieces_objective())
		)

	# Шаг 3: будка в том самом дворе (видна при Q).
	_kennel_item = MemoryItem.new()
	_kennel_item.visual = "none"
	_kennel_item.hidden_until_vision = true
	_kennel_item.prompt = "Заглянуть в будку"
	_kennel_item.radius = 3.2
	_kennel_item.position = ARENA_C + Vector3(0, 0, -7.0)
	_kennel_item.enabled = false
	add_child(_kennel_item)
	_kennel_item.interacted.connect(_on_kennel)


func player_checkpoint(pos: Vector3) -> void:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		var safe := Vector3(clampf(pos.x, -2.5, 2.5), 0.1, pos.z)
		p.set_checkpoint(safe, 0.0)


func _update_pieces_objective() -> void:
	set_objective("Куски того дня: %d/3 — они во дворах с псами (держи Q, чтобы увидеть).\nИди шагом. Палка (ПКМ) отвлечёт пса, удар (ЛКМ) оглушит." % pieces)


func _start_step(s: Step) -> void:
	step = s
	match s:
		Step.BALL:
			set_objective("Найди мяч Глеба: пройди немного вперёд — слева в заборе калитка, мяч светится во дворе.")
		Step.PIECES:
			for n in get_children():
				if n is MemoryItem and n.has_meta("piece"):
					(n as MemoryItem).enabled = true
			_update_pieces_objective()
		Step.KENNEL:
			set_objective("Ворота в конце улицы открылись. Тот самый двор… Загляни в будку телепатией (Q), не буди «Цепного».")
			var tw := create_tween()
			tw.tween_property(_arena_gate, "position:x", 3.4, 1.4).set_trans(Tween.TRANS_SINE)
			Sfx.play("chain", 0.0)
			Sfx.play("growl", -2.0)
			_kennel_item.enabled = true
			player_checkpoint(Vector3(0, 0, -20))
		Step.BOSS:
			set_objective("«Цепной» проснулся! Перед прыжком гремит цепь — отскакивай вбок. Волны лая перепрыгивай (Пробел).\nЗамани его к столбу и ударь по столбу — цепь скуёт пса. Бей, пока он скован. Стая теней — оглушай (ЛКМ).")
			boss.break_shell()
			boss.start_fight()
			for post in _posts:
				var rm: StandardMaterial3D = post.get_meta("ring_mat")
				create_tween().tween_property(rm, "emission_energy_multiplier", 3.0, 1.0)
			player_checkpoint(Vector3(0, 0, -27.5))
		Step.DONE:
			set_objective("")


func _on_kennel() -> void:
	_kennel_item.enabled = false
	Sfx.play("whimper", 0.0)
	for p in _puppies:
		p.visible = true
	request_dialogue.emit([
		{"name": "Андрей", "text": "Щенки. Трое. Она не охотилась на Глеба — она защищала своих детей."},
		{"name": "Андрей", "text": "Вот корень страха. Не собаки. Восьмилетнего мальчика никто не утешил, и он поверил: любое большое существо нападёт — а виноват будет он."},
	], func() -> void:
		show_message.emit("Корень страха найден.\nОболочка «Цепного» треснула!")
		_start_step(Step.BOSS))


func _on_post_hit(post: Node3D) -> void:
	if step != Step.BOSS:
		return
	if boss.bind_to(post):
		show_message.emit("Цепь обмоталась вокруг столба — «Цепной» скован! Бей!")
	else:
		Sfx.play("click", -4.0)
		if boss.fighting and not boss.paused:
			show_message.emit("Слишком далеко — замани «Цепного» к этому столбу, потом бей по столбу.")


func _on_boss_ready_for_words() -> void:
	get_tree().call_group("player", "release_held")
	_show_little_gleb(ARENA_C + Vector3(-2.0, 0, -4.0), PI * 0.75, false)
	request_choice.emit("Цепной", "«Ррр… Он залез ко мне. Сам виноват. Все они виноваты».", [
		"Собаки опасны. Держись от них подальше.",
		"Ты не виноват. И он не охотился на тебя — он боялся так же, как ты.",
		"Забудь. Это было давно и неважно.",
	], func(i: int) -> void:
		if i == 1:
			_victory()
		else:
			_hide_little_gleb()
			request_dialogue.emit([
				{"name": "Андрей", "text": "Нет… Это те же слова, которые он слышал всю жизнь. Страх только крепнет."},
			], func() -> void:
				boss.wrong_words()))


const DOG_REST := Vector3(1.2, 0, -6.6)  # где ляжет овчарка (от центра арены)


func _victory() -> void:
	_start_step(Step.DONE)
	boss.clear_pups()
	boss.shrink_to_dog(ARENA_C + DOG_REST)
	Sfx.play("whimper", -2.0)
	var tw := create_tween()
	tw.tween_property(env, "ambient_light_energy", 1.1, 2.5)
	tw.parallel().tween_property(env, "ambient_light_color", Color("#FFD8A0"), 2.5)
	tw.parallel().tween_property(env, "fog_density", 0.008, 2.5)
	tw.tween_interval(0.8)
	tw.tween_callback(func() -> void:
		request_dialogue.emit([
			{"name": "Андрей", "text": "Смотри, Глеб. Это просто старая овчарка. Она устала и боится за своих щенков."},
			{"name": "Глеб, 8 лет", "text": "Она… не укусит?"},
			{"name": "Андрей", "text": "Подойди. Медленно. Протяни руку и дай ей понюхать."},
		], _gleb_goes_to_dog))


## Маленький Глеб сам подходит к собаке, садится на корточки и протягивает руку.
func _gleb_goes_to_dog() -> void:
	var dog_pos := ARENA_C + DOG_REST
	var from := _little_gleb.global_position
	var stop := dog_pos + (from - dog_pos).normalized() * 0.85
	stop.y = 0.0
	_walk = {"npc": _little_gleb, "to": stop, "look": dog_pos, "done": func() -> void:
		var m := _little_gleb.get_node_or_null("Model") as HumanModel
		if m:
			m.play_state("Crouch_Idle_Loop", 0.4)
			(_little_gleb.get_node("Hips/Torso/ArmR") as Node3D).rotation.x = 1.0
			var tw := create_tween()
			tw.tween_property(m, "arm_override_r", 1.0, 0.8)
		# Собака поднимает голову и лижет руку.
		var dtw := create_tween()
		dtw.tween_interval(1.0)
		dtw.tween_callback(func() -> void:
			Sfx.play("whimper", -8.0)
			boss.lick_toward(_little_gleb.global_position + Vector3(0, 0.6, 0)))
		dtw.tween_interval(1.6)
		dtw.tween_callback(func() -> void:
			request_dialogue.emit([
				{"name": "Глеб, 8 лет", "text": "Тёплая… Она меня лизнула!"},
				{"name": "Андрей", "text": "Видишь? Ты не виноват. И она тоже."},
			], func() -> void:
				Game.flags["session2_done"] = true
				request_transition.emit("office")))}


var _walk := {}


func _process(delta: float) -> void:
	super(delta)
	if _walk.is_empty():
		return
	var npc: Node3D = _walk["npc"]
	if npc == null or not is_instance_valid(npc):
		_walk = {}
		return
	var to: Vector3 = _walk["to"] - npc.global_position
	to.y = 0.0
	var m := npc.get_node_or_null("Model") as HumanModel
	if to.length() < 0.05:
		if m:
			m.locomote(0.0, true)
		var look: Vector3 = _walk["look"]
		var d := look - npc.global_position
		npc.rotation.y = atan2(-d.x, -d.z)
		var done: Callable = _walk["done"]
		_walk = {}
		done.call()
		return
	var sp := 1.0
	npc.global_position += to.normalized() * minf(sp * delta, to.length())
	npc.rotation.y = lerp_angle(npc.rotation.y, atan2(-to.x, -to.z), clampf(delta * 8.0, 0.0, 1.0))
	if m:
		m.locomote(sp, true)


func _show_little_gleb(pos: Vector3, yaw: float, climbing: bool) -> void:
	_hide_little_gleb()
	_little_gleb = Build.humanoid(self, pos, {
		"model": "male", "child": true, "jacket": Color("#3A6A9A"), "trousers": Color("#3A3A42"), "shoes": Color("#C8C0B0"),
		"skin": Color("#F0CDB0"), "hair": Color("#6A4A2A"), "hair_style": "buzzed", "brows": Color("#5A3A22"),
	}, 1.3)
	_little_gleb.rotation.y = yaw
	var l := OmniLight3D.new()
	l.light_color = Color("#FFC27A")
	l.light_energy = 1.2
	l.omni_range = 3.0
	l.position = Vector3(0, 1.4, 0)
	_little_gleb.add_child(l)
	if climbing:
		var m := _little_gleb.get_node_or_null("Model") as HumanModel
		if m:
			for n in ["ArmL", "ArmR"]:
				(_little_gleb.get_node("Hips/Torso/" + n) as Node3D).rotation.x = 2.6
			m.arm_override_l = 1.0
			m.arm_override_r = 1.0


func _hide_little_gleb() -> void:
	if _little_gleb and is_instance_valid(_little_gleb):
		_little_gleb.queue_free()
	_little_gleb = null


func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	return c
