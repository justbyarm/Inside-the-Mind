extends Level
## Мир Софии: тёмный театр с прожекторами и тысячей глаз.

const BG := Color("#0D0A14")
const WALL := Color("#2A1A28")
const VELVET := Color("#6A1020")
const STAGE := Color("#4A2E1C")
const CURTAIN := Color("#7A0E1C")
const SILHOUETTE := Color("#0A080E")
const EYE := Color("#FFD23F")
const GOLD := Color("#B08A3A")

const HALL_X := 15.0
const HALL_Z_FRONT := -22.0
const HALL_Z_BACK := 16.0
const HALL_H := 12.0

var spotlights: Array[TheaterSpotlight] = []
var _eyes: Array[Node3D] = []
var _chandelier_light: OmniLight3D
var _t := 0.0
var _laugh_cooldown := 0.0
var _people_mat: StandardMaterial3D
var boss: SpectatorBoss

## Этапы квеста Софии.
enum Step { PAGE1, PAGE2, PAGE3, SCHOOL, FATHER, BOSS, DONE }
var step := Step.PAGE1
var _school: Node3D


func _ready() -> void:
	ambient_loop = "amb_theater"
	make_environment(BG, Color("#5A4A80"), 0.7, 0.02, 0.035)
	_build_hall()
	_build_stage()
	_build_seats()
	_build_balcony()
	_build_loges()
	_build_eyes()
	_build_chandelier()
	_build_props()
	_build_spotlights()
	_build_dim_lights()
	_build_boss()
	spawn_position = Vector3(0, 0.1, 12.0)
	spawn_yaw = 0.0


func on_player_ready(_player: Player) -> void:
	show_message.emit("Театр Софии. Не попадайся в лучи: заметив тебя, прожектор краснеет и гонится — убегай или прячься за декорацией.")
	_start_step(Step.PAGE1)


## Откуда камера влетает в театр: высоко над залом, взгляд на сцену.
func get_arrival_transform() -> Variant:
	var t := Transform3D(Basis(), Vector3(0, 10.5, -2.0))
	return t.looking_at(Vector3(0, 1.0, -13.0), Vector3.UP)


# --- Зал ----------------------------------------------------------------------

func _build_hall() -> void:
	var w := HALL_X * 2.0
	var d := HALL_Z_BACK - HALL_Z_FRONT
	var cz := (HALL_Z_BACK + HALL_Z_FRONT) / 2.0
	Build.sbox(self, Vector3(w, 0.2, d), Vector3(0, -0.1, cz), "wood", Color("#2A1A12"), true, 0.6)
	Build.sbox(self, Vector3(w, 0.2, d), Vector3(0, HALL_H + 0.1, cz), "plaster", Color("#120C14"))
	Build.sbox(self, Vector3(0.4, HALL_H, d), Vector3(-HALL_X - 0.2, HALL_H / 2, cz), "plaster", WALL)
	Build.sbox(self, Vector3(0.4, HALL_H, d), Vector3(HALL_X + 0.2, HALL_H / 2, cz), "plaster", WALL)
	Build.sbox(self, Vector3(w, HALL_H, 0.4), Vector3(0, HALL_H / 2, HALL_Z_FRONT - 0.2), "plaster", WALL)
	Build.sbox(self, Vector3(w, HALL_H, 0.4), Vector3(0, HALL_H / 2, HALL_Z_BACK + 0.2), "plaster", WALL)
	# Ковровые дорожки в проходах.
	for x in [0.0, -13.5, 13.5]:
		Build.sbox(self, Vector3(2.6 if x == 0.0 else 2.2, 0.02, 20.0), Vector3(x, 0.01, 1.0), "carpet", Color("#5A0E16"), false)
	# Пилястры и золотой пояс на стенах.
	for side in [-1.0, 1.0]:
		var z := -8.0
		while z <= 14.0:
			Build.sbox(self, Vector3(0.5, HALL_H, 0.7), Vector3(side * (HALL_X - 0.25), HALL_H / 2, z), "plaster", Color("#3A2434"))
			z += 4.4
		Build.sbox(self, Vector3(0.12, 0.18, d), Vector3(side * (HALL_X - 0.06), 3.0, cz), "gold", GOLD, false)
		Build.sbox(self, Vector3(0.12, 0.18, d), Vector3(side * (HALL_X - 0.06), 9.5, cz), "gold", GOLD, false)
		# Нижние деревянные панели.
		Build.sbox(self, Vector3(0.1, 1.2, d), Vector3(side * (HALL_X - 0.05), 0.6, cz), "wood", Color("#3A2216"), false)


func _build_stage() -> void:
	# Сцена и закулисье — одна приподнятая платформа.
	Build.sbox(self, Vector3(HALL_X * 2.0, 1.2, 10.0), Vector3(0, 0.6, -17.0), "wood", STAGE, true, 0.5)
	Build.sbox(self, Vector3(22.0, 0.15, 0.3), Vector3(0, 1.2, -12.05), "gold", GOLD, false)
	# Ступени.
	for x in [-6.0, 0.0, 6.0]:
		Build.sbox(self, Vector3(2.4, 0.4, 0.6), Vector3(x, 0.2, -10.7), "wood", STAGE)
		Build.sbox(self, Vector3(2.4, 0.8, 0.6), Vector3(x, 0.4, -11.3), "wood", STAGE)
	# Портал сцены (арка) с золотой отделкой.
	Build.sbox(self, Vector3(2.0, HALL_H, 1.0), Vector3(-12.0, HALL_H / 2, -12.3), "plaster", Color("#2E1C2A"))
	Build.sbox(self, Vector3(2.0, HALL_H, 1.0), Vector3(12.0, HALL_H / 2, -12.3), "plaster", Color("#2E1C2A"))
	Build.sbox(self, Vector3(26.0, 3.0, 1.0), Vector3(0, HALL_H - 1.5, -12.3), "plaster", Color("#2E1C2A"))
	for x in [-10.95, 10.95]:
		Build.sbox(self, Vector3(0.12, HALL_H - 3.0, 0.12), Vector3(x, (HALL_H - 3.0) / 2.0, -11.78), "gold", GOLD, false)
	Build.sbox(self, Vector3(22.0, 0.15, 0.12), Vector3(0, HALL_H - 3.0, -11.78), "gold", GOLD, false)
	# Ламбрекен — верхний занавес.
	_curtain(Vector3(0, HALL_H - 3.8, -12.6), 21.5, 1.8, false)
	# Боковые раздвинутые занавесы.
	_curtain(Vector3(-9.3, 1.2, -12.7), 3.0, HALL_H - 4.5, true)
	_curtain(Vector3(9.3, 1.2, -12.7), 3.0, HALL_H - 4.5, true)
	# Задник сцены с проходами по бокам в закулисье.
	_curtain(Vector3(0, 1.2, -18.0), 18.0, HALL_H - 1.2, true)
	Build.box(self, Vector3(18.0, HALL_H - 1.2, 0.3), Vector3(0, 1.2 + (HALL_H - 1.2) / 2, -18.25), CURTAIN.darkened(0.6))
	# Кулисы.
	for side in [-1.0, 1.0]:
		var c := Build.box(self, Vector3(2.5, 8.0, 0.3), Vector3(side * 13.0, 5.2, -15.5), CURTAIN)
		c.rotation.y = PI / 2
	# Рампа.
	for i in 11:
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		Build.mesh(self, sm, Vector3(-10.0 + i * 2.0, 1.25, -12.1), Build.glow_mat(Color("#FFB070"), 2.5))
	# Пюпитр сбоку сцены.
	Build.sbox(self, Vector3(0.6, 1.2, 0.4), Vector3(7.5, 1.8, -14.5), "wood", Color("#3A2414"))
	Build.sbox(self, Vector3(0.7, 0.05, 0.5), Vector3(7.5, 2.43, -14.45), "wood", Color("#3A2414"), false)


## Занавес со складками: ряд вертикальных цилиндров. collide — с коллизией (для низа).
func _curtain(base: Vector3, width: float, height: float, from_floor: bool) -> void:
	var m := Build.surface("velvet", CURTAIN, 0.5)
	var fold := CylinderMesh.new()
	fold.top_radius = 0.22
	fold.bottom_radius = 0.26
	fold.height = height
	fold.radial_segments = 10
	var n := int(width / 0.38)
	var transforms := []
	for i in n:
		var x := base.x - width / 2.0 + (i + 0.5) * width / n
		var zoff := sin(i * 1.7) * 0.08
		var y := base.y + height / 2.0 if from_floor else base.y
		transforms.append(Transform3D(Basis(), Vector3(x, y, base.z + zoff)))
	Build.multimesh(self, fold, transforms, m)


func _build_seats() -> void:
	# Одно кресло: сиденье, спинка, подлокотники — объединены в одну сетку.
	var seat := BoxMesh.new()
	seat.size = Vector3(0.7, 0.18, 0.6)
	var back := BoxMesh.new()
	back.size = Vector3(0.7, 0.75, 0.14)
	var arm := BoxMesh.new()
	arm.size = Vector3(0.08, 0.3, 0.55)
	var chair := Build.merged([
		[seat, Transform3D(Basis(), Vector3(0, 0.45, 0))],
		[back, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.85, 0.3))],
		[arm, Transform3D(Basis(), Vector3(-0.38, 0.6, 0))],
		[arm, Transform3D(Basis(), Vector3(0.38, 0.6, 0))],
	])
	# Сидящий зритель-силуэт.
	var torso := CapsuleMesh.new()
	torso.radius = 0.22
	torso.height = 0.75
	var shoulders := CapsuleMesh.new()
	shoulders.radius = 0.1
	shoulders.height = 0.55
	var head := SphereMesh.new()
	head.radius = 0.13
	head.height = 0.3
	var thigh := CapsuleMesh.new()
	thigh.radius = 0.09
	thigh.height = 0.5
	var person := Build.merged([
		[torso, Transform3D(Basis(), Vector3(0, 0.88, 0.08))],
		[shoulders, Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0, 1.12, 0.08))],
		[head, Transform3D(Basis(), Vector3(0, 1.42, 0.04))],
		[thigh, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.12, 0.58, -0.12))],
		[thigh, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.12, 0.58, -0.12))],
	])
	var seats := []
	var people := []
	var z := -7.0
	var row := 0
	while z <= 8.0:
		for side in [-1.0, 1.0]:
			var cx: float = side * 7.0
			# Невидимая коллизия ряда.
			var body := StaticBody3D.new()
			body.position = Vector3(cx, 0.55, z)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(9.6, 1.1, 0.9)
			cs.shape = bs
			body.add_child(cs)
			add_child(body)
			var x := cx - 4.4
			var k := 0
			while x <= cx + 4.4:
				seats.append(Transform3D(Basis(), Vector3(x, 0, z)))
				var is_dad_seat := Vector2(x, z).distance_to(Vector2(FATHER_SEAT.x, FATHER_SEAT.z)) < 0.3
				if fmod(absf(x * 3.7 + z * 1.3 + row), 5.0) > 1.0 and not is_dad_seat:
					var tilt := Basis(Vector3.UP, sin(k * 2.3 + row) * 0.15) * Basis(Vector3.RIGHT, sin(k * 1.1) * 0.06)
					people.append(Transform3D(tilt, Vector3(x, 0, z)))
				x += 0.8
				k += 1
		z += 2.5
		row += 1
	Build.multimesh(self, chair, seats, Build.surface("velvet", VELVET, 0.4))
	var pm := Build.mat(SILHOUETTE, Color.BLACK, 0.0, 1.0)
	pm.rim_enabled = true
	pm.rim = 0.5
	pm.rim_tint = 0.2
	_people_mat = pm
	Build.multimesh(self, person, people, pm)


func _build_balcony() -> void:
	Build.sbox(self, Vector3(HALL_X * 2.0, 0.5, 4.5), Vector3(0, 5.0, HALL_Z_BACK - 2.25), "wood", Color("#2A1810"))
	Build.sbox(self, Vector3(HALL_X * 2.0, 1.0, 0.25), Vector3(0, 5.75, HALL_Z_BACK - 4.5), "velvet", VELVET)
	Build.sbox(self, Vector3(HALL_X * 2.0, 0.12, 0.35), Vector3(0, 6.3, HALL_Z_BACK - 4.5), "gold", GOLD, false)
	for x in [-10.0, -4.0, 4.0, 10.0]:
		Build.sbox(self, Vector3(0.6, 4.75, 0.6), Vector3(x, 2.375, HALL_Z_BACK - 4.6), "plaster", Color("#3A2434"))
		Build.sbox(self, Vector3(0.8, 0.2, 0.8), Vector3(x, 4.7, HALL_Z_BACK - 4.6), "gold", GOLD, false)


func _build_loges() -> void:
	# Ложи на боковых стенах.
	var pm := Build.mat(SILHOUETTE)
	var head := SphereMesh.new()
	head.radius = 0.14
	head.height = 0.3
	var body := CapsuleMesh.new()
	body.radius = 0.22
	body.height = 0.7
	for side in [-1.0, 1.0]:
		for z in [-6.0, 1.0, 8.0]:
			var x: float = side * (HALL_X - 1.0)
			Build.sbox(self, Vector3(2.0, 0.3, 3.0), Vector3(x, 4.5, z), "wood", Color("#2A1810"), false)
			Build.sbox(self, Vector3(0.2, 0.9, 3.0), Vector3(x - side * 1.0, 5.1, z), "velvet", VELVET, false)
			Build.sbox(self, Vector3(0.24, 0.1, 3.1), Vector3(x - side * 1.0, 5.6, z), "gold", GOLD, false)
			for dz in [-0.7, 0.7]:
				Build.mesh(self, body, Vector3(x, 5.05, z + dz), pm)
				Build.mesh(self, head, Vector3(x - side * 0.05, 5.6, z + dz), pm)


func _build_eyes() -> void:
	var white := Build.glow_mat(EYE, 4.0)
	var pupil := Build.mat(Color.BLACK)
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.16
	eye_mesh.height = 0.2
	var pupil_mesh := SphereMesh.new()
	pupil_mesh.radius = 0.07
	pupil_mesh.height = 0.08
	var spots: Array[Transform3D] = []
	for i in 9:
		var z := -10.0 + i * 3.0
		var y := 6.0 + fmod(i * 2.3, 3.0)
		spots.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-HALL_X + 0.05, y, z)))
		spots.append(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(HALL_X - 0.05, y + 0.7, z + 1.2)))
	for i in 6:
		spots.append(Transform3D(Basis(Vector3.UP, PI), Vector3(-12.5 + i * 5.0, 8.5 + fmod(i * 1.7, 2.0), HALL_Z_BACK - 0.05)))
	for t in spots:
		var pair := Node3D.new()
		pair.transform = t
		add_child(pair)
		for dx in [-0.25, 0.25]:
			var e := Build.mesh(pair, eye_mesh, Vector3(dx, 0, 0), white)
			e.scale = Vector3(1.0, 0.6, 1.0)
			Build.mesh(pair, pupil_mesh, Vector3(dx, 0, 0.08), pupil)
		_eyes.append(pair)


func _build_chandelier() -> void:
	var root := Node3D.new()
	root.position = Vector3(0, HALL_H - 2.5, 0)
	add_child(root)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.6
	ring.outer_radius = 1.75
	Build.mesh(root, ring, Vector3.ZERO, Build.surface("gold", GOLD))
	var ring2 := TorusMesh.new()
	ring2.inner_radius = 0.9
	ring2.outer_radius = 1.0
	Build.mesh(root, ring2, Vector3(0, -0.6, 0), Build.surface("gold", GOLD))
	var chain := CylinderMesh.new()
	chain.top_radius = 0.04
	chain.bottom_radius = 0.04
	chain.height = 2.5
	Build.mesh(root, chain, Vector3(0, 1.25, 0), Build.surface("metal", Color("#3A3020")))
	var bulb := SphereMesh.new()
	bulb.radius = 0.09
	bulb.height = 0.18
	var bm := Build.glow_mat(Color("#FFB868"), 3.0)
	for i in 12:
		var a := i * TAU / 12.0
		Build.mesh(root, bulb, Vector3(cos(a) * 1.68, 0.15, sin(a) * 1.68), bm)
	for i in 6:
		var a := i * TAU / 6.0
		Build.mesh(root, bulb, Vector3(cos(a) * 0.95, -0.45, sin(a) * 0.95), bm)
	_chandelier_light = OmniLight3D.new()
	_chandelier_light.light_color = Color("#FFB868")
	_chandelier_light.light_energy = 1.2
	_chandelier_light.omni_range = 18.0
	_chandelier_light.shadow_enabled = true
	_chandelier_light.position.y = -0.5
	root.add_child(_chandelier_light)


func _build_props() -> void:
	var crate := Color("#5A4430")
	var screen := Color("#3A2A3E")
	var column := Color("#4A3A4E")
	# Центральный проход.
	_prop(Vector3(1.2, 1.2, 1.2), Vector3(0, 0.6, 5.0), crate, "wood")
	_prop(Vector3(2.0, 2.2, 0.3), Vector3(0.5, 1.1, -2.0), screen, "fabric", 12.0)
	_prop(Vector3(1.2, 1.2, 1.2), Vector3(-0.5, 0.6, -8.5), crate, "wood")
	# Боковые проходы.
	_prop(Vector3(0.8, 3.0, 0.8), Vector3(-13.5, 1.5, 2.0), column, "plaster", 15.0)
	_prop(Vector3(2.0, 2.2, 0.3), Vector3(13.5, 1.1, -4.0), screen, "fabric", 12.0)
	_prop(Vector3(1.2, 1.2, 1.2), Vector3(13.0, 0.6, 7.0), crate, "wood")
	_prop(Vector3(1.2, 1.2, 1.2), Vector3(-13.0, 0.6, 10.0), crate, "wood")
	# На сцене.
	_prop(Vector3(2.0, 2.2, 0.3), Vector3(-4.0, 2.3, -14.0), screen, "fabric", 12.0)
	_prop(Vector3(0.8, 3.0, 0.8), Vector3(5.0, 2.7, -15.0), column, "plaster", 15.0)
	_prop(Vector3(1.2, 1.2, 1.2), Vector3(-12.0, 1.8, -12.8), crate, "wood")
	_prop(Vector3(1.2, 1.2, 1.2), Vector3(9.0, 1.8, -20.0), crate, "wood")


func _prop(size: Vector3, pos: Vector3, color: Color, kind: String, mass := 8.0) -> void:
	var b := Build.prop(self, size, pos, color, mass)
	for c in b.get_children():
		if c is MeshInstance3D:
			var m: StandardMaterial3D = Build.surface(kind, color).duplicate()
			(c as MeshInstance3D).material_override = m
			b.set_meta("material", m)


func _build_spotlights() -> void:
	var specs := [
		{"pos": Vector3(-8, 10.8, 6), "center": Vector3(-7, 0, -1), "radius": Vector2(3.5, 6), "speed": 0.3, "phase": 0.0},
		{"pos": Vector3(8, 10.8, 6), "center": Vector3(7, 0, -1), "radius": Vector2(3.5, 6), "speed": 0.27, "phase": 2.0},
		{"pos": Vector3(0, 10.8, -6), "center": Vector3(0, 1.2, -15), "radius": Vector2(9, 2.5), "speed": 0.33, "phase": 1.0},
		{"pos": Vector3(0, 10.8, 8), "center": Vector3(0, 0, 4), "radius": Vector2(9, 2.5), "speed": 0.24, "phase": 3.5},
		{"pos": Vector3(-12, 10.8, -2), "center": Vector3(-12.5, 0, 2), "radius": Vector2(1.5, 9), "speed": 0.28, "phase": 0.7},
		{"pos": Vector3(12, 10.8, -2), "center": Vector3(12.5, 0, 2), "radius": Vector2(1.5, 9), "speed": 0.26, "phase": 2.6},
	]

	for s in specs:
		var sp := TheaterSpotlight.new()
		sp.center = s.center
		sp.radius = s.radius
		sp.speed = s.speed
		sp.phase = s.phase
		sp.position = s.pos
		add_child(sp)
		sp.locked_on.connect(_on_spot_locked)
		spotlights.append(sp)
		# Ферма, на которой висит прожектор.
		Build.sbox(self, Vector3(1.2, 0.15, 1.2), s.pos + Vector3(0, 0.6, 0), "metal", Color("#1A1A1E"), false)


func _on_spot_locked(spot: TheaterSpotlight) -> void:
	Sfx.play_at("spot_alarm", spot.global_position, self, 4.0)
	if _laugh_cooldown <= 0.0:
		_laugh_cooldown = 3.0
		Sfx.play("laugh", -3.0, 0.1)


func any_spot_locked() -> bool:
	for s in spotlights:
		if s.locked:
			return true
	return false


# --- Квест: страницы речи, воспоминание, папа, Зритель -------------------------

const PAGES := [
	{
		"pos": Vector3(-13.5, 0.0, 14.5),
		"hint": "Первая страница где-то рядом — в тёмном углу под балконом.",
		"lines": [
			{"name": "Страница 1/3", "text": "«Уважаемые коллеги, сегодня я расскажу о…»\nФраза зачёркнута и переписана двадцать раз. На полях мелко: «Не перепутай слова. Не перепутай. Не перепутай»."},
			{"name": "Андрей", "text": "Она боится не доклада. Она боится одной ошибки — так, будто ошибка уничтожит всё. Дальше — к сцене."},
		],
	},
	{
		"pos": Vector3(-13.0, 1.2, -20.5),
		"hint": "Следующая страница — за кулисами слева от сцены.",
		"lines": [
			{"name": "Страница 2/3", "text": "«…результаты эксперимента показывают…»\nА поверх строк — неровный детский почерк: «В лесу родилась ёлочка, в лесу она… она…»"},
			{"name": "Андрей", "text": "Детское стихотворение посреди научного доклада. И оно оборвано на полуслове. Что-то случилось с этой девочкой на сцене."},
		],
	},
	{
		"pos": Vector3(7.0, 1.2, -21.0),
		"hint": "Последняя страница — за задником сцены, справа.",
		"lines": [
			{"name": "Страница 3/3", "text": "«Спасибо за внимание».\nНиже, во всю страницу, красным: «СТЫДОБИЩЕ»."},
			{"name": "Андрей", "text": "Это не её слово. Его сказал ей кто-то другой, очень давно. Слышишь? На сцене… детские голоса."},
		],
	},
]


func _start_step(s: int) -> void:
	step = s
	match s:
		Step.PAGE1, Step.PAGE2, Step.PAGE3:
			var data: Dictionary = PAGES[s]
			var page := MemoryItem.new()
			page.prompt = "Прочитать страницу речи"
			page.position = data.pos
			add_child(page)
			page.interacted.connect(_on_page_taken.bind(page, s))
			set_objective("Страницы речи Софии: %d/3 — держи Q, чтобы увидеть.\n%s" % [s, data.hint])
		Step.SCHOOL:
			_build_school_stage()
			set_objective("На большой сцене появилась маленькая сцена школьного актового зала. Поднимись к ней.")
		Step.FATHER:
			_build_father()
			set_objective("Тогда в зале смеялись не все. Найди того, кто не смеялся (Q).")
		Step.BOSS:
			set_objective("Зритель проснулся и носится по залу. Целься в него и бей телепатией (ЛКМ), уворачивайся от смешков, прячься от лучей.")
			boss.break_shell()
			boss.start_fight()
			for sp in spotlights:
				sp.aggression = 1.4
		Step.DONE:
			set_objective("")


func _on_page_taken(page: MemoryItem, index: int) -> void:
	page.enabled = false
	Sfx.play("page", -2.0)
	page.queue_free()
	Game.add_page()
	request_dialogue.emit(PAGES[index].lines, func() -> void: _start_step(index + 1))


const RISER_H := 0.2


func _build_school_stage() -> void:
	Sfx.play("memory", -2.0)
	_school = Node3D.new()
	_school.position = Vector3(0, 1.2, -15.2)
	add_child(_school)
	# Маленькая сцена актового зала: доски, бумажные снежинки, гирлянда.
	Build.sbox(_school, Vector3(4.0, RISER_H, 1.8), Vector3(0, RISER_H / 2, -0.6), "wood", Color("#8A6A4A"), true)
	# Убираем с этого места всё, что игрок мог сюда закинуть телекинезом.
	for n in get_tree().get_nodes_in_group("movable"):
		var b := n as RigidBody3D
		if b and Vector2(b.global_position.x, b.global_position.z).distance_to(Vector2(_school.global_position.x, _school.global_position.z)) < 3.5:
			b.global_position = Vector3(signf(b.global_position.x + 0.01) * 6.0, 1.9, -16.0)
			b.linear_velocity = Vector3.ZERO
	Build.sbox(_school, Vector3(4.0, 2.4, 0.1), Vector3(0, 1.55, -1.45), "plaster", Color("#3A5A8A"), false)
	var flake := Build.glow_mat(Color("#E8F0FF"), 1.2)
	for i in 9:
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.04
		var f := Build.mesh(_school, sm, Vector3(-1.7 + i * 0.42, 2.2 + sin(i * 1.3) * 0.25, -1.38), flake)
		f.rotation.x = PI / 2
	var ml := OmniLight3D.new()
	ml.light_color = Color("#FFE2B0")
	ml.light_energy = 2.0
	ml.omni_range = 6.0
	ml.position = Vector3(0, 2.6, 0.2)
	_school.add_child(ml)
	# Маленькая Соня.
	var sonya := Build.humanoid(_school, Vector3(0, RISER_H, -0.4), {
		"model": "female", "child": true, "jacket": Color("#C83A4A"), "trousers": Color("#C83A4A"), "shoes": Color("#1A1416"),
		"skin": Color("#F0CDB0"), "hair": Color("#0E0B0C"), "hair_style": "long", "brows": Color("#1A1210"),
		"shirt": Color("#FFFFFF"), "lips": Color("#D08A88"),
	}, 1.3)
	sonya.rotation.y = PI
	var hips := sonya.get_node("Hips") as Node3D
	(hips.get_node("Torso/Head") as Node3D).rotation.x = 0.35
	# Одноклассники на маленьких стульчиках и учительница.
	for i in 6:
		var x := -2.0 + i * 0.8
		var kid := Build.humanoid(_school, Vector3(x, 0, 1.4), {"jacket": SILHOUETTE, "trousers": SILHOUETTE, "skin": Color("#1A141C"), "hair": SILHOUETTE}, 1.0)
		Build.pose_seated(kid)
		# Маленький стульчик под ребёнком.
		var hy: float = (kid.get_node("Hips") as Node3D).position.y
		Build.sbox(_school, Vector3(0.36, 0.04, 0.34), Vector3(x, hy - 0.06, 1.42), "wood", Color("#5A3A22"), false)
		Build.sbox(_school, Vector3(0.36, 0.34, 0.04), Vector3(x, hy + 0.12, 1.6), "wood", Color("#5A3A22"), false)
		for lx in [-0.15, 0.15]:
			for lz in [-0.14, 0.14]:
				Build.sbox(_school, Vector3(0.035, hy - 0.08, 0.035), Vector3(x + lx, (hy - 0.08) / 2, 1.42 + lz), "wood", Color("#3A2414"), false)
	var teacher := Build.humanoid(_school, Vector3(2.6, 0, 0.2), {"jacket": Color("#1A141C"), "trousers": Color("#1A141C"), "skin": Color("#1A141C"), "hair": Color("#1A141C")}, 1.75)
	teacher.rotation.y = PI / 2 + 0.4
	var it := MemoryItem.new()
	it.hidden_until_vision = false
	it.visual = "none"
	it.prompt = "Вспомнить вместе с Соней"
	it.radius = 3.2
	it.position = Vector3(0, 0, 0.6)
	_school.add_child(it)
	it.interacted.connect(func() -> void:
		it.enabled = false
		Sfx.play("memory", -4.0)
		request_dialogue.emit([
			{"name": "Соня, 10 лет", "text": "«В лесу родилась ёлочка, в лесу она росла… Зимой и летом… зимой… она…»"},
			{"name": "Класс", "text": "Ха-ха-ха! Забыла! Соня забыла!"},
			{"name": "Учительница", "text": "Стыдобище. Садись, Сонечка. Опозорила весь класс перед родителями."},
			{"name": "Андрей", "text": "Вот откуда это слово. С тех пор любая сцена для неё — тот самый зал, где все ждут, когда она ошибётся."},
			{"name": "Андрей", "text": "Но в зале тогда сидели не только одноклассники. Кто-то ещё был там. Нужно найти его."},
		], func() -> void:
			Sfx.play("laugh", -6.0)
			_start_step(Step.FATHER))
	)


const FATHER_SEAT := Vector3(-3.4, 0.0, 3.0)  # крайнее кресло ряда у прохода (кресла стоят через 0.8 м)


func _build_father() -> void:
	# Папа сидит в зале среди тёмных силуэтов. В телепатическом зрении он светится тёплым светом.
	var pos := FATHER_SEAT
	var dad := Build.humanoid(self, pos, {"model": "male", "jacket": SILHOUETTE, "trousers": SILHOUETTE, "shoes": SILHOUETTE,
		"skin": Color("#2A2026"), "hair": Color("#120E12"), "hair_style": "short", "brows": Color("#120E12")}, 1.8)
	Build.pose_seated(dad)
	dad.set_meta("glow", true)
	var glow := OmniLight3D.new()
	glow.light_color = Color("#FFC98A")
	glow.light_energy = 0.0
	glow.omni_range = 3.5
	glow.position = Vector3(0, 1.3, 0)
	dad.add_child(glow)
	var it := MemoryItem.new()
	it.visual = "none"
	it.prompt = "Посмотреть на него внимательно"
	it.radius = 2.6
	it.position = pos + Vector3(1.2, 0, 0)
	add_child(it)
	set_meta("father_glow", glow)
	it.interacted.connect(func() -> void:
		it.enabled = false
		glow.light_energy = 2.5
		Sfx.play("memory", -2.0)
		request_dialogue.emit([
			{"name": "Папа", "text": "Сонька! Молодец! Я всё слышал, каждое слово! Ты у меня самая смелая!"},
			{"name": "Андрей", "text": "Он хлопал громче всех. А Соня запомнила только смех — и забыла его."},
			{"name": "Андрей", "text": "Вот корень её страха. Не сцена и не публика — стыд. Страх, что одна ошибка перечеркнёт всё."},
		], func() -> void:
			show_message.emit("Корень страха найден.\nОболочка Зрителя треснула!")
			_start_step(Step.BOSS))
	)


func _build_boss() -> void:
	boss = SpectatorBoss.new()
	boss.position = Vector3(0, 7.6, 13.6)
	add_child(boss)
	boss.fed_by_attack.connect(func() -> void:
		show_message.emit("Страх нельзя победить, не поняв его.\nКаждый удар только кормит Зрителя."))
	boss.ready_for_words.connect(_on_boss_ready_for_words)


func _on_boss_ready_for_words() -> void:
	get_tree().call_group("smeshki", "queue_free")
	request_choice.emit("Зритель", "«Сейчас ты ошибёшься. И все увидят. Все будут смеяться — как тогда».", [
		"Просто не обращай на них внимания.",
		"Ошибка — не позор. Тебя пришли слушать, а не ловить.",
		"Ты должна быть идеальной — тогда никто не засмеётся.",
	], func(i: int) -> void:
		if i == 1:
			_victory()
		else:
			Sfx.play("laugh", 0.0)
			show_message.emit("Зритель хохочет — эти слова только кормят страх.")
			boss.wrong_words())


func _victory() -> void:
	_start_step(Step.DONE)
	boss.dissolve()
	Sfx.play("applause", 0.0)
	for sp in spotlights:
		sp.aggression = 0.5
		sp.release_after_respawn()
		sp.light.light_color = Color("#FFE2B0")
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		_people_mat.albedo_color = SILHOUETTE.lerp(Color("#B08A70"), v)
		_people_mat.rim = lerpf(0.5, 0.2, v), 0.0, 1.0, 2.0)
	tw.parallel().tween_property(env, "ambient_light_energy", 1.6, 2.0)
	tw.parallel().tween_property(env, "ambient_light_color", Color("#FFD8A0"), 2.0)
	tw.tween_interval(1.2)
	tw.tween_callback(func() -> void:
		request_dialogue.emit([
			{"name": "Соня, 10 лет", "text": "Можно… я попробую ещё раз?"},
			{"name": "Андрей", "text": "Конечно. Мы все тебя слушаем."},
			{"name": "Соня, 10 лет", "text": "«В лесу родилась ёлочка, в лесу она росла. Зимой и летом стройная, зелёная была!»"},
			{"name": "Зал", "text": "Аплодисменты. Тёплые, настоящие."},
		], func() -> void:
			Sfx.play("applause", -4.0)
			Game.flags["session1_done"] = true
			request_transition.emit("office")))


func _build_dim_lights() -> void:
	for x in [-14.0, 14.0]:
		Build.box(self, Vector3(0.8, 0.3, 0.05), Vector3(x * 0.95, 3.0, HALL_Z_BACK - 0.1), Color("#1E6B3A"), false)
		var sign_m := Build.glow_mat(Color("#2AFF6A"), 2.0)
		var q := QuadMesh.new()
		q.size = Vector2(0.7, 0.22)
		var s := Build.mesh(self, q, Vector3(x * 0.95, 3.0, HALL_Z_BACK - 0.13), sign_m)
		s.rotation.y = PI
		var l := OmniLight3D.new()
		l.light_color = Color("#3AFF7A")
		l.light_energy = 0.5
		l.omni_range = 5.0
		l.position = Vector3(x * 0.95, 3.0, HALL_Z_BACK - 0.6)
		add_child(l)
	for z in [-4.0, 6.0]:
		var hall_light := OmniLight3D.new()
		hall_light.light_color = Color("#6A5AA0")
		hall_light.light_energy = 0.7
		hall_light.omni_range = 16.0
		hall_light.position = Vector3(0, 7.0, z)
		add_child(hall_light)
	var stage_glow := OmniLight3D.new()
	stage_glow.light_color = Color("#FF9A5A")
	stage_glow.light_energy = 1.0
	stage_glow.omni_range = 9.0
	stage_glow.position = Vector3(0, 2.5, -12.5)
	add_child(stage_glow)
	# Тусклый свет в закулисье, чтобы там можно было ориентироваться.
	for x in [-12.0, 10.0]:
		var bl := OmniLight3D.new()
		bl.light_color = Color("#7A5AA0")
		bl.light_energy = 0.6
		bl.omni_range = 7.0
		bl.position = Vector3(x, 4.0, -20.0)
		add_child(bl)


func _process(delta: float) -> void:
	super._process(delta)
	_t += delta
	_laugh_cooldown -= delta
	var alarm := any_spot_locked()
	# Глаза на стенах моргают; когда героя заметили — широко открыты.
	for i in _eyes.size():
		var ph := fmod(_t * 0.6 + i * 0.37, 4.0)
		var open := 0.15 if ph < 0.15 and not alarm else (1.35 if alarm else 1.0)
		_eyes[i].scale.y = lerpf(_eyes[i].scale.y, open, clampf(delta * 20.0, 0.0, 1.0))
	# Папа светится тёплым светом в телепатическом зрении.
	if has_meta("father_glow") and step == Step.FATHER:
		var g: OmniLight3D = get_meta("father_glow")
		g.light_energy = lerpf(g.light_energy, 2.5 if Game.vision_active else 0.0, clampf(delta * 6.0, 0.0, 1.0))
	# Люстра мерцает.
	if _chandelier_light != null:
		_chandelier_light.light_energy = 1.1 + sin(_t * 13.0) * 0.06 + (sin(_t * 0.7) * 0.5 + 0.5) * 0.2 - (0.6 if alarm else 0.0)
