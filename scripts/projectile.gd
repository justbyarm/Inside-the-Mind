extends Area3D
## Телепатический удар: красный сгусток, летящий вперёд.

var direction := Vector3.FORWARD
var speed := 20.0
var life := 2.0
var source: Node = null
## Цель для мягкого самонаведения (например, летающий Зритель).
var target: Node3D = null
var _done := false
const HIT_MASK := 1 | 4


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.25
	shape.shape = s
	add_child(shape)
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	Build.mesh(self, sm, Vector3.ZERO, Build.glow_mat(Game.RED, 4.0))
	var light := OmniLight3D.new()
	light.light_color = Game.RED
	light.light_energy = 2.0
	light.omni_range = 4.0
	add_child(light)


func _physics_process(delta: float) -> void:
	if _done:
		return
	# Мягкое самонаведение на движущуюся цель.
	if target != null and is_instance_valid(target) and target.visible:
		var want := (target.global_position - global_position).normalized()
		direction = direction.slerp(want, clampf(delta * 4.0, 0.0, 1.0)).normalized()
	var from := global_position
	var to := from + direction * speed * delta
	# Проверяем попадание лучом по пути полёта и сферой в конечной точке:
	# так снаряд не пролетает сквозь цель и видит любые тела (в т.ч. статичные).
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	if source is CollisionObject3D:
		exclude.append((source as CollisionObject3D).get_rid())
	var rq := PhysicsRayQueryParameters3D.create(from, to, HIT_MASK, exclude)
	var hit := space.intersect_ray(rq)
	if not hit.is_empty():
		global_position = hit.position
		_hit(hit.collider)
		return
	global_position = to
	var sq := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.3
	sq.shape = sph
	sq.transform = Transform3D(Basis(), to)
	sq.collision_mask = HIT_MASK
	sq.exclude = exclude
	var res := space.intersect_shape(sq, 4)
	for r in res:
		if r.collider.has_method("on_telepathy_hit") or r.collider.has_meta("hit_target"):
			_hit(r.collider)
			return
	if not res.is_empty():
		_hit(res[0].collider)
		return
	life -= delta
	if life <= 0.0:
		queue_free()


func _hit(body: Node) -> void:
	if _done or body == null or body == source:
		return
	_done = true
	if body.has_meta("hit_target"):
		var t: Object = body.get_meta("hit_target")
		if is_instance_valid(t) and t.has_method("on_telepathy_hit"):
			t.on_telepathy_hit(self)
	elif body.has_method("on_telepathy_hit"):
		body.on_telepathy_hit(self)
	elif body is RigidBody3D:
		(body as RigidBody3D).apply_central_impulse(direction * 25.0)
	queue_free()
