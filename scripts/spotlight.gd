class_name TheaterSpotlight
extends Node3D
## Прожектор. Луч ходит по залу; если заметит героя — «захватывает» его,
## краснеет и преследует, пока герой не спрячется за декорацией.

signal locked_on(spot: TheaterSpotlight)

const COLOR_CALM := Color("#FFF3C4")
const COLOR_LOCK := Color("#FF5A4A")

@export var center := Vector3.ZERO
@export var radius := Vector2(6, 4)
@export var speed := 0.5
@export var phase := 0.0
@export var angle_deg := 13.0
@export var light_range := 34.0

var light: SpotLight3D
var cone: MeshInstance3D
var cone_mesh: CylinderMesh
var cone_mat: StandardMaterial3D
var _t := 0.0
var target := Vector3.ZERO
## Насколько луч «вцепился» в героя: 0 — ходит по маршруту, 1 — преследует.
var lock := 0.0
var locked := false
var _seen_time := 0.0
var _lost_time := 0.0
var _chase_time := 0.0
var _cooldown := 0.0
## Множитель агрессии (в битве растёт).
var aggression := 1.0
## Максимальная скорость пятна луча (м/с). Герой бегает быстрее — от луча можно убежать.
var beam_speed := 2.8
## Одновременно героя может преследовать только один прожектор.
static var current_locker: TheaterSpotlight = null
## После любой погони все прожекторы дают передышку.
static var next_lock_allowed_ms := 0


func _ready() -> void:
	add_to_group("spotlights")
	light = SpotLight3D.new()
	light.light_color = COLOR_CALM
	light.light_energy = 5.0
	light.spot_range = light_range
	light.spot_angle = angle_deg
	light.spot_attenuation = 0.25
	light.shadow_enabled = true
	light.light_volumetric_fog_energy = 2.0
	add_child(light)

	cone_mesh = CylinderMesh.new()
	cone_mesh.top_radius = 0.2
	cone_mesh.radial_segments = 32
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false
	cone_mat = StandardMaterial3D.new()
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone_mat.albedo_color = Color(COLOR_CALM, 0.025 if Level.is_forward_plus() else 0.045)
	cone = MeshInstance3D.new()
	cone.mesh = cone_mesh
	cone.material_override = cone_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.rotation.x = PI / 2.0
	add_child(cone)

	# Корпус прожектора.
	var housing := CylinderMesh.new()
	housing.top_radius = 0.32
	housing.bottom_radius = 0.45
	housing.height = 0.8
	var h := Build.mesh(self, housing, Vector3(0, 0, 0.4), Build.surface("metal", Color("#2A2A2E")))
	h.rotation.x = PI / 2.0
	var lens := CylinderMesh.new()
	lens.top_radius = 0.3
	lens.bottom_radius = 0.3
	lens.height = 0.02
	var l := Build.mesh(self, lens, Vector3(0, 0, -0.01), Build.glow_mat(COLOR_CALM, 6.0))
	l.rotation.x = PI / 2.0


func _physics_process(delta: float) -> void:
	_t += delta * speed * aggression
	var route := center + Vector3(cos(_t + phase) * radius.x, 0, sin((_t + phase) * 0.7) * radius.y)
	var p := get_tree().get_first_node_in_group("player") as Player

	var sees := false
	if p != null and p.grace <= 0.0 and p.controls_enabled:
		sees = is_lighting(p.global_position + Vector3(0, 1.0, 0), p)

	_cooldown = maxf(0.0, _cooldown - delta)
	var free_to_lock := (current_locker == null or not is_instance_valid(current_locker) or current_locker == self) \
		and Time.get_ticks_msec() >= next_lock_allowed_ms
	if sees:
		_seen_time += delta
		_lost_time = 0.0
		if not locked and _cooldown <= 0.0 and free_to_lock and _seen_time > 0.6 / aggression:
			locked = true
			_chase_time = 0.0
			current_locker = self
			locked_on.emit(self)
	else:
		_seen_time = maxf(0.0, _seen_time - delta)
		_lost_time += delta
	if locked:
		_chase_time += delta
		# Луч теряет героя, если тот спрятался или убегал достаточно долго.
		if _lost_time > 1.2 or _chase_time > 3.0 * aggression:
			_release_lock()

	lock = move_toward(lock, 1.0 if locked else 0.0, delta * (2.0 if locked else 1.0))
	var goal := route
	if p != null and locked:
		goal = Vector3(p.global_position.x, p.global_position.y, p.global_position.z)
	if target == Vector3.ZERO:
		target = goal
	else:
		# Пятно луча движется с ограниченной скоростью — от него можно убежать.
		var max_step := (beam_speed * aggression + (0.0 if locked else 2.0)) * delta
		target = target.move_toward(goal, max_step)

	var to_t := target - global_position
	if to_t.length() > 0.1:
		var up := Vector3.UP if absf(to_t.normalized().y) < 0.99 else Vector3.FORWARD
		look_at(target, up)

	var c := COLOR_CALM.lerp(COLOR_LOCK, lock)
	light.light_color = c
	light.light_energy = 5.0 + lock * 3.0
	cone_mat.albedo_color = Color(c, cone_mat.albedo_color.a)

	var d := minf(global_position.distance_to(target) + 1.0, light_range)
	cone_mesh.height = d
	cone_mesh.bottom_radius = tan(deg_to_rad(angle_deg)) * d
	cone.position = Vector3(0, 0, -d / 2.0)

	if sees and p != null:
		p.lit_timer = 0.15
		p.light_drain = 14.0 + lock * 10.0


func _release_lock() -> void:
	locked = false
	_cooldown = 7.0 / aggression
	_seen_time = 0.0
	if current_locker == self:
		current_locker = null
	next_lock_allowed_ms = Time.get_ticks_msec() + 5000


## Герой потерял самообладание и вернулся к началу: все прожекторы отпускают его.
func release_after_respawn() -> void:
	locked = false
	lock = 0.0
	_seen_time = 0.0
	_lost_time = 0.0
	_cooldown = 6.0
	current_locker = null
	next_lock_allowed_ms = Time.get_ticks_msec() + 6000


func _exit_tree() -> void:
	if current_locker == self:
		current_locker = null


## Освещает ли прожектор точку (и не закрыта ли она чем-нибудь).
func is_lighting(point: Vector3, exclude: CollisionObject3D = null) -> bool:
	var to := point - global_position
	var dist := to.length()
	if dist > light_range:
		return false
	var fwd := -global_transform.basis.z
	if fwd.angle_to(to) > deg_to_rad(angle_deg):
		return false
	var excl: Array[RID] = []
	if exclude != null:
		excl.append(exclude.get_rid())
	var q := PhysicsRayQueryParameters3D.create(global_position + fwd * 0.6, point, 1, excl)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty()
