class_name HumanModel
extends Node3D
## Настоящая 3D-модель человека (Quaternius Universal Base Characters, CC0) со скелетом.
## Снаружи выглядит как старый «человек из простых форм»: у корня есть узлы-суставы
## Hips/Torso/Head/ArmL/ArmR/ThighL/ThighR/ShinL/ShinR, которые крутит существующий код
## анимации. Этот узел каждый кадр переносит их повороты на кости модели.

const DIR := "res://models/ubc/"
const BODY := {"male": "Superhero_Male_FullBody.gltf", "female": "Superhero_Female_FullBody.gltf"}
const SKIN_TEX := {"male": "T_Superhero_Male_Ligh.png", "female": "T_Superhero_Female_Light_BaseColor.png"}
const HAIR := {"buns": "hair/Hair_Buns.gltf", "short": "hair/Hair_SimpleParted.gltf", "long": "hair/Hair_Long.gltf", "buzzed": "hair/Hair_Buzzed.gltf"}
const ARM_DOWN := 1.36  # рад: из T-позы руки опускаются вдоль тела

const UAL := "res://models/ual/UAL1_Standard.glb"
const MANNEQUIN_PELVIS := 0.96
static var _scene_cache := {}
static var _anim_lib: AnimationLibrary = null
static var _anim_tried := false
static var curl_axis := Vector3.FORWARD
static var _mean_cache := {}

var skel: Skeleton3D
var _root: Node3D
var _px := {}          # имя сустава -> Node3D
var _hips_rest := Vector3.ZERO
var _conv := Quaternion.IDENTITY   # поворот из пространства корня в пространство скелета
var _conv_basis := Basis.IDENTITY  # то же с масштабом (для смещений)
var _bones := {}       # имя кости -> индекс
var _bg := {}          # индекс -> глобальный поворот покоя
var _rl := {}          # индекс -> локальный поворот покоя
var _pelvis_rest_pos := Vector3.ZERO
var _curl := Vector3.FORWARD
var _ap: AnimationPlayer
var _state := ""
var arm_override_l := 0.0
var arm_override_r := 0.0


static func available(kind: String) -> bool:
	return BODY.has(kind) and FileAccess.file_exists(DIR + BODY[kind])


## Загружает glTF: через импорт редактора, а если его нет — напрямую с диска.
static func load_scene(path: String) -> Node3D:
	if _scene_cache.has(path):
		return (_scene_cache[path] as PackedScene).instantiate()
	# Всегда грузим glTF напрямую: так структура модели не зависит от настроек импорта редактора.
	var ps: PackedScene = null
	if true:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(path, st) != OK:
			return null
		var n := doc.generate_scene(st)
		ps = PackedScene.new()
		ps.pack(n)
		n.free()
	_scene_cache[path] = ps
	return ps.instantiate()


## Библиотека анимаций Quaternius (Universal Animation Library, CC0), если она есть в проекте.
## Оставляем только повороты костей (+ положение таза), чтобы не менять пропорции модели.
static func anim_library() -> AnimationLibrary:
	if _anim_tried:
		return _anim_lib
	_anim_tried = true
	if not FileAccess.file_exists(UAL):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(UAL, st) != OK:
		return null
	var root := doc.generate_scene(st)
	var ap := _find_player(root)
	if ap == null:
		root.free()
		return null
	var lib := AnimationLibrary.new()
	for an in ap.get_animation_list():
		var a := (ap.get_animation(an) as Animation).duplicate(true) as Animation
		for t in range(a.get_track_count() - 1, -1, -1):
			var tt := a.track_get_type(t)
			var sub := String(a.track_get_path(t).get_concatenated_subnames())
			if tt == Animation.TYPE_SCALE_3D or (tt == Animation.TYPE_POSITION_3D and sub != "pelvis"):
				a.remove_track(t)
		if String(an).ends_with("_Loop") or String(an).ends_with("Idle"):
			a.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(String(an).get_file(), a)
	root.free()
	_anim_lib = lib
	return lib


static func _find_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_player(c)
		if r:
			return r
	return null


static func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skel(c)
		if r:
			return r
	return null


static func _tex_mean(t: Texture2D) -> Color:
	if t == null:
		return Color(0.5, 0.5, 0.5)
	if _mean_cache.has(t):
		return _mean_cache[t]
	var img := t.get_image()
	if img == null:
		return Color(0.5, 0.5, 0.5)
	if img.is_compressed():
		img.decompress()
	img = img.duplicate()
	img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	var c := img.get_pixel(0, 0)
	_mean_cache[t] = c
	return c


static func _tint(want: Color, mean: Color, lo := 0.3, hi := 1.8) -> Color:
	return Color(clampf(want.r / maxf(mean.r, 0.02), lo, hi), clampf(want.g / maxf(mean.g, 0.02), lo, hi), clampf(want.b / maxf(mean.b, 0.02), lo, hi))


## Собирает модель внутри root (root уже в дереве). colors — как у Build.humanoid.
func setup(root: Node3D, kind: String, colors: Dictionary, height: float) -> void:
	_root = root
	_curl = curl_axis
	var body := load_scene(DIR + BODY[kind])
	add_child(body)
	skel = _find_skel(body)
	# Модель смотрит в +Z, а наши персонажи — в -Z.
	rotation.y = PI
	var aabb_h := 1.82 if kind == "male" else 1.78
	scale = Vector3.ONE * (height / aabb_h)

	for i in skel.get_bone_count():
		_bones[skel.get_bone_name(i)] = i
		_bg[i] = skel.get_bone_global_rest(i).basis.get_rotation_quaternion()
		_rl[i] = skel.get_bone_rest(i).basis.get_rotation_quaternion()
	var to_skel := root.global_transform.affine_inverse() * skel.global_transform
	_conv = to_skel.basis.get_rotation_quaternion()
	_conv_basis = to_skel.basis
	_pelvis_rest_pos = skel.get_bone_rest(_bones["pelvis"]).origin

	var lib := anim_library()
	if lib:
		_ap = AnimationPlayer.new()
		_ap.name = "Anim"
		body.add_child(_ap)
		_ap.add_animation_library("", lib)
		_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		# Анимации сняты на манекене с тазом на высоте 0.96 м — подгоняем под эту модель.
		skel.motion_scale = _pelvis_rest_pos.length() / MANNEQUIN_PELVIS
		play_state("Idle_Loop", 0.0)
	if colors.get("child", false):
		# Детские пропорции: голова крупнее относительно тела.
		skel.set_bone_pose_scale(_bones["Head"], Vector3.ONE * 1.35)
		skel.set_bone_pose_scale(_bones["neck_01"], Vector3(0.85, 0.85, 0.85))
	_dress(kind, colors)
	_add_hair(colors)
	_make_proxies(colors, to_skel)
	process_priority = 100
	if _ap:
		_ap.advance(0.0)
		_sync_handles()
	else:
		_apply()


# --- Внешность ---------------------------------------------------------------

func _dress(kind: String, colors: Dictionary) -> void:
	var body_mi: MeshInstance3D = null
	var eyes_mi: MeshInstance3D = null
	var brows_mi: MeshInstance3D = null
	for c in skel.get_children():
		if c is MeshInstance3D:
			var nm := String(c.name).to_lower()
			if nm.begins_with("eyes") or nm == "face.001":
				eyes_mi = c
			elif nm.begins_with("eyebrows") or nm == "face":
				brows_mi = c
			else:
				body_mi = c
	# На мужской модели меши лица названы Face/Face.001 — уточняем по материалу.
	for c in skel.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh.get_surface_count() > 0:
			var m := (c as MeshInstance3D).mesh.surface_get_material(0)
			if m and String(m.resource_name).contains("Eyes"):
				eyes_mi = c
			elif m and String(m.resource_name).contains("Hair"):
				brows_mi = c
			elif m:
				body_mi = c

	# Тело: зоны одежды по весам костей.
	var src_mat := body_mi.mesh.surface_get_material(0) as StandardMaterial3D
	var skin_tex: Texture2D = src_mat.albedo_texture if src_mat else null
	var light_path: String = DIR + SKIN_TEX[kind]
	var light := Build._photo_tex(light_path)
	if light:
		skin_tex = light
	body_mi.mesh = _paint_zones(body_mi)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/clothed_skin.gdshader")
	sm.set_shader_parameter("skin_albedo", skin_tex)
	if src_mat:
		sm.set_shader_parameter("skin_normal", src_mat.normal_texture)
		sm.set_shader_parameter("skin_rough", src_mat.roughness_texture)
	sm.set_shader_parameter("skin_tint", _tint(colors.get("skin", Color("#E9C6A8")), _tex_mean(skin_tex), 0.05, 1.5))
	sm.set_shader_parameter("top_color", colors.get("jacket", Color("#1E2A4A")))
	sm.set_shader_parameter("bottom_color", colors.get("trousers", Color("#222226")))
	sm.set_shader_parameter("shoe_color", colors.get("shoes", Color("#151515")))
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	noise.fractal_octaves = 4
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = noise
	sm.set_shader_parameter("cloth_noise", nt)
	var nn := NoiseTexture2D.new()
	nn.width = 256
	nn.height = 256
	nn.seamless = true
	nn.as_normal_map = true
	nn.bump_strength = 1.5
	nn.noise = noise
	sm.set_shader_parameter("cloth_normal", nn)
	body_mi.material_override = sm

	# Глаза (у Андрея — красные, светятся силой).
	var eye_mat: StandardMaterial3D
	if eyes_mi:
		var em := eyes_mi.mesh.surface_get_material(0) as StandardMaterial3D
		eye_mat = em.duplicate() if em else StandardMaterial3D.new()
		eyes_mi.material_override = eye_mat
	else:
		eye_mat = StandardMaterial3D.new()
	if colors.get("red_eyes", false):
		eye_mat.albedo_color = Color(1.0, 0.55, 0.55)
	eye_mat.emission_enabled = true
	eye_mat.emission = Game.RED if colors.get("red_eyes", false) else Color.BLACK
	eye_mat.emission_energy_multiplier = 0.0
	_root.set_meta("eye_mat", eye_mat)

	if brows_mi and colors.has("brows"):
		var bm := (brows_mi.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		bm.albedo_color = _tint(colors["brows"], _tex_mean(bm.albedo_texture), 0.05, 1.5)
		brows_mi.material_override = bm


## Раскрашивает вершины по зонам: верх / низ / обувь (по весам костей).
func _paint_zones(mi: MeshInstance3D) -> ArrayMesh:
	var mesh := mi.mesh
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var nv := verts.size()
	var per := bones.size() / maxi(nv, 1)
	var skin := mi.skin
	var zone_of := {}
	for bi in skin.get_bind_count():
		var bn := String(skin.get_bind_name(bi))
		if bn == "":
			bn = skel.get_bone_name(skin.get_bind_bone(bi))
		var z := -1
		if bn.begins_with("spine") or bn.begins_with("clavicle") or bn.begins_with("upperarm") or bn.begins_with("lowerarm"):
			z = 0
		elif bn == "pelvis" or bn.begins_with("thigh") or bn.begins_with("calf"):
			z = 1
		elif bn.begins_with("foot") or bn.begins_with("ball"):
			z = 2
		zone_of[bi] = z
	var cols := PackedColorArray()
	cols.resize(nv)
	for v in nv:
		var acc := [0.0, 0.0, 0.0]
		for k in per:
			var w := weights[v * per + k]
			if w <= 0.0:
				continue
			var z: int = zone_of.get(bones[v * per + k], -1)
			if z >= 0:
				acc[z] += w
		cols[v] = Color(acc[0], acc[1], acc[2], 1.0)
	arrays[Mesh.ARRAY_COLOR] = cols
	for ci in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		arrays[ci] = null
	var flags := 0
	if per == 8:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return out


func _add_hair(colors: Dictionary) -> void:
	var style: String = colors.get("hair_style", "short")
	if not HAIR.has(style):
		return
	var hs := load_scene(DIR + HAIR[style])
	if hs == null:
		return
	var hs_skel := _find_skel(hs)
	for c in hs_skel.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var skin := mi.skin
			mi.owner = null
			hs_skel.remove_child(mi)
			skel.add_child(mi)
			mi.skin = skin
			mi.skeleton = NodePath("..")
			var m := (mi.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
			m.albedo_color = _tint(colors.get("hair", Color("#1A1411")), _tex_mean(m.albedo_texture), 0.05, 1.5)
			mi.material_override = m
	hs.free()


# --- Суставы-«ручки» для старого кода анимации ---------------------------------

func _bone_pos_root(name: String, to_skel: Transform3D) -> Vector3:
	return to_skel * skel.get_bone_global_rest(_bones[name]).origin


func _make_proxies(colors: Dictionary, to_skel: Transform3D) -> void:
	var pelvis := _bone_pos_root("pelvis", to_skel)
	var spine := _bone_pos_root("spine_01", to_skel)
	var head := _bone_pos_root("Head", to_skel)
	var hips := _mk("Hips", _root, pelvis)
	_hips_rest = hips.position
	_root.set_meta("hip_y", hips.position.y)
	var torso := _mk("Torso", hips, spine - pelvis)
	_mk("Head", torso, head - spine)
	for side in ["l", "r"]:
		var up := _bone_pos_root("upperarm_" + side, to_skel)
		var arm := _mk("ArmL" if side == "l" else "ArmR", torso, up - spine)
		var hand_mat := StandardMaterial3D.new()
		hand_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hand_mat.albedo_color = Color.BLACK
		hand_mat.metallic_specular = 0.0
		hand_mat.roughness = 1.0
		hand_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var hs := SphereMesh.new()
		hs.radius = 0.07
		hs.height = 0.14
		var hmi := MeshInstance3D.new()
		hmi.name = "Hand"
		hmi.mesh = hs
		hmi.material_override = hand_mat
		hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(hmi)
		hmi.position = Vector3(0, -0.6, 0)
		_root.set_meta("hand_mat_" + side, hand_mat)
		var th := _bone_pos_root("thigh_" + side, to_skel)
		var ca := _bone_pos_root("calf_" + side, to_skel)
		var thigh := _mk("ThighL" if side == "l" else "ThighR", hips, th - pelvis)
		_mk("ShinL" if side == "l" else "ShinR", thigh, ca - th)


func _mk(n: String, parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = n
	j.position = pos
	parent.add_child(j)
	_px[n] = j
	return j


# --- Перенос поворотов на кости ------------------------------------------------

func has_anims() -> bool:
	return _ap != null


## Включить анимацию (с плавным переходом), если она ещё не играет.
func play_state(n: String, blend := 0.25, speed := 1.0) -> void:
	if _ap == null or not _ap.has_animation(n):
		return
	_ap.speed_scale = speed
	if _state == n:
		return
	_state = n
	_ap.play(n, blend)


## Сесть: таз анимации «сидя» смещён назад — сдвигаем корень, чтобы таз оказался там,
## где стоял корень (центр сиденья).
func sit_here(back := 0.0, anim := "Sitting_Idle_Loop") -> void:
	play_state(anim, 0.0)
	_ap.advance(0.0)
	# back — насколько глубже (к спинке) сесть: иначе голени уходят внутрь сиденья.
	var seat := _root.global_position + _root.global_basis.z.normalized() * back
	var pelvis := skel.global_transform * skel.get_bone_global_pose(_bones["pelvis"]).origin
	var d := pelvis - seat
	d.y = 0.0
	_root.global_position -= d


## Ходьба/бег/прыжок по скорости (м/с).
func locomote(speed: float, on_floor: bool, vy := 0.0) -> void:
	if not on_floor:
		play_state("Jump_Start" if vy > 2.0 and _state != "Jump_Loop" else "Jump_Loop", 0.15)
	elif speed < 0.25:
		play_state("Idle_Loop", 0.3)
	elif speed < 2.4:
		play_state("Walk_Loop", 0.25, clampf(speed / 1.5, 0.6, 1.6))
	elif speed < 5.6:
		play_state("Jog_Fwd_Loop", 0.25, clampf(speed / 3.8, 0.7, 1.5))
	else:
		play_state("Sprint_Loop", 0.25, clampf(speed / 6.5, 0.7, 1.4))


func _process(delta: float) -> void:
	if _ap == null:
		_apply()
		return
	_ap.advance(delta)
	# Поверх анимации: наклон головы и жесты руками (сила Андрея).
	_add_bone("neck_01", Quaternion.IDENTITY.slerp(_q("Head"), 0.4))
	_add_bone("Head", Quaternion.IDENTITY.slerp(_q("Head"), 0.6))
	if arm_override_r > 0.01:
		_blend_bone("upperarm_r", _q("ArmR") * Quaternion(Vector3.FORWARD, ARM_DOWN), arm_override_r)
		_blend_bone("lowerarm_r", Quaternion(Vector3.UP, 0.15), arm_override_r)
	if arm_override_l > 0.01:
		_blend_bone("upperarm_l", _q("ArmL") * Quaternion(Vector3.FORWARD, -ARM_DOWN), arm_override_l)
		_blend_bone("lowerarm_l", Quaternion(Vector3.UP, -0.15), arm_override_l)
	_sync_handles()


func _target_local(bone: String, d_root: Quaternion) -> Quaternion:
	var i: int = _bones[bone]
	var d := _conv * d_root * _conv.inverse()
	var bg: Quaternion = _bg[i]
	return (_rl[i] as Quaternion) * (bg.inverse() * d * bg)


## Добавочный поворот поверх анимации (в пространстве корня).
func _add_bone(bone: String, d_root: Quaternion) -> void:
	if not _bones.has(bone):
		return
	var i: int = _bones[bone]
	var d := _conv * d_root * _conv.inverse()
	var bg: Quaternion = _bg[i]
	skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i) * (bg.inverse() * d * bg))


func _blend_bone(bone: String, d_root: Quaternion, w: float) -> void:
	if not _bones.has(bone):
		return
	var i: int = _bones[bone]
	skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i).slerp(_target_local(bone, d_root), clampf(w, 0.0, 1.0)))


func _sync_handles() -> void:
	var head_px := _px["Head"] as Node3D
	head_px.global_position = skel.global_transform * skel.get_bone_global_pose(_bones["Head"]).origin + _root.global_basis.y * 0.08
	for side in ["l", "r"]:
		var hand := (_px["ArmL" if side == "l" else "ArmR"] as Node3D).get_node("Hand") as Node3D
		hand.global_position = skel.global_transform * skel.get_bone_global_pose(_bones["middle_01_" + side]).origin


func _q(n: String) -> Quaternion:
	return (_px[n] as Node3D).quaternion


func _pose_bone(bone: String, d_root: Quaternion) -> void:
	if not _bones.has(bone):
		return
	var i: int = _bones[bone]
	var d := _conv * d_root * _conv.inverse()
	var bg: Quaternion = _bg[i]
	skel.set_bone_pose_rotation(i, (_rl[i] as Quaternion) * (bg.inverse() * d * bg))


func _apply() -> void:
	if skel == null:
		return
	var I := Quaternion.IDENTITY
	_pose_bone("pelvis", _q("Hips"))
	var t := _q("Torso")
	for b in ["spine_01", "spine_02", "spine_03"]:
		_pose_bone(b, I.slerp(t, 1.0 / 3.0))
	var h := _q("Head")
	_pose_bone("neck_01", I.slerp(h, 0.4))
	_pose_bone("Head", I.slerp(h, 0.6))
	var down_l := Quaternion(Vector3.FORWARD, -ARM_DOWN)  # левая рука (−X) вниз
	var down_r := Quaternion(Vector3.FORWARD, ARM_DOWN)
	_pose_bone("upperarm_l", _q("ArmL") * down_l)
	_pose_bone("upperarm_r", _q("ArmR") * down_r)
	_pose_bone("lowerarm_l", Quaternion(Vector3.UP, -0.3))
	_pose_bone("lowerarm_r", Quaternion(Vector3.UP, 0.3))
	_pose_bone("thigh_l", _q("ThighL"))
	_pose_bone("thigh_r", _q("ThighR"))
	_pose_bone("calf_l", (_px["ShinL"] as Node3D).quaternion)
	_pose_bone("calf_r", (_px["ShinR"] as Node3D).quaternion)
	# Расслабленные пальцы.
	for side in ["l", "r"]:
		for f in ["index", "middle", "ring", "pinky"]:
			for k in ["01", "02", "03"]:
				_set_local_curl("%s_%s_%s" % [f, k, side], 0.35)
	# Таз (присед/подпрыгивание при ходьбе).
	var hips := _px["Hips"] as Node3D
	var delta_root := hips.position - _hips_rest
	var pi: int = _bones["pelvis"]
	var parent := skel.get_bone_parent(pi)
	var pb := skel.get_bone_global_rest(parent).basis if parent >= 0 else Basis.IDENTITY
	skel.set_bone_pose_position(pi, _pelvis_rest_pos + pb.inverse() * (_conv_basis.inverse() * delta_root))
	_sync_handles()


func _set_local_curl(bone: String, amount: float) -> void:
	if not _bones.has(bone):
		return
	var i: int = _bones[bone]
	# Сгиб пальца вокруг его локальной оси Z (у этого рига ось сгиба — Z).
	skel.set_bone_pose_rotation(i, (_rl[i] as Quaternion) * Quaternion(_curl, amount))
