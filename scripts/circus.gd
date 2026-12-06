extends Level
## Мир Константина: заброшенный цирк, салюты и страх клоунов.

const GROUND := Color("#17111F")
const RED := Color("#8E2438")
const GOLD := Color("#D5A23A")

enum Step { MEMORIES, LIGHTS, DONE }
var step := Step.MEMORIES
var memories := 0

var _player: Player
var _clown: Node3D

var _flash := 0.0
var _firework_timer := 8.0


var pursuers: Array[Node3D] = []
var shot: RigidBody3D
var shot_age := 0.0
var reflected := false
var hits := 0
var child: Node3D
var exit_hinge := Node3D.new()
var trapeze := Node3D.new()
var footlights: Array[SpotLight3D] = []
var guide_path: Array[Vector3] = []
var spectators: Array[Node3D] = []
var elapsed := 0.0
var rush_clock := 0.0
var rush_target := Vector3.ZERO
var warning_ring: MeshInstance3D
var touch_delay := [0.0, 0.0]

class Rocket extends RigidBody3D:
	signal reflected_by_player
	func on_telepathy_hit(_projectile: Node) -> void:
		reflected_by_player.emit()

func _ready() -> void:
	ambient_loop = "amb_circus"
	make_environment(Color("#110B19"), Color("#8E6680"), 0.25, 0.018, 0.015)
	env.fog_light_color = Color("#402238")
	_build_circus()
	_build_memories()
	spawn_position = Vector3(0, 0.1, 19)
	spawn_yaw = 0.0


func on_player_ready(player: Player) -> void:
	_player = player
	set_objective("Подойди к кассе слева. На прилавке лежит билет Кости.")
	show_message.emit("Костя ждёт у кассы. Следи за людьми в гриме: на виду они кружат, а во время салюта бросаются к тебе.")


func get_arrival_transform() -> Variant:
	var t := Transform3D(Basis(), Vector3(0, 8, 27))
	return t.looking_at(Vector3(0, 2, 0), Vector3.UP)


func _build_circus() -> void:
	Build.sbox(self, Vector3(44, 0.25, 64), Vector3(0, -0.13, -5), "carpet", GROUND, true, 0.8)
	# Полосатый шатёр: стойки, купол и тяжёлые кулисы.
	for x in [-13.0, -8.0, -3.0, 3.0, 8.0, 13.0]:
		Build.sbox(self, Vector3(0.22, 7.0, 0.22), Vector3(x, 3.5, -3), "wood", RED, true)
		Build.sbox(self, Vector3(0.3, 0.16, 25.0), Vector3(x, 6.95, -3), "fabric", Color("#D8C6AA"), false)
	Build.sbox(self, Vector3(28, 0.25, 0.35), Vector3(0, 6.9, -3), "wood", Color("#5B1B31"), false)
	Build.sbox(self, Vector3(28, 0.25, 0.35), Vector3(0, 6.9, -15), "wood", Color("#5B1B31"), false)
	# Клинья тента сходятся у вершины над круглым манежем.
	for i in 32:
		var a := TAU*i/32.0
		var b := TAU*(i+1)/32.0
		var edge := Vector3(20*cos(a),5,-4+28*sin(a))
		var next := Vector3(20*cos(b),5,-4+28*sin(b))
		var canvas := ImmediateMesh.new()
		var cloth := Build.mat(RED if i%2 == 0 else Color("#bca283"))
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		canvas.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		canvas.surface_set_normal(Vector3.DOWN)
		canvas.surface_add_vertex(edge)
		canvas.surface_add_vertex(Vector3(0,12,-4))
		canvas.surface_add_vertex(next)
		canvas.surface_end()
		Build.mesh(self,canvas,Vector3.ZERO,cloth)
		var bulb := SphereMesh.new()
		bulb.radius = 0.11
		bulb.height = 0.22
		Build.mesh(self,bulb,edge,Build.glow_mat(GOLD,2))
	# Сцена и красные занавеси.
	Build.sbox(self, Vector3(14, 0.6, 5), Vector3(0, 0.3, -19), "wood", Color("#4A2934"), true)
	for x in [-7.0, -3.5, 0.0, 3.5, 7.0]:
		Build.sbox(self, Vector3(2.8, 4.5, 0.3), Vector3(x, 2.55, -21.4), "fabric", Color("#651E34"), false)
	_build_arena()
	_dress_tent()
	# Три фонаря-мишени. Они подсвечивают фантом на сцене.
	var points := [Vector3(-8, 5.0, -8), Vector3(0, 5.4, -10), Vector3(8, 5.0, -8)]
	for i in points.size():
		var light := SpotLight3D.new()
		light.light_color = [Color("#F4B844"), Color("#D64A76"), Color("#7C75FF")][i]
		light.light_energy = 4.0
		light.spot_range = 22.0
		light.spot_angle = 38.0
		light.position = points[i]
		light.rotation = Vector3(-0.28, 0, 0)
		add_child(light)
		light.look_at(Vector3(0,1,-19))
		footlights.append(light)
		light.shadow_enabled = i == 1
	_clown = _actor(Vector3(0, 0.6, -19), false, true)
	child = _actor(Vector3(-7, 0, 12), true, false)
	for pos in [Vector3(-9, 0, -2), Vector3(9, 0, -5)]:
		pursuers.append(_actor(pos, false, true))
	# Телеги дают ориентиры и прячут пустоту за кулисами.
	for p in [Vector3(-15, 0, 2), Vector3(15, 0, -4)]:
		Build.sbox(self, Vector3(4.0, 1.2, 2.4), p + Vector3(0, 0.65, 0), "wood", Color("#3B2B2A"), true)
		for wx in [-1.3, 1.3]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.45
			wheel.bottom_radius = 0.45
			wheel.height = 0.16
			var w := Build.mesh(self, wheel, p + Vector3(wx, 0.45, 1.1), Build.mat(Color("#171215")))
			w.rotation.x = PI / 2



func _actor(pos: Vector3, small: bool, clown: bool) -> Node3D:
	var look := {"model":"male", "child":small, "jacket":Color("#a62542") if clown else Color("#39769a"), "trousers":Color("#35263d"), "skin":Color("#f3ded1") if clown else Color("#e0ba98"), "hair_style":"short"}
	var actor := Build.humanoid(self, pos, look, 1.3 if small else 1.95)
	actor.rotation.y = PI
	if clown:
		var nose := SphereMesh.new()
		nose.radius = 0.09
		nose.height = 0.18
		Build.mesh(actor, nose, Vector3(0, 1.72, -0.18), Build.mat(RED))
	return actor

const SPOTS := [Vector3(-8,0,12), Vector3(6,0,2), Vector3(-6,0,-10)]
const CLUES := ["Рассмотреть билет", "Поднять детский ботинок", "Отодвинуть засов"]
const WORDS := [
	"У билета зубчатый край. Я водил им по большому пальцу. Пока щекотно — можно не смотреть на этих белых дядек. Смешнее всего был рыжий, с дыркой на коленке.",
	"Шнурок под чьей-то подошвой. Я хочу встать и не могу. У женщины передо мной на пальто четыре пуговицы. Они всё ближе. Я зову папу, а у меня во рту одна вата.",
	"Вот эта дверь. Я бил по ней ладонью. С той стороны кто-то сказал: «Отпусти ручку, малыш, я открою». А я вцепился ещё сильнее.",
]
const TASKS := ["Подойди к кассе слева и осмотри билет (E).","Найди потерянный ботинок у правого края седьмого ряда (E).","У бокового выхода слева от манежа отодвинь засов (E)."]

func _build_memories() -> void:
	# Касса с окошком, стойками и навесом.
	var booth: Vector3 = SPOTS[0]
	Build.sbox(self,Vector3(3,1,1.2),booth+Vector3(0,0.5,-0.6),"wood",RED)
	for x in [-1.4,1.4]:
		Build.sbox(self,Vector3(0.14,1.5,0.14),booth+Vector3(x,1.75,-0.85),"wood",GOLD)
	Build.sbox(self,Vector3(3.3,0.2,1.6),booth+Vector3(0,2.5,-0.6),"fabric",RED)
	Build.box(self,Vector3(0.45,0.025,0.23),booth+Vector3(0,1.03,-0.2),Color.WHEAT,false)
	var shoe := SphereMesh.new()
	Build.mesh(self,shoe,SPOTS[1]+Vector3(0,0.12,0),Build.mat(Color.SADDLE_BROWN)).scale = Vector3(0.35,0.22,0.6)
	exit_hinge.position = SPOTS[2]+Vector3(-1,0,-0.6)
	add_child(exit_hinge)
	Build.sbox(exit_hinge,Vector3(2,2.5,0.15),Vector3(1,1.25,0),"wood",Color("#316859"))
	Build.box(exit_hinge,Vector3(0.55,0.08,0.12),Vector3(1.45,1,0.12),GOLD,false)
	for i in 3:
		var label := Label3D.new()
		label.text = ["КАССА","РЯД 7","ЗАПАСНОЙ ВЫХОД"][i]
		label.position = SPOTS[i]+Vector3(0,2.8,-0.6)
		add_child(label)
		var point := Interactable.new()
		point.position = SPOTS[i]
		point.prompt = CLUES[i]
		add_child(point)
		point.interacted.connect(_remember.bind(i))

func _remember(i: int) -> void:
	if step != Step.MEMORIES or i != memories:
		show_message.emit(TASKS[mini(memories,2)])
		return
	memories += 1
	Sfx.play("memory",-4)
	if i == 2:
		request_dialogue.emit([{"name":"Костя","text":WORDS[i]}],_door_choice)
	else:
		request_dialogue.emit([{"name":"Костя","text":WORDS[i]}],_after_memory)

func _door_choice() -> void:
	request_choice.emit("Костя","Он держит ручку обеими руками. Как остаться рядом?",["Придержать дверь и дать ему самому отпустить ручку.","Присесть рядом и спросить, кого он слышит за дверью."],_open_exit)

func _open_exit(choice: int) -> void:
	var reply := "Вы держите? Тогда я сначала один палец уберу. Только не отпускайте." if choice == 0 else "Рыжего слышу. Это он стучит. У него голос совсем обычный. Я думал, он всё ещё смеётся."
	request_dialogue.emit([{"name":"Костя","text":reply}],func() -> void:
		var opening := create_tween()
		opening.tween_property(exit_hinge,"rotation:y",1.45,1.0)
		opening.tween_callback(_after_memory))

func _after_memory() -> void:
	if memories < 3:
		set_objective(TASKS[memories])
		guide_path.clear()
		if memories == 1:
			guide_path.assign([Vector3(-6,0,13), Vector3(6,0,10), Vector3(6.8,0,2.5)])
		else:
			guide_path.assign([Vector3(1,0,-1), Vector3(1,0,-6), Vector3(-5,0,-9)])
	else:
		step = Step.LIGHTS
		guide_path.assign([Vector3(-6.8,0,-9), Vector3(-8,0,-12)])
		set_objective("Весельчак запускает салют. Попади красным ударом (ЛКМ) в летящую звезду, чтобы вернуть её на манеж.")
		_firework_timer = 1

func _launch() -> void:
	var rocket := Rocket.new()
	shot = rocket
	rocket.gravity_scale = 0
	rocket.collision_layer = 4
	rocket.collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.85
	shape.shape = sphere
	rocket.add_child(shape)
	var glow := SphereMesh.new()
	Build.mesh(rocket,glow,Vector3.ZERO,Build.glow_mat(GOLD,4))
	add_child(rocket)
	rocket.global_position = _clown.global_position + Vector3(0,2,1.1)
	rocket.add_to_group("telepathy_targets")
	rocket.reflected_by_player.connect(_reflect)
	shot_age = 0
	reflected = false
	Sfx.play("spot_alarm",-9)

func _reflect() -> void:
	reflected = true
	Sfx.play("strike",-5)

func _process(delta: float) -> void:
	super(delta)
	if not is_instance_valid(_player) or not _player.controls_enabled or step == Step.DONE:
		return
	_firework_timer -= delta
	if _firework_timer <= 0:
		_firework_timer = 6.0
		_flash = 0.65
		_burst(Vector3(0,7,-17))
		Sfx.play_at("shell_break",Vector3(0,7,-17),self,-3,0.08)
		if step == Step.LIGHTS and not is_instance_valid(shot):
			_launch()
	_flash = maxf(0,_flash-delta)
	env.ambient_light_energy = 0.55 + _flash * 2
	elapsed += delta
	trapeze.rotation.z = 0.095*sin(elapsed*0.85)
	for i in footlights.size():
		var aim := Vector3(4*sin(elapsed*0.45+i*1.8),0,-12)
		if memories >= 2:
			aim = SPOTS[2] if i == 0 else _clown.position
		footlights[i].look_at(aim,Vector3.UP)
	_move_cast(delta)
	if is_instance_valid(shot):
		shot_age += delta
		var dest := _clown.global_position + Vector3.UP if reflected else _player.global_position + Vector3.UP
		shot.linear_velocity = shot.global_position.direction_to(dest) * (14 if reflected else 3.2)
		if shot.global_position.distance_to(dest) < 1 or shot_age > 16:
			var landed := shot.global_position.distance_to(dest) < 1
			shot.queue_free()
			shot = null
			if landed and reflected:
				hits += 1
				show_message.emit("Весельчак отступил. Отражено залпов: %d/3" % hits)
				if hits == 3:
					_finish()
			elif landed:
				_player.take_composure_damage(18)

func _finish() -> void:
	step = Step.DONE
	warning_ring.hide()
	for patron in spectators:
		_walk_to(patron,patron.position,0,0.016)
	for actor in pursuers:
		actor.hide()
	_clown.hide()
	child.position = _player.position + Vector3(0,0,-3)
	var father := _actor(child.position + Vector3(0.64,0,0),false,false)
	father.rotation.y = 0
	child.rotation.y = 0
	_burst(child.position + Vector3(0,6,-3))
	env.ambient_light_energy = 1.1
	set_objective("")
	request_dialogue.emit([
		{"name":"Костя","text":"Я столько лет помнил красный рукав. Думал, он тянется схватить меня. А он меня вытаскивал."},
		{"name":"Сын Константина","text":"Пап, отсюда тоже видно! Давай снаружи?"},
		{"name":"Константин","text":"Давай. Держи меня за руку. Видишь, золотой ещё не погас?"},
	],func() -> void:
		Game.flags["session3_done"] = true
		request_transition.emit("office"))

func _burst(center: Vector3) -> void:
	for i in 14:
		var spark := SphereMesh.new()
		spark.radius = 0.1
		spark.height = 0.2
		var particle := Build.mesh(self,spark,center,Build.glow_mat(GOLD,3))
		var angle := TAU*i/14.0
		var tw := create_tween()
		tw.tween_property(particle,"position",center+Vector3(cos(angle),sin(angle),0)*2.2,0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(particle,"scale",Vector3.ONE*0.02,0.5)
		tw.tween_callback(particle.queue_free)

func _build_arena() -> void:
	# Опилки и бархатный бортик окружают игровую площадку.
	var sand := CylinderMesh.new()
	sand.top_radius = 8.4
	sand.bottom_radius = 8.4
	sand.height = 0.05
	Build.mesh(self,sand,Vector3(0,0,-9),Build.surface("wood",Color("#bc905b")))
	for i in 40:
		if i % 10 in [0,1,9]:
			continue
		var a := TAU*i/40.0
		var rim := Build.sbox(self,Vector3(1.34,0.24,0.18),Vector3(8.4*sin(a),0.12,-9+8.4*cos(a)),"velvet",RED,false)
		rim.rotation.y = a
	for side in [-1,1]:
		for tier in 3:
			var x: float = side*(9.5+1.35*tier)
			var h := 0.27+tier*0.32
			for bank_z in [-12.0,2.0]:
				Build.sbox(self,Vector3(1.35,h,9),Vector3(x,h/2,bank_z),"wood",Color("#523535"))
				Build.sbox(self,Vector3(0.68,0.18,8.7),Vector3(x,h+0.22,bank_z),"velvet",RED,false)
				for z in [-3.0,0.0,3.0]:
					Build.sbox(self,Vector3(0.12,0.68,2.8),Vector3(x+side*0.3,h+0.48,bank_z+z),"wood",Color("#75473b"),false)
		for z in [7,13]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(side*7,3,z)
			lamp.light_color = Color("#ffd492")
			lamp.light_energy = 1.4
			lamp.omni_range = 8
			add_child(lamp)
	for i in 4:
		var x := -7.6 if i%2 == 0 else 7.6
		var patron := Build.humanoid(self,Vector3(x,0,6+i),{"model":"female" if i%2 == 0 else "male","jacket":[Color.SLATE_BLUE,Color.SIENNA,Color.DARK_OLIVE_GREEN,Color.TEAL][i]},1.67+i*0.035)
		spectators.append(patron)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.65
	ring.outer_radius = 1.85
	warning_ring = Build.mesh(self,ring,Vector3.ZERO,Build.glow_mat(GOLD,2))
	warning_ring.scale.y = 0.15
	warning_ring.hide()

func _walk_to(actor: Node3D, goal: Vector3, speed: float, delta: float) -> void:
	var old := actor.position
	actor.position = old.move_toward(goal,speed*delta)
	var movement := actor.position-old
	if movement.length_squared() > 0.000001:
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-movement.x,-movement.z),minf(1,delta*8))
	var model := actor.get_node_or_null("Model") as HumanModel
	var actual := movement.length()/maxf(delta,0.00001)
	if model and model.has_anims():
		model.locomote(actual,true)
	else:
		Build.pose_walk(actor,elapsed*6,minf(1,actual))

func _move_cast(delta: float) -> void:
	for i in spectators.size():
		var patron := spectators[i]
		var z := 5.0+sin(elapsed*0.36+i*1.7)*7.0
		if memories == 2:
			z = -9.5+i*0.85
		_walk_to(patron,Vector3(patron.position.x,0,z),2.6,delta)
	if not guide_path.is_empty():
		_walk_to(child,guide_path[0],2.4,delta)
		if child.position.distance_to(guide_path[0]) < 0.05:
			guide_path.pop_front()
	else:
		_walk_to(child,child.position,0,delta)
		child.rotation.y = lerp_angle(child.rotation.y,atan2(child.position.x-_player.position.x,child.position.z-_player.position.z),minf(1,delta*3))
	for i in pursuers.size():
		var actor := pursuers[i]
		touch_delay[i] = maxf(0,touch_delay[i]-delta)
		var side := -1.0 if i == 0 else 1.0
		var flank := Vector3(side*(3.5+sin(elapsed+i)),0,cos(elapsed*0.7+i)*2)
		var spotted := _player.camera.is_position_in_frustum(actor.position+Vector3.UP)
		var target := _player.position
		target.y = 0
		var speed := 3.8
		if (spotted and _flash <= 0) or touch_delay[i] > 0:
			target += flank
			speed = 2
		_walk_to(actor,target,speed,delta)
		if actor.position.distance_to(_player.position)<1.25 and touch_delay[i]<=0:
			_player.take_composure_damage(13)
			touch_delay[i] = 3
	if step == Step.MEMORIES:
		_walk_to(_clown,Vector3(4*sin(elapsed*0.45),0.6,-18.4),2,delta)
		return
	# Разбег по манежу, отметка места удара, рывок и передышка.
	rush_clock += delta
	if rush_clock < 4:
		var orbit := Vector3(5*sin(elapsed*0.7),0,-9+4*cos(elapsed*0.7))
		_walk_to(_clown,orbit,3.5,delta)
	elif rush_clock < 5.3:
		if not warning_ring.visible:
			rush_target = Vector3(clampf(_player.position.x,-8,8),0,clampf(_player.position.z,-16,10))
			warning_ring.position = rush_target+Vector3.UP*0.06
			warning_ring.show()
		_walk_to(_clown,_clown.position,0,delta)
	elif warning_ring.visible:
		_walk_to(_clown,rush_target,11,delta)
		if _clown.position.distance_to(rush_target)<0.12:
			warning_ring.hide()
			_burst(rush_target+Vector3.UP)
			if _player.position.distance_to(rush_target)<1.85:
				_player.take_composure_damage(20)
			rush_clock = 7
	elif rush_clock > 8:
		rush_clock = 0
	else:
		_walk_to(_clown,_clown.position,0,delta)

func _rod(parent: Node3D, start: Vector3, end: Vector3, width: float, material: Material) -> void:
	var rod := CylinderMesh.new()
	rod.top_radius = width
	rod.bottom_radius = width
	rod.height = start.distance_to(end)
	var piece := Build.mesh(parent, rod, (start+end)*0.5, material)
	piece.quaternion = Quaternion(Vector3.UP, start.direction_to(end))

func _dress_tent() -> void:
	var brass := Build.surface("gold", GOLD)
	var rope := Build.mat(Color("#927252"))
	var cream := Color("#e4c59b")
	# Фестоны замыкают шатёр по периметру. Вход в южном секторе открыт.
	for i in 40:
		var a := TAU*i/40.0
		var b := TAU*(i+1)/40.0
		var left := Vector3(20*sin(a),5,-4+28*cos(a))
		var right := Vector3(20*sin(b),5,-4+28*cos(b))
		var mid := (left+right)*0.5
		if i > 1 and i < 38:
			var wall := Build.sbox(self,Vector3(left.distance_to(right)+0.1,5,0.18),mid-Vector3.UP*2.5,"fabric",RED.darkened(0.32) if i%2 else cream.darkened(0.48),true)
			wall.rotation.y = -atan2(right.z-left.z,right.x-left.x)
		_rod(self,left,mid-Vector3.UP*0.22,0.025,rope)
		_rod(self,mid-Vector3.UP*0.22,right,0.025,rope)
		var pennant := PrismMesh.new()
		pennant.size = Vector3(0.85,0.9,0.05)
		var flag := Build.mesh(self,pennant,mid-Vector3.UP*0.62,Build.mat(GOLD if i%2 else RED))
		flag.rotation = Vector3(0,-a,PI)
	# Подвесная трапеция над манежем и две лестницы за кулисами.
	trapeze.position = Vector3(0,10,-8)
	add_child(trapeze)
	for x in [-1.35,1.35]:
		_rod(trapeze,Vector3(x,0,0),Vector3(x,-4,0),0.036,rope)
	_rod(trapeze,Vector3(-1.45,-4,0),Vector3(1.45,-4,0),0.075,brass)
	for side in [-1,1]:
		var base := Vector3(8.7*side,0,-19)
		for x in [-0.42,0.42]:
			_rod(self,base+Vector3(x,0,0),base+Vector3(x,5,-0.8),0.055,brass)
		for rung in range(1,12):
			var mid := base+Vector3(0,rung*0.4,-rung*0.064)
			_rod(self,mid-Vector3.RIGHT*0.42,mid+Vector3.RIGHT*0.42,0.04,brass)
	# Золочёная арка кассы и печатные афиши у входа.
	for side in [-1,1]:
		var x: float = side*3.5
		Build.sbox(self,Vector3(0.35,3.8,0.4),Vector3(x,1.9,16),"wood",RED)
		var board := Build.sbox(self,Vector3(1.55,2.1,0.12),Vector3(x+side,1.4,16),"wood",GOLD)
		Build.box(board,Vector3(1.42,1.97,0.03),Vector3(0,0,0.08),Color("#492937"),false)
		var poster := Label3D.new()
		poster.text = "ВОЗДУШНЫЙ\nБАЛЕТ\n✦\n19:00" if side < 0 else "РЫЖИЙ\nИ БЕЛЫЙ\n✦\nМАНЕЖ"
		poster.font_size = 64
		poster.pixel_size = 0.003
		poster.modulate = cream
		poster.position.z = 0.12
		board.add_child(poster)
	Build.sbox(self,Vector3(7.4,0.62,0.45),Vector3(0,3.8,16),"wood",RED)
	var marquee := Label3D.new()
	marquee.text = "Ц И Р К   Ш А П И Т О"
	marquee.position = Vector3(0,3.8,16.27)
	marquee.modulate = cream
	add_child(marquee)
