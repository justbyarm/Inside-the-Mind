class_name Player
extends CharacterBody3D
## Андрей Ковалёв: ходьба, прыжок, камера от третьего лица,
## самообладание и красная телепатия (удар, телекинез, зрение).

signal composure_depleted
signal hurt

const SPEED := 5.0
const ACCEL := 12.0
const JUMP_VELOCITY := 5.5
const GRAVITY := 14.0
const MOUSE_SENS := 0.0025
const MAX_DT := 0.05

const ENERGY_REGEN := 10.0
const STRIKE_COST := 20.0
const TK_COST := 15.0
const VISION_COST := 5.0
## Сколько самообладания в секунду забирает прожектор (растёт, пока герой в луче).
var light_drain := 20.0
## Сколько секунд подряд герой стоит в луче.
var exposure := 0.0
## Сколько секунд прошло с последнего попадания в луч.
var since_lit := 99.0
var _step_dist := 0.0
var _walk_phase := 0.0
var _was_on_floor := true
var _fall_speed := 0.0

var composure := 100.0
var energy := 100.0
var controls_enabled := true
var checkpoint := Vector3.ZERO
## Сколько ещё секунд персонаж считается «в луче» (обновляют прожекторы).
var lit_timer := 0.0
## Неуязвимость после возвращения: прожекторы не видят героя.
var grace := 0.0
var projectile_script: Script = preload("res://scripts/projectile.gd")

var body_mesh: Node3D
var cam_rig: Node3D
var cam_pitch: Node3D
var spring: SpringArm3D
var camera: Camera3D
var yaw := 0.0
var pitch := -0.3

var held: RigidBody3D = null
var aimed: RigidBody3D = null
var nearest_interactable: Interactable = null
var _arm_flick := 0.0
## Насколько сейчас «горит» сила: 0 — спокойно, 1 — в полную мощь.
var power_glow := 0.0
var camera_distance := 7.0
var _hand_lights: Array[OmniLight3D] = []
var _hand_sparks: Array[GPUParticles3D] = []
var _eye_light: OmniLight3D


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3

	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)

	# Андрей: короткие тёмные волосы, белая рубашка, тёмно-серые широкие джинсы, светлые кроссовки.
	body_mesh = Build.humanoid(self, Vector3.ZERO, {
		"model": "male", "jacket": Color("#D8D6D0"), "trousers": Color("#3C3F45"), "skin": Color("#E9C6A8"),
		"hair": Color("#1A1411"), "hair_style": "short", "red_eyes": true,
		"collar": false, "buttons": true, "slim": 0.9, "leg_width": 1.25,
		"shoes": Color("#CFCDC7"), "sole": Color("#C9A57C"), "brows": Color("#1A1411"),
	})
	_setup_power_glow()

	var glow := OmniLight3D.new()
	glow.light_color = Color("#FFC97A")
	glow.light_energy = 0.7
	glow.omni_range = 3.0
	glow.position.y = 1.3
	add_child(glow)

	cam_rig = Node3D.new()
	cam_rig.top_level = true
	add_child(cam_rig)
	cam_pitch = Node3D.new()
	cam_rig.add_child(cam_pitch)
	spring = SpringArm3D.new()
	spring.spring_length = camera_distance
	spring.collision_mask = 1
	spring.margin = 0.3
	var sph := SphereShape3D.new()
	sph.radius = 0.3
	spring.shape = sph
	cam_pitch.add_child(spring)
	spring.add_excluded_object(get_rid())
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.current = true
	spring.add_child(camera)
	_update_camera_rig()


func set_checkpoint(pos: Vector3, facing_yaw := 0.0) -> void:
	checkpoint = pos
	global_position = pos
	yaw = facing_yaw
	body_mesh.rotation.y = facing_yaw
	velocity = Vector3.ZERO
	_update_camera_rig()


func respawn() -> void:
	release_held()
	global_position = checkpoint
	velocity = Vector3.ZERO
	composure = 100.0
	exposure = 0.0
	lit_timer = 0.0
	grace = 4.0
	get_tree().call_group("spotlights", "release_after_respawn")


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * MOUSE_SENS
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, -1.25, 0.6)

	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_distance = maxf(2.4,camera_distance-0.65)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_distance = minf(8.0,camera_distance+0.65)


func _physics_process(delta: float) -> void:
	delta = minf(delta, MAX_DT)
	spring.spring_length = lerpf(spring.spring_length,camera_distance,minf(delta*13,1))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		_fall_speed = maxf(_fall_speed, -velocity.y)

	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP_VELOCITY
			Sfx.play("step1", -8.0, 0.1)

	var dir := (Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y))
	if dir.length() > 1.0:
		dir = dir.normalized()
	var target := dir * SPEED
	velocity.x = lerpf(velocity.x, target.x, clampf(ACCEL * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target.z, clampf(ACCEL * delta, 0.0, 1.0))
	move_and_slide()

	if dir.length() > 0.1:
		var face := atan2(-dir.x, -dir.z)
		body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, face, clampf(10.0 * delta, 0.0, 1.0))
	_animate(delta)
	_update_power_glow(delta)

	if global_position.y < -15.0:
		respawn()

	_update_camera_rig()
	_update_telepathy(delta)
	_update_composure(delta)
	_update_interaction()


func _update_camera_rig() -> void:
	if cam_rig == null:
		return
	cam_rig.global_position = global_position + Vector3(0, 1.7, 0)
	cam_rig.rotation = Vector3(0, yaw, 0)
	cam_pitch.rotation = Vector3(pitch, 0, 0)


# --- Самообладание -------------------------------------------------------

func _update_composure(delta: float) -> void:
	if grace > 0.0:
		grace -= delta
		lit_timer = 0.0
	if not controls_enabled:
		lit_timer = 0.0
	if lit_timer > 0.0:
		lit_timer -= delta
		exposure += delta
		since_lit = 0.0
		# Чем дольше стоишь в луче, тем сильнее давит взгляд зала.
		composure -= (light_drain + minf(exposure, 3.0) * 2.5) * delta
	else:
		exposure = maxf(0.0, exposure - delta * 2.0)
		since_lit += delta
		if since_lit > 2.5:
			composure = minf(100.0, composure + 5.0 * delta)
	if composure <= 0.0:
		composure = 0.0
		composure_depleted.emit()


func is_lit() -> bool:
	return lit_timer > 0.0


func take_composure_damage(amount: float) -> void:
	composure = maxf(0.0, composure - amount)
	hurt.emit()
	if composure <= 0.0:
		composure_depleted.emit()


# --- Телепатия -------------------------------------------------------------

func aim_ray(length := 40.0) -> Dictionary:
	var from := camera.global_position
	var to := from + (-camera.global_transform.basis.z) * length
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


func aim_point(length := 40.0) -> Vector3:
	var hit := aim_ray(length)
	if hit.is_empty():
		return camera.global_position + (-camera.global_transform.basis.z) * length
	return hit.position


func _update_telepathy(delta: float) -> void:
	var can_use := controls_enabled

	# Телепатическое зрение (Q, удерживать)
	var want_vision := can_use and Input.is_action_pressed("vision") and energy > 0.0
	if want_vision and not Game.vision_active:
		Sfx.play("vision_on", -6.0)
	Game.vision_active = want_vision
	if want_vision:
		energy -= VISION_COST * delta

	# Телекинез (ПКМ, удерживать)
	if held == null:
		var hit := aim_ray(25.0) if can_use else {}
		var candidate: RigidBody3D = null
		if not hit.is_empty() and hit.collider is RigidBody3D and hit.collider.is_in_group("movable"):
			candidate = hit.collider
		if candidate != aimed:
			Build.set_highlight(aimed, false)
			aimed = candidate
			Build.set_highlight(aimed, aimed != null)
		if aimed != null and can_use and Input.is_action_pressed("telekinesis") and energy > 5.0:
			held = aimed
			held.gravity_scale = 0.0
			Sfx.set_loop("tk_loop", -10.0)
	else:
		if not can_use or not Input.is_action_pressed("telekinesis") or energy <= 0.0 \
				or held.global_position.distance_to(global_position) > 12.0:
			release_held()
		else:
			energy -= TK_COST * delta
			var fwd := -camera.global_transform.basis.z
			var hold_point := global_position + Vector3(0, 1.3, 0) + fwd * 4.0
			var v := (hold_point - held.global_position) * 10.0
			if v.length() > 14.0:
				v = v.normalized() * 14.0
			held.linear_velocity = v
			held.angular_velocity *= 0.85
			Build.set_highlight(held, true)

	# Телепатический удар (ЛКМ)
	if can_use and Input.is_action_just_pressed("strike") and held == null and energy >= STRIKE_COST:
		energy -= STRIKE_COST
		_spawn_strike()

	if lit_timer <= 0.0 and not want_vision and held == null:
		energy = minf(100.0, energy + ENERGY_REGEN * delta)
	energy = clampf(energy, 0.0, 100.0)


func release_held() -> void:
	Sfx.set_loop("tk_loop", -80.0)
	if held != null and is_instance_valid(held):
		held.gravity_scale = 1.0
		Build.set_highlight(held, false)
	held = null


func _spawn_strike() -> void:
	var p: Area3D = projectile_script.new()
	var origin := global_position + Vector3(0, 1.3, 0)
	var target := aim_point()
	p.direction = (target - origin).normalized()
	p.source = self
	# Помощь в прицеливании: если цель (босс) почти под прицелом — бьём в неё.
	# Но если прицел уже точно на чём-то «ударяемом» (например, столб для цепи) — не мешаем.
	var direct := aim_ray()
	var direct_hit: bool = not direct.is_empty() and (direct.collider as Object).has_meta("hit_target")
	var cam_dir := -camera.global_transform.basis.z
	var best_dot := cos(deg_to_rad(14.0)) if not direct_hit else 2.0
	for t in get_tree().get_nodes_in_group("telepathy_targets"):
		var n := t as Node3D
		if n == null or not n.visible:
			continue
		var d := cam_dir.dot((n.global_position - camera.global_position).normalized())
		if d > best_dot:
			best_dot = d
			p.target = n
			p.direction = (n.global_position - origin).normalized()
	get_parent().add_child(p)
	p.global_position = origin + p.direction * 0.6
	Sfx.play("strike", -4.0, 0.08)
	_arm_flick = 0.35


# --- Взаимодействие (E) ------------------------------------------------------

func _update_interaction() -> void:
	nearest_interactable = null
	if not controls_enabled:
		return
	var best := INF
	for n in get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it == null or not it.is_available():
			continue
		var d := it.global_position.distance_to(global_position)
		if d < it.radius and d < best:
			best = d
			nearest_interactable = it
	if nearest_interactable != null and Input.is_action_just_pressed("interact"):
		nearest_interactable.interact()


# --- Анимация и шаги -----------------------------------------------------------

func _animate(delta: float) -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and _fall_speed > 4.0:
		Sfx.play("land", -6.0 + minf(_fall_speed - 4.0, 6.0), 0.1)
	if on_floor:
		_fall_speed = 0.0
	_was_on_floor = on_floor
	var model := body_mesh.get_node_or_null("Model") as HumanModel
	if model and model.has_anims():
		_animate_model(model, hv, on_floor, delta)
		return
	var amount := clampf(hv / SPEED, 0.0, 1.0) if on_floor else 0.3
	_walk_phase += hv * delta * 2.2
	Build.pose_walk(body_mesh, _walk_phase, amount)
	if not on_floor:
		var hips := body_mesh.get_node("Hips") as Node3D
		(hips.get_node("ThighL") as Node3D).rotation.x = 0.5
		(hips.get_node("ThighR") as Node3D).rotation.x = -0.2
	# Жест рукой при телепатии.
	var arm := body_mesh.get_node("Hips/Torso/ArmR") as Node3D
	if held != null or _arm_flick > 0.0:
		arm.rotation.x = lerpf(arm.rotation.x, 1.4, clampf(delta * 14.0, 0.0, 1.0))
	_arm_flick = maxf(0.0, _arm_flick - delta)
	if Game.vision_active:
		var arm_l := body_mesh.get_node("Hips/Torso/ArmL") as Node3D
		arm_l.rotation.x = 1.2
		arm_l.rotation.z = 0.4
	else:
		(body_mesh.get_node("Hips/Torso/ArmL") as Node3D).rotation.z = 0.0
	# Шаги.
	if on_floor and hv > 0.5:
		_step_dist += hv * delta
		if _step_dist > 1.7:
			_step_dist = 0.0
			Sfx.play("step1" if randf() < 0.5 else "step2", -12.0, 0.12)


## Настоящие анимации (Universal Animation Library) + жесты силы поверх них.
func _animate_model(model: HumanModel, hv: float, on_floor: bool, delta: float) -> void:
	model.locomote(hv, on_floor, velocity.y)
	var arm := body_mesh.get_node("Hips/Torso/ArmR") as Node3D
	var cast := held != null or _arm_flick > 0.0
	arm.rotation.x = lerpf(arm.rotation.x, 1.4 if cast else 0.0, clampf(delta * 14.0, 0.0, 1.0))
	model.arm_override_r = clampf(arm.rotation.x / 1.4, 0.0, 1.0)
	_arm_flick = maxf(0.0, _arm_flick - delta)
	var arm_l := body_mesh.get_node("Hips/Torso/ArmL") as Node3D
	arm_l.rotation = Vector3(1.2, 0, 0.4)
	model.arm_override_l = move_toward(model.arm_override_l, 1.0 if Game.vision_active else 0.0, delta * 6.0)
	if on_floor and hv > 0.5:
		_step_dist += hv * delta
		if _step_dist > 1.7:
			_step_dist = 0.0
			Sfx.play("step1" if randf() < 0.5 else "step2", -12.0, 0.12)


# --- Красное свечение глаз и рук при использовании силы ---------------------------

func _setup_power_glow() -> void:
	for side in ["L", "R"]:
		var hand := body_mesh.get_node("Hips/Torso/Arm%s/Hand" % side) as Node3D
		var l := OmniLight3D.new()
		l.light_color = Game.RED
		l.light_energy = 0.0
		l.omni_range = 2.5
		hand.add_child(l)
		_hand_lights.append(l)
		var sp := GPUParticles3D.new()
		sp.amount = 24
		sp.lifetime = 0.5
		sp.emitting = false
		sp.local_coords = false
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.08
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 180.0
		pm.initial_velocity_min = 0.2
		pm.initial_velocity_max = 0.8
		pm.gravity = Vector3(0, 0.6, 0)
		pm.scale_min = 0.5
		pm.scale_max = 1.0
		sp.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.04, 0.04)
		var qm := Build.glow_mat(Game.RED, 6.0)
		qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		q.material = qm
		sp.draw_pass_1 = q
		hand.add_child(sp)
		_hand_sparks.append(sp)
	var head := body_mesh.get_node("Hips/Torso/Head") as Node3D
	_eye_light = OmniLight3D.new()
	_eye_light.light_color = Game.RED
	_eye_light.light_energy = 0.0
	_eye_light.omni_range = 0.8
	_eye_light.position = Vector3(0, 0.01, -0.35)
	_eye_light.light_specular = 0.0
	head.add_child(_eye_light)


func _update_power_glow(delta: float) -> void:
	var using := held != null or Game.vision_active or _arm_flick > 0.0
	power_glow = move_toward(power_glow, 1.0 if using else 0.0, delta * (6.0 if using else 2.0))
	var eye_mat: StandardMaterial3D = body_mesh.get_meta("eye_mat")
	eye_mat.emission_energy_multiplier = 0.5 + power_glow * 8.0
	_eye_light.light_energy = power_glow * 1.2
	var both_hands := Game.vision_active
	for i in 2:
		var hm: StandardMaterial3D = body_mesh.get_meta("hand_mat_" + ("l" if i == 0 else "r"))
		var g := power_glow if (i == 1 or both_hands) else 0.0
		hm.emission_enabled = g > 0.01
		hm.emission = Game.RED
		hm.emission_energy_multiplier = g * 5.0
		_hand_lights[i].light_energy = g * 2.2
		_hand_sparks[i].emitting = g > 0.3
