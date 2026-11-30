class_name Build
## Помощники для сборки уровней из простых форм.


static func mat(color: Color, emission := Color.BLACK, energy := 0.0, roughness := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


static func glow_mat(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


## Неподвижный блок с коллизией (стены, пол, мебель).
static func box(parent: Node, size: Vector3, pos: Vector3, color: Color, collide := true) -> Node3D:
	var root: Node3D
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		root = body
	else:
		root = Node3D.new()
	root.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(color)
	root.add_child(mi)
	parent.add_child(root)
	return root


static func mesh(parent: Node, m: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = material
	parent.add_child(mi)
	return mi


## Простая фигура человека: тело-капсула и голова-шар.
static func person(parent: Node, pos: Vector3, body_color: Color, head_color: Color, height := 1.8) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	var s := height / 1.8
	var cm := CapsuleMesh.new()
	cm.radius = 0.33 * s
	cm.height = 1.35 * s
	mesh(root, cm, Vector3(0, 0.72 * s, 0), mat(body_color))
	var sm := SphereMesh.new()
	sm.radius = 0.21 * s
	sm.height = 0.42 * s
	mesh(root, sm, Vector3(0, 1.6 * s, 0), mat(head_color))
	parent.add_child(root)
	return root


## Подвижный предмет, который можно двигать телекинезом.
static func prop(parent: Node, size: Vector3, pos: Vector3, color: Color, mass := 8.0) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.position = pos
	body.mass = mass
	body.collision_layer = 1
	body.collision_mask = 1 | 2
	body.add_to_group("movable")
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := mat(color)
	mi.material_override = m
	body.add_child(mi)
	body.set_meta("material", m)
	parent.add_child(body)
	return body


static func set_highlight(body: Node, on: bool) -> void:
	if body == null or not is_instance_valid(body) or not body.has_meta("material"):
		return
	var m: StandardMaterial3D = body.get_meta("material")
	m.emission_enabled = on
	m.emission = Game.RED
	m.emission_energy_multiplier = 1.6


# --- Материалы с процедурными текстурами ----------------------------------------

static var _mat_cache := {}


static func _noise_tex(freq: Vector2, seed_val: int, normal: bool, ramp: Gradient = null, fractal_octaves := 4) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_val
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.02
	n.fractal_octaves = fractal_octaves
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = n
	if normal:
		tex.as_normal_map = true
		tex.bump_strength = 6.0
	elif ramp != null:
		tex.color_ramp = ramp
	# Растяжение шума: волокна дерева, складки ткани.
	n.frequency = 0.02
	tex.set_meta("freq", freq)
	return tex


## Материал с фактурой. kind: wood, velvet, fabric, plaster, carpet, metal, gold.
static func surface(kind: String, color: Color, scale := 1.0) -> StandardMaterial3D:
	var key := "%s_%s_%.2f" % [kind, color.to_html(), scale]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	var g := Gradient.new()
	var uv := Vector3.ONE * 0.25 / scale
	match kind:
		"wood":
			g.set_color(0, color.darkened(0.35))
			g.set_color(1, color.lightened(0.12))
			uv = Vector3(0.08, 0.6, 0.6) / scale
			m.roughness = 0.55
		"velvet":
			g.set_color(0, color.darkened(0.3))
			g.set_color(1, color.lightened(0.05))
			m.roughness = 0.95
			m.rim_enabled = true
			m.rim = 0.7
			m.rim_tint = 0.6
			uv = Vector3.ONE * 0.6 / scale
		"fabric":
			g.set_color(0, color.darkened(0.45))
			g.set_color(1, color.lightened(0.08))
			m.roughness = 0.9
			m.rim_enabled = true
			m.rim = 0.4
			uv = Vector3(2.2, 0.05, 2.2) / scale
		"plaster":
			g.set_color(0, color.darkened(0.12))
			g.set_color(1, color.lightened(0.06))
			m.roughness = 0.85
			uv = Vector3.ONE * 0.15 / scale
		"carpet":
			g.set_color(0, color.darkened(0.25))
			g.set_color(1, color.lightened(0.05))
			m.roughness = 1.0
			uv = Vector3.ONE * 1.2 / scale
		"metal":
			g.set_color(0, color.darkened(0.2))
			g.set_color(1, color.lightened(0.1))
			m.roughness = 0.35
			m.metallic = 0.85
		"gold":
			g.set_color(0, color.darkened(0.3))
			g.set_color(1, color.lightened(0.15))
			m.roughness = 0.3
			m.metallic = 1.0
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = 0.15
		_:
			g.set_color(0, color.darkened(0.2))
			g.set_color(1, color)
	m.albedo_texture = _noise_tex(Vector2.ONE, hash(kind) % 1000, false, g)
	m.normal_enabled = true
	m.normal_texture = _noise_tex(Vector2.ONE, hash(kind) % 1000 + 7, true)
	m.normal_scale = 0.6
	m.uv1_scale = uv
	_apply_photo_textures(m, kind, color, scale)
	_mat_cache[key] = m
	return m


## Фотореалистичные PBR-текстуры Poly Haven (папка textures/), если они есть в проекте.
## Цвет из кода сохраняется: текстура подкрашивается так, чтобы её средний цвет стал нужным.
## [папка, файл цвета, средний цвет текстуры (sRGB), ширина образца в метрах, сила нормалей]
const PHOTO := {
	"wood": ["wood_floor", "albedo.jpg", Color(0.50, 0.375, 0.26), 1.7, 1.0],
	"dark_wood": ["dark_wood", "albedo.jpg", Color(0.365, 0.167, 0.093), 2.0, 1.0],
	"plaster": ["plastered_wall_05", "albedo.jpg", Color(0.271, 0.284, 0.302), 2.0, 0.8],
	"carpet": ["dirty_carpet", "albedo_gray.jpg", Color(0.488, 0.488, 0.488), 1.2, 0.8],
	"velvet": ["quatrefoil_jacquard_fabric", "albedo_gray.jpg", Color(0.5, 0.5, 0.5), 0.6, 0.7],
	"fabric": ["quatrefoil_jacquard_fabric", "albedo_gray.jpg", Color(0.5, 0.5, 0.5), 0.6, 0.7],
}


static var _photo_cache := {}


## Загружает текстуру: через импорт Godot, а если редактор ещё не импортировал файл —
## прямо с диска (так текстуры работают сразу, без перезапуска редактора).
static func _photo_tex(path: String) -> Texture2D:
	if _photo_cache.has(path):
		return _photo_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	if tex == null:
		push_warning("Нет текстуры: " + path)
	_photo_cache[path] = tex
	return tex


static func _apply_photo_textures(m: StandardMaterial3D, kind: String, color: Color, scale: float) -> void:
	var k := kind
	if kind == "wood" and color.get_luminance() < 0.14:
		k = "dark_wood"
	if not PHOTO.has(k):
		return
	var info: Array = PHOTO[k]
	var dir := "res://textures/%s/" % info[0]
	var albedo := _photo_tex(dir + info[1])
	if albedo == null:
		return
	var avg: Color = info[2]
	m.albedo_texture = albedo
	m.albedo_color = Color(
		clampf(color.r / maxf(avg.r, 0.02), 0.0, 1.6),
		clampf(color.g / maxf(avg.g, 0.02), 0.0, 1.6),
		clampf(color.b / maxf(avg.b, 0.02), 0.0, 1.6))
	var nrm := _photo_tex(dir + "normal.png")
	if nrm != null:
		m.normal_texture = nrm
		m.normal_scale = info[4]
	var rgh := _photo_tex(dir + "rough.jpg")
	if rgh != null:
		m.roughness_texture = rgh
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = 1.0
	m.uv1_scale = Vector3.ONE / (float(info[3]) * scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


## Блок с фактурным материалом (с коллизией или без).
static func sbox(parent: Node, size: Vector3, pos: Vector3, kind: String, color: Color, collide := true, scale := 1.0) -> Node3D:
	var b := box(parent, size, pos, color, collide)
	for c in b.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = surface(kind, color, scale)
	if b is MeshInstance3D:
		(b as MeshInstance3D).material_override = surface(kind, color, scale)
	return b


# --- Человек из простых форм, с суставами для анимации ----------------------------

## Возвращает Node3D с узлами-суставами: Hips, Torso, Head, ArmL, ArmR, ThighL, ThighR, ShinL, ShinR.
static func humanoid(parent: Node, pos: Vector3, colors: Dictionary, height := 1.8) -> Node3D:
	# Настоящая 3D-модель, если она есть в проекте (models/ubc).
	if colors.has("model") and HumanModel.available(colors["model"]):
		var r := Node3D.new()
		r.position = pos
		parent.add_child(r)
		var hm := HumanModel.new()
		hm.name = "Model"
		r.add_child(hm)
		hm.setup(r, colors["model"], colors, height)
		return r
	var s := height / 1.8
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var jacket: Color = colors.get("jacket", Color("#1E2A4A"))
	var trousers: Color = colors.get("trousers", Color("#20222A"))
	var skin: Color = colors.get("skin", Color("#E2B894"))
	var hair: Color = colors.get("hair", Color("#2A1A12"))
	var shoes: Color = colors.get("shoes", Color("#120E0C"))
	var shirt: Color = colors.get("shirt", Color("#D8D2C8"))
	var m_jacket := mat(jacket, Color.BLACK, 0.0, 0.85)
	m_jacket.rim_enabled = true
	m_jacket.rim = 0.3
	var m_trousers := mat(trousers, Color.BLACK, 0.0, 0.85)
	var m_skin := mat(skin, Color.BLACK, 0.0, 0.6)
	var m_hair := surface("velvet", hair, 0.3)
	var m_shoes := mat(shoes, Color.BLACK, 0.0, 0.3)
	var m_shirt := mat(shirt, Color.BLACK, 0.0, 0.7)

	var hips := Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0, 0.95 * s, 0)
	root.add_child(hips)
	_cap(hips, 0.15 * s, 0.34 * s, Vector3(0, 0.02 * s, 0), m_trousers, Vector3(0, 0, PI / 2))

	var torso := Node3D.new()
	torso.name = "Torso"
	hips.add_child(torso)
	var slim: float = colors.get("slim", 1.0)
	_cap(torso, 0.19 * s * slim, 0.62 * s, Vector3(0, 0.33 * s, 0), m_jacket)
	_cap(torso, 0.1 * s, 0.5 * s, Vector3(0, 0.55 * s, 0), m_jacket, Vector3(0, 0, PI / 2))
	if colors.get("collar", true):
		var collar := BoxMesh.new()
		collar.size = Vector3(0.08, 0.12, 0.02) * s
		mesh(torso, collar, Vector3(0, 0.6 * s, -0.17 * s), m_shirt)
	if colors.get("buttons", false):
		# Рубашка: планка с пуговицами и воротник.
		for i in 5:
			var b := SphereMesh.new()
			b.radius = 0.008 * s
			b.height = 0.01 * s
			mesh(torso, b, Vector3(0, (0.12 + i * 0.1) * s, -0.192 * s), mat(Color("#C8C8C4")))
		for side_c in [-1.0, 1.0]:
			var cl := BoxMesh.new()
			cl.size = Vector3(0.08, 0.05, 0.02) * s
			var c := mesh(torso, cl, Vector3(side_c * 0.05 * s, 0.63 * s, -0.12 * s), m_jacket)
			c.rotation = Vector3(0.3, side_c * 0.5, side_c * 0.4)
	if colors.get("zip", false):
		var z := BoxMesh.new()
		z.size = Vector3(0.012, 0.58, 0.01) * s
		mesh(torso, z, Vector3(0, 0.32 * s, -0.192 * s), mat(Color("#9A9A9E"), Color.BLACK, 0.0, 0.3))
	_cyl(torso, 0.055 * s, 0.12 * s, Vector3(0, 0.68 * s, 0), m_skin)

	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.84 * s, 0)
	torso.add_child(head)
	var hm := SphereMesh.new()
	hm.radius = 0.115 * s
	hm.height = 0.27 * s
	mesh(head, hm, Vector3.ZERO, m_skin)
	_build_hair(head, colors.get("hair_style", "long" if colors.get("long_hair", false) else "short"), m_hair, s)
	var eye_m := SphereMesh.new()
	eye_m.radius = 0.02 * s
	eye_m.height = 0.03 * s
	var eye_mat: StandardMaterial3D
	if colors.get("red_eyes", false):
		eye_mat = glow_mat(Game.RED, 0.5)
		eye_m.radius = 0.013 * s
		eye_m.height = 0.02 * s
	else:
		eye_mat = mat(colors.get("eye_color", Color("#2A1E18")), Color.BLACK, 0.0, 0.2)
	var white_m := mat(Color("#F2EEE8"), Color.BLACK, 0.0, 0.3)
	var white_mesh := SphereMesh.new()
	white_mesh.radius = 0.026 * s
	white_mesh.height = 0.03 * s
	var brow_mesh := BoxMesh.new()
	brow_mesh.size = Vector3(0.05, 0.009, 0.012) * s
	var brow_m := mat(colors.get("brows", hair.darkened(0.2)), Color.BLACK, 0.0, 0.9)
	for ex in [-0.042, 0.042]:
		var w := mesh(head, white_mesh, Vector3(ex * s, 0.012 * s, -0.097 * s), white_m)
		w.scale = Vector3(1.2, 0.75, 0.6)
		mesh(head, eye_m, Vector3(ex * s, 0.012 * s, -0.104 * s), eye_mat)
		var brow := mesh(head, brow_mesh, Vector3(ex * s, 0.05 * s, -0.103 * s), brow_m)
		brow.rotation.z = -signf(ex) * 0.12
		if colors.get("eyeliner", false):
			var liner := BoxMesh.new()
			liner.size = Vector3(0.022, 0.005, 0.01) * s
			var l := mesh(head, liner, Vector3(ex * s + signf(ex) * 0.024 * s, 0.022 * s, -0.098 * s), mat(Color("#0A0808")))
			l.rotation.z = signf(ex) * 0.45
	root.set_meta("eye_mat", eye_mat)
	var nose := SphereMesh.new()
	nose.radius = 0.02 * s
	nose.height = 0.05 * s
	var nose_mi := mesh(head, nose, Vector3(0, -0.012 * s, -0.114 * s), m_skin)
	nose_mi.scale = Vector3(0.9, 1.3, 1.0)
	var lips := CapsuleMesh.new()
	lips.radius = 0.009 * s
	lips.height = 0.05 * s
	var lip := mesh(head, lips, Vector3(0, -0.058 * s, -0.104 * s), mat(colors.get("lips", skin.darkened(0.25)), Color.BLACK, 0.0, 0.5))
	lip.rotation.z = PI / 2
	for ex in [-0.112, 0.112]:
		var ear := SphereMesh.new()
		ear.radius = 0.022 * s
		ear.height = 0.05 * s
		mesh(head, ear, Vector3(ex * s, 0.0, 0.0), m_skin)

	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.name = "ArmL" if side < 0 else "ArmR"
		arm.position = Vector3(side * 0.25 * s, 0.55 * s, 0)
		torso.add_child(arm)
		_cap(arm, 0.065 * s, 0.6 * s, Vector3(0, -0.28 * s, 0), m_jacket)
		var hand := SphereMesh.new()
		hand.radius = 0.05 * s
		hand.height = 0.11 * s
		var hand_mat := m_skin.duplicate() as StandardMaterial3D
		var hand_mi := mesh(arm, hand, Vector3(0, -0.6 * s, 0), hand_mat)
		hand_mi.name = "Hand"
		root.set_meta("hand_mat_" + ("l" if side < 0 else "r"), hand_mat)

		var thigh := Node3D.new()
		thigh.name = "ThighL" if side < 0 else "ThighR"
		thigh.position = Vector3(side * 0.1 * s, 0, 0)
		hips.add_child(thigh)
		var leg_w: float = colors.get("leg_width", 1.0)
		_cap(thigh, 0.08 * s * leg_w, 0.5 * s, Vector3(0, -0.22 * s, 0), m_trousers)
		var shin := Node3D.new()
		shin.name = "ShinL" if side < 0 else "ShinR"
		shin.position = Vector3(0, -0.46 * s, 0)
		thigh.add_child(shin)
		_cap(shin, 0.07 * s * leg_w, 0.48 * s, Vector3(0, -0.22 * s, 0), m_trousers)
		var shoe := BoxMesh.new()
		shoe.size = Vector3(0.1, 0.07, 0.24) * s
		mesh(shin, shoe, Vector3(0, -0.46 * s, -0.04 * s), m_shoes)
		if colors.has("sole"):
			var sole := BoxMesh.new()
			sole.size = Vector3(0.11, 0.025, 0.25) * s
			mesh(shin, sole, Vector3(0, -0.505 * s, -0.04 * s), mat(colors.sole))
			var stripe := BoxMesh.new()
			stripe.size = Vector3(0.112, 0.02, 0.1) * s
			mesh(shin, stripe, Vector3(0, -0.455 * s, -0.03 * s), mat(Color("#2A2A2E")))
	root.set_meta("hip_y", hips.position.y)
	return root


static func _build_hair(head: Node3D, style: String, m_hair: Material, s: float) -> void:
	if style == "none":
		return
	var top := SphereMesh.new()
	top.radius = 0.124 * s
	top.height = 0.21 * s
	top.is_hemisphere = true
	var t := mesh(head, top, Vector3(0, 0.07 * s, 0.018 * s), m_hair)
	t.rotation.x = 0.22
	# Затылок.
	var back := SphereMesh.new()
	back.radius = 0.118 * s
	back.height = 0.24 * s
	var b := mesh(head, back, Vector3(0, 0.02 * s, 0.03 * s), m_hair)
	b.scale = Vector3(1.0, 1.0, 0.9)
	if style == "short":
		# Короткая стрижка с небольшой чёлкой.
		var fringe := CapsuleMesh.new()
		fringe.radius = 0.03 * s
		fringe.height = 0.16 * s
		var f := mesh(head, fringe, Vector3(0.01 * s, 0.1 * s, -0.085 * s), m_hair)
		f.rotation = Vector3(0.6, 0, PI / 2 - 0.15)
		return
	# Длинные прямые волосы: на спине и пряди по бокам лица.
	var long := CapsuleMesh.new()
	long.radius = 0.12 * s
	long.height = 0.62 * s
	var l := mesh(head, long, Vector3(0, -0.2 * s, 0.075 * s), m_hair)
	l.scale = Vector3(1.12, 1.0, 0.5)
	for side in [-1.0, 1.0]:
		var strand := CapsuleMesh.new()
		strand.radius = 0.034 * s
		strand.height = 0.5 * s
		var st := mesh(head, strand, Vector3(side * 0.112 * s, -0.14 * s, -0.035 * s), m_hair)
		st.rotation.z = side * 0.05
		st.scale = Vector3(1.0, 1.0, 1.4)


static func _cap(parent: Node, r: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	var mi := mesh(parent, c, pos, m)
	mi.rotation = rot
	return mi


static func _cyl(parent: Node, r: float, h: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	return mesh(parent, c, pos, m)


## Поза «сидя»: бёдра вперёд, голени вниз.
static func pose_seated(h: Node3D, back := 0.0) -> void:
	var model := h.get_node_or_null("Model") as HumanModel
	if model and model.has_anims():
		model.sit_here(back)
		return
	var hips := h.get_node("Hips") as Node3D
	hips.position.y *= 0.5
	for n in ["ThighL", "ThighR"]:
		(hips.get_node(n) as Node3D).rotation.x = PI / 2
	for n in ["ThighL/ShinL", "ThighR/ShinR"]:
		(hips.get_node(n) as Node3D).rotation.x = -PI / 2
	for n in ["Torso/ArmL", "Torso/ArmR"]:
		(hips.get_node(n) as Node3D).rotation.x = 0.5


## Анимация ходьбы: phase растёт с пройденным путём, amount 0..1 — сила шага.
static func pose_walk(h: Node3D, phase: float, amount: float) -> void:
	var model := h.get_node_or_null("Model") as HumanModel
	if model and model.has_anims():
		model.locomote(amount * 1.5, true)
		return
	var hips := h.get_node("Hips") as Node3D
	var sw := sin(phase) * 0.6 * amount
	(hips.get_node("ThighL") as Node3D).rotation.x = sw
	(hips.get_node("ThighR") as Node3D).rotation.x = -sw
	(hips.get_node("ThighL/ShinL") as Node3D).rotation.x = -maxf(0.0, -sin(phase)) * 0.9 * amount
	(hips.get_node("ThighR/ShinR") as Node3D).rotation.x = -maxf(0.0, sin(phase)) * 0.9 * amount
	(hips.get_node("Torso/ArmL") as Node3D).rotation.x = -sw * 0.8
	(hips.get_node("Torso/ArmR") as Node3D).rotation.x = sw * 0.8
	(hips.get_node("Torso") as Node3D).rotation.y = sin(phase) * 0.06 * amount
	hips.position.y = h.get_meta("hip_y", hips.position.y) + absf(cos(phase)) * 0.03 * amount


# --- Объединение простых форм в одну сетку (для MultiMesh) ------------------------

static func merged(parts: Array) -> ArrayMesh:
	## parts: [[Mesh, Transform3D], ...]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		st.append_from(p[0], 0, p[1])
	return st.commit()


static func multimesh(parent: Node, m: Mesh, transforms: Array, material: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	parent.add_child(mmi)
	return mmi
