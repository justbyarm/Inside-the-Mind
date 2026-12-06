extends Level

var points: Array[Interactable] = []

func room(wall: Color, glow: Color) -> void:
	ambient_loop = "amb_office"
	spawn_position = Vector3(0,0.12,4)
	make_environment(wall.darkened(0.8),glow,0.75,0.012)
	Build.sbox(self,Vector3(14,0.2,14),Vector3(0,-0.1,0),"wood",Color("#624532"))
	for side in [-1,1]:
		Build.sbox(self,Vector3(14,4.4,0.2),Vector3(0,2.2,side*7),"plaster",wall)
		Build.sbox(self,Vector3(0.2,4.4,14),Vector3(side*7,2.2,0),"plaster",wall)
	# Камера должна упираться в потолок так же, как в стены.
	furnishing(Vector3(14,0.2,14),Vector3(0,4.35,0),"plaster","#a39887",true)
	for side in [-1,1]:
		furnishing(Vector3(13.8,0.16,0.09),Vector3(0,0.08,side*6.86),"wood","#50392f")
		furnishing(Vector3(0.09,0.16,13.8),Vector3(side*6.86,0.08,0),"wood","#50392f")
		furnishing(Vector3(0.75,2.8,0.16),Vector3(side*1.9,2.45,-6.73),"fabric","#493041")
	furnishing(Vector3(4.1,0.09,0.14),Vector3(0,3.83,-6.7),"gold","#a3885e")
	var window := QuadMesh.new()
	window.size = Vector2(3.2,2)
	Build.mesh(self,window,Vector3(0,2.3,-6.86),Build.glow_mat(glow,1.3))
	for x in [-1.6,0.0,1.6]:
		Build.box(self,Vector3(0.07,2.1,0.08),Vector3(x,2.3,-6.78),wall,false)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1,3,-3)
	lamp.light_color = glow
	lamp.light_energy = 2
	lamp.omni_range = 12
	add_child(lamp)

func station(pos: Vector3, prompt: String, action: Callable) -> void:
	var point := Interactable.new()
	point.position = pos
	point.prompt = prompt
	point.enabled = false
	add_child(point)
	point.interacted.connect(func() -> void:
		if point.enabled:
			point.enabled = false
			action.call())
	points.append(point)

func guide(index: int, task: String) -> void:
	points[index].enabled = true
	set_objective(task)

func line(who: String, words: String, after: Callable) -> void:
	request_dialogue.emit([{"name":who,"text":words}],after)

func furnishing(size: Vector3, pos: Vector3, surface: String, tint: String, solid := false) -> Node3D:
	return Build.sbox(self, size, pos, surface, Color(tint), solid)

func shelves(pos: Vector3, tint: String) -> void:
	furnishing(Vector3(2.4,2.4,0.36), pos + Vector3(0,1.2,-0.25), "wood", tint)
	for row in 4:
		var y := 0.23 + row * 0.66
		furnishing(Vector3(2.4,0.07,0.61), pos + Vector3(0,y,-0.04), "wood", tint)
		for i in 10:
			var height := 0.28 + fmod(i * 0.13 + row * 0.07, 0.22)
			var color: String = ["#6e3c36","#3a503f","#535977","#9a7850"][(i+row)%4]
			furnishing(Vector3(0.13,height,0.29), pos + Vector3(-1+i*0.19,y+height/2+0.035,0), "fabric", color)

func lamp_at(pos: Vector3, tint: Color, strength: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = tint
	light.light_energy = strength
	light.omni_range = reach
	add_child(light)

func move_actor(body: CharacterBody3D, destination: Vector3, speed: float, delta: float) -> void:
	var direction := destination-body.position
	direction.y = 0
	body.velocity = direction.limit_length(speed*delta)/delta
	body.move_and_slide()
	var pace := body.get_real_velocity().length()
	if pace > 0.1:
		body.rotation.y = lerp_angle(body.rotation.y,atan2(-direction.x,-direction.z),minf(delta*13,1))
	if body.has_meta("human"):
		var model := body.get_meta("human") as HumanModel
		if model:
			model.locomote(pace,true)

func actor_body(pos: Vector3, width := 0.43) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.position = pos
	body.collision_layer = 0
	body.collision_mask = 1 | 2
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = width
	shape.height = 1.65
	collider.shape = shape
	collider.position.y = 0.85
	body.add_child(collider)
	add_child(body)
	return body

func impact(hero: Player, origin: Vector3, damage: float) -> void:
	if hero.grace > 0 or not hero.controls_enabled:
		return
	var away := hero.global_position-origin
	away.y = 0
	hero.take_composure_damage(damage)
	if hero.grace <= 0:
		hero.velocity += away.normalized()*8 + Vector3.UP*2.7
