extends Level
## Кабинет Андрея: тёплая комната, дождь за окном, София в кресле.

const WALL := Color("#7A5A42")
const FLOOR := Color("#5A3A22")
const WOOD := Color("#4A2C18")
const LEATHER := Color("#6A3A26")

var _window_mat: ShaderMaterial
var _sofia: Node3D
var _window: MeshInstance3D
var _door_hinge: Node3D
var _walk := {}  # NPC, идущий по точкам: {npc, model, pts, i, done}

const DOOR_X := 2.6
const SEAT_BACK := 0.12  # сесть глубже в кресло, чтобы ноги не уходили в его основание
const DOOR_H := 2.25
const SOFIA_CHAIR := Vector3(1.4, 0.05, -0.6)
const SOFIA_STAND := Vector3(0.75, 0.0, -0.6)
const OUTSIDE := Vector3(2.6, 0.0, 6.2)
const ENTER_PATH := [Vector3(2.6, 0.0, 4.3), Vector3(2.1, 0.0, 1.3), Vector3(1.0, 0.0, 0.3), Vector3(0.75, 0.0, -0.6)]


func _ready() -> void:
	ambient_loop = "amb_office"
	make_environment(Color("#1A120C"), Color("#FFD8A0"), 0.35, 0.0, 0.0)
	_build_room()
	_build_furniture()
	_build_sofia()
	spawn_position = Vector3(0, 0.1, 2.8)
	spawn_yaw = 0.0


func _build_room() -> void:
	var w := 10.0
	var d := 10.0
	var h := 3.4
	Build.sbox(self, Vector3(w, 0.2, d), Vector3(0, -0.1, 0), "wood", FLOOR, true, 0.4)
	Build.sbox(self, Vector3(w, 0.2, d), Vector3(0, h + 0.1, 0), "plaster", Color("#E8DCC8"))
	Build.sbox(self, Vector3(w, h, 0.2), Vector3(0, h / 2, -d / 2), "plaster", WALL)
	# Задняя стена с дверным проёмом (x от DOOR_X-0.55 до DOOR_X+0.55).
	var dl := DOOR_X - 0.55
	var dr := DOOR_X + 0.55
	Build.sbox(self, Vector3(dl + w / 2, h, 0.2), Vector3((-w / 2 + dl) / 2, h / 2, d / 2), "plaster", WALL)
	Build.sbox(self, Vector3(w / 2 - dr, h, 0.2), Vector3((dr + w / 2) / 2, h / 2, d / 2), "plaster", WALL)
	Build.sbox(self, Vector3(dr - dl, h - DOOR_H, 0.2), Vector3(DOOR_X, DOOR_H + (h - DOOR_H) / 2, d / 2), "plaster", WALL)
	Build.sbox(self, Vector3(0.2, h, d), Vector3(-w / 2, h / 2, 0), "plaster", WALL)
	Build.sbox(self, Vector3(0.2, h, d), Vector3(w / 2, h / 2, 0), "plaster", WALL)
	# Деревянные панели снизу и плинтус.
	Build.sbox(self, Vector3(w, 1.0, 0.04), Vector3(0, 0.5, -d / 2 + 0.12), "wood", WOOD, false)
	Build.sbox(self, Vector3(dl + w / 2, 1.0, 0.04), Vector3((-w / 2 + dl) / 2, 0.5, d / 2 - 0.12), "wood", WOOD, false)
	Build.sbox(self, Vector3(w / 2 - dr, 1.0, 0.04), Vector3((dr + w / 2) / 2, 0.5, d / 2 - 0.12), "wood", WOOD, false)
	_build_door(d)
	for x in [-w / 2 + 0.12, w / 2 - 0.12]:
		Build.sbox(self, Vector3(0.04, 1.0, d), Vector3(x, 0.5, 0), "wood", WOOD, false)
	Build.sbox(self, Vector3(w, 0.06, 0.06), Vector3(0, 1.02, -d / 2 + 0.14), "wood", WOOD.darkened(0.3), false)

	# Окно с дождём.
	var win := QuadMesh.new()
	win.size = Vector2(2.4, 1.6)
	_window_mat = ShaderMaterial.new()
	_window_mat.shader = load("res://shaders/rain_window.gdshader")
	var window := Build.mesh(self, win, Vector3(0, 1.85, -d / 2 + 0.11), _window_mat)
	window.name = "Window"
	_window = window
	for x in [-1.25, 0.0, 1.25]:
		Build.sbox(self, Vector3(0.08, 1.7, 0.1), Vector3(x, 1.85, -d / 2 + 0.14), "wood", WOOD, false)
	for y in [1.02, 2.68]:
		Build.sbox(self, Vector3(2.6, 0.1, 0.18), Vector3(0, y, -d / 2 + 0.15), "wood", WOOD, false)
	# Шторы.
	for x in [-1.75, 1.75]:
		Build.sbox(self, Vector3(0.6, 2.4, 0.1), Vector3(x, 1.95, -d / 2 + 0.2), "fabric", Color("#6A2A24"), false)

	# Ковёр.
	Build.sbox(self, Vector3(4.6, 0.02, 3.6), Vector3(0, 0.01, -0.5), "carpet", Color("#8A2E2A"), false)
	Build.sbox(self, Vector3(4.2, 0.025, 3.2), Vector3(0, 0.012, -0.5), "carpet", Color("#6A1E1C"), false)

	# Свет: настольная лампа, торшер и мягкая заливка.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#FFD0A0")
	lamp.light_energy = 1.8
	lamp.omni_range = 7.0
	lamp.shadow_enabled = true
	lamp.position = Vector3(-2.7, 1.5, -3.3)
	add_child(lamp)
	var floor_lamp := OmniLight3D.new()
	floor_lamp.light_color = Color("#FFC888")
	floor_lamp.light_energy = 1.6
	floor_lamp.omni_range = 8.0
	floor_lamp.shadow_enabled = true
	floor_lamp.position = Vector3(3.3, 1.9, -2.6)
	add_child(floor_lamp)
	var fill := OmniLight3D.new()
	fill.light_color = Color("#FFC98A")
	fill.light_energy = 0.5
	fill.omni_range = 12.0
	fill.position = Vector3(0, 3.0, 2.5)
	add_child(fill)
	var moon := SpotLight3D.new()
	moon.light_color = Color("#6A7AB0")
	moon.light_energy = 1.5
	moon.spot_range = 9.0
	moon.spot_angle = 30.0
	moon.position = Vector3(0, 2.2, -d / 2 + 0.4)
	moon.rotation.x = -0.6
	add_child(moon)


func _build_furniture() -> void:
	# Письменный стол с тумбой.
	Build.sbox(self, Vector3(2.2, 0.08, 1.0), Vector3(-2.8, 0.82, -3.3), "wood", WOOD)
	Build.sbox(self, Vector3(0.6, 0.78, 0.9), Vector3(-3.6, 0.39, -3.3), "wood", WOOD)
	Build.sbox(self, Vector3(0.06, 0.78, 0.9), Vector3(-1.75, 0.39, -3.3), "wood", WOOD)
	for y in [0.2, 0.45, 0.68]:
		Build.box(self, Vector3(0.08, 0.03, 0.03), Vector3(-3.6, y, -2.83), Color("#B08A3A"), false)
	# Настольная лампа.
	var shade := CylinderMesh.new()
	shade.top_radius = 0.1
	shade.bottom_radius = 0.2
	shade.height = 0.22
	Build.mesh(self, shade, Vector3(-2.7, 1.32, -3.4), Build.mat(Color("#2E5A3A"), Color("#FFD8A0"), 0.6))
	var stem := CylinderMesh.new()
	stem.top_radius = 0.02
	stem.bottom_radius = 0.07
	stem.height = 0.42
	Build.mesh(self, stem, Vector3(-2.7, 1.07, -3.4), Build.surface("gold", Color("#B08A3A")))
	# Бумаги, фотография Андрея с мамой.
	Build.box(self, Vector3(0.5, 0.02, 0.35), Vector3(-2.2, 0.87, -3.2), Color("#E8E0D0"), false)
	var frame := Build.sbox(self, Vector3(0.28, 0.22, 0.03), Vector3(-3.3, 0.98, -3.55), "wood", Color("#3A2214"), false)
	frame.rotation.x = -0.2
	# Стул у стола.
	_chair(Vector3(-2.8, 0, -2.4), PI, Color("#3A2A20"))

	# Два кресла напротив друг друга и столик.
	_armchair(Vector3(-1.4, 0, -0.6), -PI / 2)  # кресло Андрея — лицом к Софии
	_armchair(Vector3(1.4, 0, -0.6), PI / 2)    # кресло пациента
	var table_top := CylinderMesh.new()
	table_top.top_radius = 0.42
	table_top.bottom_radius = 0.42
	table_top.height = 0.05
	Build.mesh(self, table_top, Vector3(0, 0.5, -0.6), Build.surface("wood", WOOD))
	Build.sbox(self, Vector3(0.12, 0.5, 0.12), Vector3(0, 0.25, -0.6), "wood", WOOD)
	var cup := CylinderMesh.new()
	cup.top_radius = 0.05
	cup.bottom_radius = 0.04
	cup.height = 0.1
	Build.mesh(self, cup, Vector3(0.15, 0.58, -0.5), Build.mat(Color("#F0EDE6")))

	# Книжный шкаф.
	Build.sbox(self, Vector3(0.45, 2.8, 2.8), Vector3(4.75, 1.4, 1.5), "wood", WOOD)
	var colors := [Color("#8A3B2E"), Color("#2E5A6B"), Color("#6B6B2E"), Color("#3E2E6B"), Color("#8A6B2E"), Color("#2E2E2E")]
	for row in 5:
		Build.sbox(self, Vector3(0.42, 0.04, 2.7), Vector3(4.52, 0.3 + row * 0.55, 1.5), "wood", WOOD.lightened(0.1), false)
		var z := 0.25
		var k := 0
		while z < 2.7:
			var hh := 0.3 + fmod(k * 0.37 + row * 0.21, 0.16)
			var ww := 0.06 + fmod(k * 0.13, 0.05)
			Build.box(self, Vector3(0.26, hh, ww), Vector3(4.5, 0.32 + row * 0.55 + hh / 2, z), colors[(k + row) % colors.size()], false)
			z += ww + 0.012
			k += 1

	# Торшер.
	Build.mesh(self, _cyl(0.03, 1.7), Vector3(3.3, 0.85, -2.6), Build.surface("gold", Color("#B08A3A")))
	var fshade := CylinderMesh.new()
	fshade.top_radius = 0.18
	fshade.bottom_radius = 0.3
	fshade.height = 0.35
	Build.mesh(self, fshade, Vector3(3.3, 1.85, -2.6), Build.mat(Color("#E8D2A8"), Color("#FFD8A0"), 0.9))

	# Часы на стене, картина, диплом.
	var clock := CylinderMesh.new()
	clock.top_radius = 0.22
	clock.bottom_radius = 0.22
	clock.height = 0.05
	var c := Build.mesh(self, clock, Vector3(-4.88, 2.4, 0.5), Build.mat(Color("#F0EADC")))
	c.rotation.z = PI / 2
	Build.sbox(self, Vector3(0.05, 0.9, 1.3), Vector3(-4.87, 1.9, -2.0), "wood", Color("#3A2214"), false)
	Build.box(self, Vector3(0.06, 0.75, 1.15), Vector3(-4.86, 1.9, -2.0), Color("#5A7A8A"), false)
	Build.sbox(self, Vector3(0.05, 0.5, 0.4), Vector3(-4.87, 2.1, 2.2), "wood", Color("#3A2214"), false)

	# Фикус в горшке.
	var pot := CylinderMesh.new()
	pot.top_radius = 0.3
	pot.bottom_radius = 0.22
	pot.height = 0.55
	Build.mesh(self, pot, Vector3(-4.2, 0.27, 4.0), Build.mat(Color("#8A4A2A")))
	var leaves := SphereMesh.new()
	leaves.radius = 0.55
	leaves.height = 1.1
	for off in [Vector3(0, 1.1, 0), Vector3(0.25, 1.5, 0.1), Vector3(-0.2, 1.4, -0.15)]:
		Build.mesh(self, leaves, Vector3(-4.2, 0, 4.0) + off, Build.surface("leaf", Color("#2E5A2E"), 0.3))
	var trunk := Build.sbox(self, Vector3(0.6, 1.0, 0.6), Vector3(-4.2, 0.5, 4.0), "wood", WOOD)
	trunk.get_child(1).visible = false

	# Телефон на столе.
	Build.box(self, Vector3(0.22, 0.08, 0.16), Vector3(-1.95, 0.9, -3.0), Color("#1A1A1A"), false)
	_build_decor()


## Наполнение кабинета: диван, полки, мелочи на столах, растения, вешалка, свет.
func _build_decor() -> void:
	var fabric := Color("#4A5A6A")
	# Диван у левой стены (лицом в комнату).
	var sofa := Node3D.new()
	sofa.position = Vector3(-4.35, 0, 1.3)
	sofa.rotation.y = -PI / 2
	add_child(sofa)
	Build.sbox(sofa, Vector3(2.1, 0.42, 0.9), Vector3(0, 0.21, 0), "velvet", fabric)
	Build.sbox(sofa, Vector3(2.1, 0.62, 0.22), Vector3(0, 0.62, 0.36), "velvet", fabric)
	for x in [-1.0, 1.0]:
		Build.sbox(sofa, Vector3(0.18, 0.3, 0.9), Vector3(x, 0.55, 0), "velvet", fabric.darkened(0.1))
	for i in 3:
		Build.sbox(sofa, Vector3(0.62, 0.12, 0.7), Vector3(-0.64 + i * 0.64, 0.48, -0.06), "velvet", fabric.lightened(0.08), false)
	for p in [[Vector3(-0.72, 0.68, 0.18), Color("#C8A050")], [Vector3(0.7, 0.68, 0.18), Color("#8A3B2E")]]:
		var pil := Build.sbox(sofa, Vector3(0.42, 0.38, 0.14), p[0], "velvet", p[1], false)
		pil.rotation.x = -0.25
	# Плед на диване.
	Build.sbox(sofa, Vector3(0.7, 0.03, 0.75), Vector3(0.5, 0.56, -0.05), "fabric", Color("#B8A888"), false)
	# Маленький столик у дивана с лампой.
	_side_table(Vector3(-4.45, 0, 2.75), true)
	# Столик у кресла Андрея: блокнот и ручка.
	_side_table(Vector3(-2.15, 0, -1.4), false)
	Build.box(self, Vector3(0.22, 0.015, 0.3), Vector3(-2.15, 0.62, -1.4), Color("#E8DCC0"), false)
	Build.box(self, Vector3(0.012, 0.012, 0.16), Vector3(-2.05, 0.635, -1.38), Color("#1A1A1A"), false)

	# На журнальном столике: салфетки и стакан воды (кабинет психолога).
	Build.box(self, Vector3(0.22, 0.1, 0.12), Vector3(-0.15, 0.58, -0.75), Color("#E8E4DA"), false)
	Build.box(self, Vector3(0.08, 0.04, 0.03), Vector3(-0.15, 0.645, -0.75), Color("#FFFFFF"), false)
	var glass := CylinderMesh.new()
	glass.top_radius = 0.035
	glass.bottom_radius = 0.03
	glass.height = 0.12
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.8, 0.9, 1.0, 0.35)
	gm.roughness = 0.05
	gm.metallic_specular = 1.0
	Build.mesh(self, glass, Vector3(0.12, 0.59, -0.85), gm)

	# Стол: ноутбук, книги, стакан с ручками, кружка.
	Build.box(self, Vector3(0.36, 0.02, 0.25), Vector3(-3.0, 0.87, -3.25), Color("#2A2A2E"), false)
	var scr := Build.box(self, Vector3(0.36, 0.24, 0.015), Vector3(-3.0, 0.99, -3.38), Color("#2A2A2E"), false)
	scr.rotation.x = -0.25
	var screen := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.32, 0.2)
	screen.mesh = sq
	screen.material_override = Build.glow_mat(Color("#9AB8D8"), 0.8)
	screen.position = Vector3(-3.0, 0.99, -3.37)
	screen.rotation.x = -0.25
	add_child(screen)
	var book_cols := [Color("#6A2A24"), Color("#2A4A5A"), Color("#5A5A2A"), Color("#3A2A4A")]
	for i in 4:
		var b := Build.box(self, Vector3(0.24, 0.04, 0.17), Vector3(-2.35, 0.88 + i * 0.042, -3.55), book_cols[i], false)
		b.rotation.y = sin(i * 2.1) * 0.15
	var pens := CylinderMesh.new()
	pens.top_radius = 0.035
	pens.bottom_radius = 0.035
	pens.height = 0.1
	Build.mesh(self, pens, Vector3(-3.55, 0.91, -3.55), Build.surface("metal", Color("#6A6A70")))
	for i in 3:
		var pen := Build.box(self, Vector3(0.008, 0.14, 0.008), Vector3(-3.55 + (i - 1) * 0.015, 0.98, -3.55), [Color("#1A3A8A"), Color("#8A1A1A"), Color("#1A1A1A")][i], false)
		pen.rotation.z = (i - 1) * 0.15
	var mug := CylinderMesh.new()
	mug.top_radius = 0.045
	mug.bottom_radius = 0.04
	mug.height = 0.1
	Build.mesh(self, mug, Vector3(-2.0, 0.91, -3.5), Build.mat(Color("#E8E2D6")))

	# Полка над столом с книгами и статуэткой.
	Build.sbox(self, Vector3(1.6, 0.04, 0.25), Vector3(-2.8, 1.95, -4.75), "wood", WOOD.lightened(0.1), false)
	var x := -3.5
	var k := 0
	while x < -2.3:
		var hh := 0.2 + fmod(k * 0.07, 0.08)
		Build.box(self, Vector3(0.045, hh, 0.18), Vector3(x, 1.97 + hh / 2, -4.75), book_cols[k % 4].lightened(0.1), false)
		x += 0.055
		k += 1
	var bust := SphereMesh.new()
	bust.radius = 0.07
	bust.height = 0.14
	Build.mesh(self, bust, Vector3(-2.15, 2.06, -4.75), Build.mat(Color("#D8D2C4"), Color.BLACK, 0.0, 0.4))
	Build.box(self, Vector3(0.1, 0.06, 0.1), Vector3(-2.15, 2.0, -4.75), Color("#2A2A2A"), false)

	# Картотечный шкаф в углу.
	Build.sbox(self, Vector3(0.6, 1.3, 0.6), Vector3(-4.5, 0.65, -4.45), "metal", Color("#5A5E62"))
	for y in [0.3, 0.72, 1.12]:
		Build.box(self, Vector3(0.18, 0.03, 0.03), Vector3(-4.5, y, -4.13), Color("#B0B4B8"), false)

	# Батарея под окном.
	for i in 14:
		Build.sbox(self, Vector3(0.07, 0.55, 0.1), Vector3(-0.75 + i * 0.115, 0.5, -4.85), "metal", Color("#D8D4CC"), false)
	# Подоконник и цветы в горшках.
	Build.sbox(self, Vector3(2.8, 0.05, 0.3), Vector3(0, 1.0, -4.8), "wood", Color("#E8E0D0"), false)
	for px in [-0.9, 0.85]:
		var pot := CylinderMesh.new()
		pot.top_radius = 0.08
		pot.bottom_radius = 0.06
		pot.height = 0.14
		Build.mesh(self, pot, Vector3(px, 1.1, -4.78), Build.mat(Color("#B05A3A")))
		var leaf := SphereMesh.new()
		leaf.radius = 0.13
		leaf.height = 0.22
		Build.mesh(self, leaf, Vector3(px, 1.27, -4.78), Build.surface("leaf", Color("#3A6A34"), 0.2))

	# Высокое растение у окна справа.
	var pot2 := CylinderMesh.new()
	pot2.top_radius = 0.24
	pot2.bottom_radius = 0.18
	pot2.height = 0.45
	Build.mesh(self, pot2, Vector3(3.9, 0.22, -4.3), Build.mat(Color("#2A2A2A"), Color.BLACK, 0.0, 0.5))
	var stem := CylinderMesh.new()
	stem.top_radius = 0.025
	stem.bottom_radius = 0.035
	stem.height = 1.3
	Build.mesh(self, stem, Vector3(3.9, 1.05, -4.3), Build.mat(Color("#5A4A2A")))
	for i in 7:
		var lf := SphereMesh.new()
		lf.radius = 0.22
		lf.height = 0.12
		var a := i * 0.9
		var l := Build.mesh(self, lf, Vector3(3.9 + cos(a) * 0.25, 1.2 + i * 0.13, -4.3 + sin(a) * 0.25), Build.surface("leaf", Color("#2E6A34"), 0.2))
		l.rotation = Vector3(0.5, a, 0.3)

	# Вешалка у двери: пальто и зонт.
	var rack := Vector3(3.75, 0, 4.4)
	Build.mesh(self, _cyl(0.025, 1.8), rack + Vector3(0, 0.9, 0), Build.surface("wood", WOOD))
	Build.mesh(self, _cyl(0.2, 0.03), rack + Vector3(0, 0.02, 0), Build.surface("wood", WOOD))
	var coat := CapsuleMesh.new()
	coat.radius = 0.2
	coat.height = 1.0
	var cm := Build.mesh(self, coat, rack + Vector3(0.1, 1.2, 0.05), Build.surface("fabric", Color("#3A3230"), 0.5))
	cm.scale = Vector3(1.0, 1.0, 0.55)
	var scarf := CapsuleMesh.new()
	scarf.radius = 0.06
	scarf.height = 0.6
	Build.mesh(self, scarf, rack + Vector3(-0.12, 1.4, 0.0), Build.surface("fabric", Color("#8A2A2A"), 0.5))
	var umb := Build.mesh(self, _cyl(0.04, 0.85), rack + Vector3(0.35, 0.43, 0.15), Build.mat(Color("#1A1A2A")))
	umb.rotation.z = 0.12

	# Картины на задней стене.
	for f in [[Vector3(-1.2, 1.9, 4.87), Vector2(1.1, 0.75), Color("#6A7A5A")], [Vector3(0.6, 1.75, 4.87), Vector2(0.5, 0.65), Color("#8A6A5A")], [Vector3(-3.0, 1.8, 4.87), Vector2(0.7, 0.9), Color("#4A5A7A")]]:
		var pos: Vector3 = f[0]
		var sz: Vector2 = f[1]
		Build.sbox(self, Vector3(sz.x + 0.08, sz.y + 0.08, 0.04), pos, "wood", Color("#3A2214"), false)
		Build.box(self, Vector3(sz.x, sz.y, 0.02), pos + Vector3(0, 0, -0.025), f[2], false)
	# Круглый коврик у дивана.
	var rug := CylinderMesh.new()
	rug.top_radius = 1.0
	rug.bottom_radius = 1.0
	rug.height = 0.015
	Build.mesh(self, rug, Vector3(-3.1, 0.008, 1.4), Build.surface("carpet", Color("#5A6A5A"), 0.5))

	# Подвесной светильник в центре.
	Build.mesh(self, _cyl(0.008, 0.9), Vector3(0, 3.0, -0.6), Build.mat(Color("#1A1A1A")))
	var pend := CylinderMesh.new()
	pend.top_radius = 0.12
	pend.bottom_radius = 0.35
	pend.height = 0.25
	Build.mesh(self, pend, Vector3(0, 2.45, -0.6), Build.mat(Color("#E8D8B8"), Color("#FFD8A0"), 0.6))
	var pl := OmniLight3D.new()
	pl.light_color = Color("#FFD6A0")
	pl.light_energy = 0.9
	pl.omni_range = 5.0
	pl.shadow_enabled = true
	pl.position = Vector3(0, 2.2, -0.6)
	add_child(pl)


func _side_table(pos: Vector3, with_lamp: bool) -> void:
	var top := CylinderMesh.new()
	top.top_radius = 0.25
	top.bottom_radius = 0.25
	top.height = 0.04
	Build.mesh(self, top, pos + Vector3(0, 0.6, 0), Build.surface("wood", WOOD))
	Build.mesh(self, _cyl(0.03, 0.58), pos + Vector3(0, 0.3, 0), Build.surface("wood", WOOD))
	Build.mesh(self, _cyl(0.16, 0.03), pos + Vector3(0, 0.015, 0), Build.surface("wood", WOOD))
	if with_lamp:
		Build.mesh(self, _cyl(0.06, 0.25), pos + Vector3(0, 0.74, 0), Build.mat(Color("#8A4A2A"), Color.BLACK, 0.0, 0.3))
		var sh := CylinderMesh.new()
		sh.top_radius = 0.1
		sh.bottom_radius = 0.16
		sh.height = 0.18
		Build.mesh(self, sh, pos + Vector3(0, 0.95, 0), Build.mat(Color("#F0E2C0"), Color("#FFD8A0"), 0.8))
		var l := OmniLight3D.new()
		l.light_color = Color("#FFCF90")
		l.light_energy = 0.7
		l.omni_range = 3.0
		l.position = pos + Vector3(0, 0.95, 0)
		add_child(l)


func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	return c


func _chair(pos: Vector3, rot: float, color: Color) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation.y = rot
	add_child(c)
	Build.sbox(c, Vector3(0.5, 0.06, 0.5), Vector3(0, 0.48, 0), "wood", color)
	Build.sbox(c, Vector3(0.5, 0.55, 0.05), Vector3(0, 0.78, 0.23), "wood", color, false)
	for x in [-0.22, 0.22]:
		for z in [-0.22, 0.22]:
			Build.sbox(c, Vector3(0.05, 0.48, 0.05), Vector3(x, 0.24, z), "wood", color, false)


func _armchair(pos: Vector3, rot: float) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation.y = rot
	add_child(c)
	# Основание неглубокое: у сидящего ноги стоят перед креслом, а не уходят внутрь.
	Build.sbox(c, Vector3(0.95, 0.34, 0.62), Vector3(0, 0.2, 0.14), "velvet", LEATHER)
	Build.sbox(c, Vector3(0.8, 0.14, 0.6), Vector3(0, 0.44, 0.1), "velvet", LEATHER.lightened(0.1), false)
	Build.sbox(c, Vector3(0.95, 0.8, 0.22), Vector3(0, 0.8, 0.36), "velvet", LEATHER)
	for x in [-0.42, 0.42]:
		Build.sbox(c, Vector3(0.14, 0.3, 0.66), Vector3(x, 0.52, 0.1), "velvet", LEATHER, false)
	# Ножки.
	for x in [-0.4, 0.4]:
		for z in [-0.12, 0.4]:
			Build.sbox(c, Vector3(0.06, 0.06, 0.06), Vector3(x, 0.03, z), "wood", WOOD, false)


## Какой сейчас этап: 1 — София пришла, 2 — София после сеанса,
## 3 — Глеб пришёл, 4 — Глеб после сеанса.
func _stage() -> int:
	if Game.flags.get("anna_admitted", false):
		return 8 if Game.flags.get("session4_done", false) else 7
	if not Game.flags.get("session1_done", false):
		return 1
	if not Game.flags.get("session1_wrapped", false):
		return 2
	if not Game.flags.get("session2_done", false):
		return 3
	if not Game.flags.get("session2_wrapped", false):
		return 4
	if not Game.flags.get("session3_done", false):
		return 5
	return 6


const PATIENTS := {
	"sofia": {
		"name": "София", "model": "female", "height": 1.62,
		"look": {"jacket": Color("#1C1C20"), "trousers": Color("#202024"), "skin": Color("#EFCDB4"),
			"hair": Color("#0E0B0C"), "hair_style": "long", "brows": Color("#1A1210"), "shoes": Color("#141416")},
	},
	"gleb": {
		"name": "Глеб", "model": "male", "height": 1.78,
		"look": {"jacket": Color("#4A5A3A"), "trousers": Color("#2E3A52"), "skin": Color("#E8C0A0"),
			"hair": Color("#3A2A1E"), "hair_style": "buzzed", "brows": Color("#2A1E14"), "shoes": Color("#D8D4CC")},
	},
	"konstantin": {
		"name": "Константин", "model": "male", "height": 1.82,
		"look": {"jacket": Color("#48506A"), "trousers": Color("#252736"), "skin": Color("#E5C3A6"),
			"hair": Color("#3A2E2A"), "hair_style": "short", "brows": Color("#29201E"), "shoes": Color("#242328")},
	},
}


func _build_sofia() -> void:
	var st := _stage()
	var key := "sofia" if st <= 2 else ("gleb" if st <= 4 else "konstantin")
	var info: Dictionary = PATIENTS[key]
	if st >= 7:
		info = {"name":"Анна", "model":"female", "height":1.68, "look":preload("res://scripts/anna.gd").LOOK}
	var seated := st in [2, 4, 6, 8]
	var look: Dictionary = (info["look"] as Dictionary).duplicate()
	look["model"] = info["model"]
	var npc := Build.humanoid(self, SOFIA_CHAIR if seated else OUTSIDE, look, info["height"])
	npc.name = info["name"]
	_sofia = npc
	(npc.get_node("Hips/Torso/Head") as Node3D).rotation.x = -0.05 if seated else 0.2
	if seated:
		npc.rotation.y = PI / 2
		Build.pose_seated(npc, SEAT_BACK)
	else:
		npc.rotation.y = PI


func _sofia_talk_point() -> void:
	var it := Interactable.new()
	var st := _stage()
	var gleb := st == 3
	var konstantin := st == 5
	it.prompt = "Поговорить с Глебом" if gleb else ("Поговорить с Константином" if konstantin else "Поговорить с Софией")
	if st == 7:
		it.prompt = "Поговорить с Анной"
	it.position = SOFIA_CHAIR
	add_child(it)
	it.interacted.connect(func() -> void:
		it.enabled = false
		var m := _sofia.get_node_or_null("Model") as HumanModel
		if m:
			m.play_state("Sitting_Talking_Loop", 0.4)
		var lines: Array
		if st == 7:
			lines = [
				{"name":"Анна","text":"Вчера дочь включила старую запись. Я узнала, как муж кашлянул перед первой нотой. Закрыла ноутбук и накричала на неё."},
				{"name":"Анна","text":"В ночь аварии он звонил трижды. Я выключила телефон перед выступлением. Теперь слышу звонок даже из розетки. Иногда сижу с телефоном до утра, словно ещё могу ответить."},
				{"name":"Андрей","text":"Давайте начнём с того, что вы помните своими глазами. Если станет тяжело, скажите, и мы остановимся."},
			]
		elif gleb:
			lines = [
				{"name": "Глеб", "text": "Я курьер, на велике. Увижу большую собаку — замираю, сердце колотится. Сворачиваю в другую сторону."},
				{"name": "Глеб", "text": "Уже два раза чуть не уволили за сорванные доставки. Да я просто… не люблю собак. Бывает же."},
				{"name": "Андрей", "text": "Бывает. Но давай посмотрим, откуда это «не люблю». Закрой глаза. Дыши."},
			]
		elif konstantin:
			lines = [
				{"name": "Константин", "text": "В воскресенье мы с сыном дошли до кассы. Там хлопнул шарик. Я схватил его за запястье так, что он сказал: «Пап, больно». А я даже не помню, как схватил."},
				{"name": "Константин", "text": "Мне было девять. Помню красный рукав клоуна и свой ботинок под чьим-то креслом. А как выбрался — не помню."},
				{"name": "Андрей", "text": "Что было за секунду до хлопка? Можешь остановиться на любом месте."},
			]
		else:
			lines = [
				{"name": "София", "text": "Через две недели у меня доклад на конференции."},
				{"name": "София", "text": "Как только на меня смотрят больше трёх человек — пропадает голос. Руки дрожат. Я просто… не умею выступать."},
				{"name": "Андрей", "text": "Давай посмотрим, что за этим стоит. Закрой глаза. Дыши спокойно."},
			]
		request_dialogue.emit(lines, func() -> void:
			if m:
				m.play_state("Sitting_Idle_Loop", 0.4)
			if st == 7:
				request_transition.emit("anna")
			else:
				request_transition.emit("village" if gleb else ("circus" if konstantin else "theater")))
	)


# --- Дверь и проход пациентов ------------------------------------------------------

func _build_door(d: float) -> void:
	var frame_c := WOOD.darkened(0.2)
	Build.sbox(self, Vector3(0.1, DOOR_H + 0.08, 0.26), Vector3(DOOR_X - 0.58, (DOOR_H + 0.08) / 2, d / 2), "wood", frame_c, false)
	Build.sbox(self, Vector3(0.1, DOOR_H + 0.08, 0.26), Vector3(DOOR_X + 0.58, (DOOR_H + 0.08) / 2, d / 2), "wood", frame_c, false)
	Build.sbox(self, Vector3(1.26, 0.1, 0.26), Vector3(DOOR_X, DOOR_H + 0.05, d / 2), "wood", frame_c, false)
	_door_hinge = Node3D.new()
	_door_hinge.position = Vector3(DOOR_X - 0.53, 0, d / 2 - 0.02)
	add_child(_door_hinge)
	var panel := Build.sbox(_door_hinge, Vector3(1.06, DOOR_H - 0.02, 0.06), Vector3(0.53, DOOR_H / 2, 0), "wood", Color("#5A3420"), true)
	# Филёнки и ручка.
	for y in [0.65, 1.6]:
		Build.sbox(_door_hinge, Vector3(0.8, 0.7, 0.02), Vector3(0.53, y, -0.04), "wood", Color("#4A2A18"), false)
		Build.sbox(_door_hinge, Vector3(0.8, 0.7, 0.02), Vector3(0.53, y, 0.04), "wood", Color("#4A2A18"), false)
	for zz in [-0.07, 0.07]:
		var knob := SphereMesh.new()
		knob.radius = 0.035
		knob.height = 0.07
		Build.mesh(_door_hinge, knob, Vector3(0.95, 1.0, zz), Build.surface("gold", Color("#C8A050")))
	panel.name = "Panel"
	# Коридор за дверью: тёмный, с тусклой лампой.
	Build.sbox(self, Vector3(3.0, 0.2, 3.0), Vector3(DOOR_X, -0.1, d / 2 + 1.5), "wood", FLOOR.darkened(0.3), true)
	Build.sbox(self, Vector3(3.0, 0.2, 3.0), Vector3(DOOR_X, 2.6, d / 2 + 1.5), "plaster", Color("#3A3230"), false)
	Build.sbox(self, Vector3(3.0, 2.6, 0.2), Vector3(DOOR_X, 1.3, d / 2 + 3.0), "plaster", Color("#4A3E38"), true)
	for x in [DOOR_X - 1.5, DOOR_X + 1.5]:
		Build.sbox(self, Vector3(0.2, 2.6, 3.0), Vector3(x, 1.3, d / 2 + 1.5), "plaster", Color("#4A3E38"), true)
	var cl := OmniLight3D.new()
	cl.light_color = Color("#FFE2B8")
	cl.light_energy = 0.6
	cl.omni_range = 3.5
	cl.position = Vector3(DOOR_X, 2.3, d / 2 + 1.5)
	add_child(cl)
	# Коврик у двери.
	Build.sbox(self, Vector3(1.0, 0.02, 0.6), Vector3(DOOR_X, 0.01, d / 2 - 0.5), "carpet", Color("#3A3026"), false)


func _set_door(open: bool, after := Callable()) -> void:
	Sfx.play("click", -6.0, 0.1)
	var tw := create_tween()
	tw.tween_property(_door_hinge, "rotation:y", 1.45 if open else 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if after.is_valid():
		tw.tween_callback(after)


## NPC идёт по точкам; в конце вызывается done.
func _walk_npc(npc: Node3D, pts: Array, done: Callable) -> void:
	_walk = {"npc": npc, "model": npc.get_node_or_null("Model"), "pts": pts, "i": 0, "done": done}


func _process(delta: float) -> void:
	super(delta)
	if _walk.is_empty():
		return
	var npc: Node3D = _walk["npc"]
	var pts: Array = _walk["pts"]
	var target: Vector3 = pts[_walk["i"]]
	target.y = npc.position.y
	var to := target - npc.position
	var speed := 1.25
	var m: HumanModel = _walk["model"]
	if to.length() < 0.06:
		_walk["i"] += 1
		if _walk["i"] >= pts.size():
			if m:
				m.locomote(0.0, true)
			var done: Callable = _walk["done"]
			_walk = {}
			done.call()
		return
	var step := minf(speed * delta, to.length())
	npc.position += to.normalized() * step
	var yaw := atan2(-to.x, -to.z)
	npc.rotation.y = lerp_angle(npc.rotation.y, yaw, clampf(delta * 8.0, 0.0, 1.0))
	if m:
		m.locomote(speed, true)
	else:
		Build.pose_walk(npc, Time.get_ticks_msec() / 250.0, 0.6)


## София входит в кабинет, проходит к креслу и садится.
func _sofia_enters() -> void:
	_set_door(true, func() -> void:
		_walk_npc(_sofia, ENTER_PATH, func() -> void:
			_set_door(false)
			_sit_down(_sofia, SOFIA_CHAIR, PI / 2, func() -> void:
				_sofia_talk_point()
				show_message.emit("%s пришла на сеанс." % _sofia.name if _stage() == 1 else "%s пришёл на сеанс." % _sofia.name)))
	)


func _sit_down(npc: Node3D, seat: Vector3, yaw: float, done: Callable) -> void:
	var m := npc.get_node_or_null("Model") as HumanModel
	var tw := create_tween()
	tw.tween_property(npc, "rotation:y", yaw, 0.4)
	tw.tween_callback(func() -> void:
		var from := npc.position
		npc.position = seat
		if m:
			m.sit_here(SEAT_BACK)
		else:
			Build.pose_seated(npc)
		var to := npc.position
		npc.position = from
		if m:
			m.play_state("Sitting_Idle_Loop", 0.7)
		var tw2 := create_tween()
		tw2.tween_property(npc, "position", to, 0.7).set_trans(Tween.TRANS_SINE)
		tw2.tween_callback(done))


## София встаёт и уходит за дверь.
func _sofia_leaves(done: Callable) -> void:
	var m := _sofia.get_node_or_null("Model") as HumanModel
	if m:
		m.play_state("Idle_Loop", 0.7)
	(_sofia.get_node("Hips/Torso/Head") as Node3D).rotation.x = 0.0
	var tw := create_tween()
	tw.tween_property(_sofia, "position", SOFIA_STAND + Vector3(0, 0.0, 0), 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		var back := ENTER_PATH.duplicate()
		back.reverse()
		back.pop_front()
		_walk_npc(_sofia, back, func() -> void:
			_set_door(true, func() -> void:
				_walk_npc(_sofia, [OUTSIDE], func() -> void:
					_sofia.visible = false
					_set_door(false, done)))))


## Голова Софии — точка «нырка» в её сознание.
func get_dive_point() -> Dictionary:
	if _sofia == null:
		return {}
	var head := _sofia.get_node("Hips/Torso/Head") as Node3D
	return {"head": head.global_position, "face": -head.global_transform.basis.z}


func on_player_ready(_player: Player) -> void:
	match _stage():
		1:
			set_objective("Поговори с Софией.")
			_sofia_enters()
		2:
			set_objective("")
			request_dialogue.emit([
				{"name": "София", "text": "Я… как будто снова побывала в том зале. Но в этот раз я услышала, как папа хлопает."},
				{"name": "София", "text": "Кажется… я могу попробовать. «Уважаемые коллеги, сегодня я расскажу о…» Получилось. С первого раза."},
				{"name": "Андрей", "text": "Получилось. Приходи в четверг — прогоним доклад целиком."},
				{"name": "София", "text": "Спасибо, Андрей. До четверга."},
			], func() -> void: _sofia_leaves(_after_sofia))
		3:
			show_message.emit("На следующий день.")
			set_objective("Поговори с Глебом.")
			_sofia_enters()
		4:
			set_objective("")
			request_dialogue.emit([
				{"name": "Глеб", "text": "Она лизнула мне руку… Ту самую, со шрамом. Я и забыл, что собаки такие тёплые."},
				{"name": "Глеб", "text": "Знаете, по дороге сюда — у третьего подъезда — живёт сенбернар. Огромный. Я каждый раз объезжаю."},
				{"name": "Андрей", "text": "А сегодня?"},
				{"name": "Глеб", "text": "А сегодня, наверное, проеду мимо. Медленно. Может, даже поздороваюсь."},
			], func() -> void: _sofia_leaves(_after_gleb))
		5:
			show_message.emit("На следующий день.")
			set_objective("Поговори с Константином.")
			_sofia_enters()
		6:
			set_objective("")
			request_dialogue.emit([
				{"name": "Константин", "text": "Я всё ждал, что вы скажете: «Видите, ничего страшного». А там правда было тесно. Впервые вспомнил, что кто-то придержал мне дверь."},
				{"name": "Андрей", "text": "Ты можешь выбрать, когда смотреть на сцену и когда уйти."},
				{"name": "Константин", "text": "Я сыну сказал, будто касса закрылась. Сегодня скажу как было. Если пойдём в воскресенье, возьмём крайние места."},
			], func() -> void: _sofia_leaves(_after_konstantin))

		7:
			set_objective("Дождись Анну и поговори с ней.")
			_sofia_enters()
		8:
			request_dialogue.emit([
				{"name":"Анна","text":"Я всё ещё хочу, чтобы он позвонил. Но сегодня я позвоню дочери. Попрошу прислать запись ещё раз."},
				{"name":"Андрей","text":"Если захотите, в следующий раз послушаем её вместе."},
			], func() -> void: _sofia_leaves(_after_anna))


func _after_anna() -> void:
	Sfx.play("memory", -12)
	request_dialogue.emit([
		{"name":"Андрей","text":"Анна уже ушла. В стекле за моей спиной открывается чужой глаз. Я оборачиваюсь, а кабинет уже пуст. Даже мой телефон лежит экраном вниз."},
	], func() -> void:
		Game.complete_session(4)
		request_transition.emit("last_night"))


func _after_sofia() -> void:
	# След чужого страха: в окне на несколько секунд открывается глаз.
	var eye := Node3D.new()
	eye.position = _window.position + Vector3(0, 0, 0.02)
	add_child(eye)
	var white := SphereMesh.new()
	white.radius = 0.32
	white.height = 0.2
	var em := Build.glow_mat(Color("#FFD23F"), 4.0)
	var e := Build.mesh(eye, white, Vector3.ZERO, em)
	e.scale = Vector3(1.0, 0.05, 1.0)
	var pupil := SphereMesh.new()
	pupil.radius = 0.13
	pupil.height = 0.08
	Build.mesh(e, pupil, Vector3(0, 0, 0.09), Build.mat(Color.BLACK))
	Sfx.play("spot_alarm", -8.0)
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(e, "scale:y", 0.6, 0.35)
	tw.tween_interval(2.5)
	tw.tween_property(e, "scale:y", 0.02, 0.25)
	tw.tween_callback(eye.queue_free)
	tw.tween_callback(func() -> void:
		show_message.emit("…показалось?")
		_ring_phone())


func _after_gleb() -> void:
	# След чужого страха: за дверью кабинета звенит цепь.
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_callback(func() -> void:
		Sfx.play("chain", 0.0)
		Sfx.play("growl", -12.0))
	tw.tween_interval(1.4)
	tw.tween_callback(func() -> void:
		Sfx.play("chain", -4.0)
		var shake := create_tween()
		for i in 4:
			shake.tween_property(_door_hinge, "rotation:y", 0.03, 0.06)
			shake.tween_property(_door_hinge, "rotation:y", 0.0, 0.06))
	tw.tween_interval(1.6)
	tw.tween_callback(func() -> void:
		show_message.emit("…за дверью звенит цепь? Там никого нет.")
		_ring_phone())


func _after_konstantin() -> void:
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(func() -> void:
		Sfx.play("shell_break", -14.0)
		show_message.emit("За окном на миг вспыхивает золотой свет."))
	tw.tween_interval(1.0)
	tw.tween_callback(_ring_phone)


func _ring_phone() -> void:
	Sfx.play("phone_ring", -4.0)
	var it := Interactable.new()
	it.prompt = "Ответить на звонок"
	it.position = Vector3(-1.95, 0, -3.0)
	it.radius = 2.4
	add_child(it)
	set_objective("Звонит телефон на столе.")
	it.interacted.connect(func() -> void:
		it.enabled = false
		request_dialogue.emit([
			{"name": "Вера Николаевна", "text": "Андрей, ты сегодня опять допоздна. Тяжёлый сеанс? Как ты?" if _stage() == 2 else ("Андрей, три тяжёлых сеанса подряд. Ты спишь вообще? Как ты?" if _stage() == 6 else "Андрей, это уже второй тяжёлый пациент за два дня. Ты спишь вообще? Как ты?")},
		], func() -> void:
			request_choice.emit("Вера Николаевна", "Как ты, Андрей?", ["Всё хорошо."], func(_i: int) -> void:
				request_dialogue.emit([
					{"name": "Вера Николаевна", "text": "Ну хорошо… Если что — звони. Ты не обязан справляться со всем один."},
				], func() -> void:
					if _stage() == 2:
						Game.complete_session(1)
						Game.flags["session1_wrapped"] = true
						request_transition.emit("next_day")
					elif _stage() == 4:
						Game.complete_session(2)
						Game.flags["session2_wrapped"] = true
						request_transition.emit("next_day")
					else:
						Game.complete_session(3)
						Game.flags["anna_admitted"] = true
						request_transition.emit("next_day"))))
	)
