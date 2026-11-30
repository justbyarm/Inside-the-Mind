class_name MemoryItem
extends Interactable
## Страница речи или воспоминание.
## Скрытый предмет виден только при телепатическом зрении (Q).

@export var hidden_until_vision := true
## page — светящаяся страница; none — без своего вида (например, светлый силуэт).
@export var visual := "page"
var _mesh: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	super._ready()
	if radius == 2.6:
		radius = 2.2
	if visual == "orb":
		# Кусок воспоминания: тёплый светящийся осколок.
		var om := Build.glow_mat(Color("#FFC27A"), 3.0)
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		_mesh = Build.mesh(self, sm, Vector3(0, 1.0, 0), om)
		_mesh.scale = Vector3(0.7, 1.2, 0.7)
		var ol := OmniLight3D.new()
		ol.light_color = Color("#FFC27A")
		ol.light_energy = 0.8
		ol.omni_range = 2.5
		ol.position.y = 1.0
		add_child(ol)
		return
	if visual != "page":
		return
	var q := QuadMesh.new()
	q.size = Vector2(0.45, 0.6)
	var m := Build.glow_mat(Color("#F5F5F0"), 2.5)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh = Build.mesh(self, q, Vector3(0, 1.0, 0), m)
	var light := OmniLight3D.new()
	light.light_color = Color("#F5F5F0")
	light.light_energy = 0.6
	light.omni_range = 2.0
	light.position.y = 1.0
	add_child(light)


func _process(delta: float) -> void:
	_t += delta
	if _mesh != null:
		_mesh.rotation.y = _t * 1.2
		_mesh.position.y = 1.0 + sin(_t * 2.0) * 0.08
	visible = (not hidden_until_vision) or Game.vision_active


func is_available() -> bool:
	return enabled and visible
