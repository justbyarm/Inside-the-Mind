extends Area3D
## «Смешок» — тёмный сгусток, который бросает Зритель. Сбивает самообладание.

var velocity := Vector3.ZERO
var life := 6.0
var damage := 15.0
var homing := 1.2


func _ready() -> void:
	add_to_group("smeshki")
	collision_layer = 0
	collision_mask = 1 | 2
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.35
	shape.shape = s
	add_child(shape)
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.64
	var m := Build.mat(Color("#14081E"), Color("#7A3AB0"), 1.8)
	Build.mesh(self, sm, Vector3.ZERO, m)
	var l := OmniLight3D.new()
	l.light_color = Color("#9A4AD0")
	l.light_energy = 1.2
	l.omni_range = 3.0
	add_child(l)
	body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p != null:
		var want := (p.global_position + Vector3(0, 1.1, 0) - global_position).normalized() * velocity.length()
		velocity = velocity.lerp(want, clampf(homing * delta, 0.0, 1.0))
	global_position += velocity * delta
	life -= delta
	if life <= 0.0:
		queue_free()


func _on_body(body: Node) -> void:
	if body is Player:
		var p := body as Player
		if p.grace <= 0.0:
			p.take_composure_damage(damage)
			Sfx.play("smeshok", -2.0, 0.1)
	queue_free()
