extends "res://scripts/closing_room.gd"

const LOOK := {"model":"female","hair_style":"buns","hair":Color("#523329"),"brows":Color("#4c332e"),"skin":Color("#dfad92"),"jacket":Color("#664052"),"shirt":Color("#dbcbb6"),"trousers":Color("#353946"),"shoes":Color("#241b22")}
var seal: StaticBody3D
var shadow: CharacterBody3D
var anna_body: CharacterBody3D
var escape_route: Array[Vector3] = []
var broken_echoes := 0
var echo_position := Vector3.ZERO
var exit_door: Node3D
var anna: Node3D
var replaying := false
var clock := 0.0
var player: Player
var pulse: MeshInstance3D
var phone_ring: AudioStreamPlayer3D

class SignalLock extends StaticBody3D:
	signal broken
	func on_telepathy_hit(_shot: Node) -> void:
		broken.emit()

func _ready() -> void:
	room(Color("#76614f"),Color("#eac18a"))
	ambient_loop = "amb_anna"
	furnishing(Vector3(7,0.025,5.4),Vector3(0,0.015,-0.5),"carpet","#65414a")
	furnishing(Vector3(2.9,0.45,0.95),Vector3(5,0.29,1),"velvet","#525047",true).rotation.y = PI/2
	furnishing(Vector3(0.27,0.75,3),Vector3(5.55,0.7,1),"velvet","#525047")
	exit_door = Node3D.new()
	exit_door.position = Vector3(-3.9,0,-6.8)
	add_child(exit_door)
	Build.sbox(exit_door,Vector3(1.25,2.4,0.12),Vector3(-0.62,1.2,0),"wood",Color("#472e26"),true)
	Build.box(exit_door,Vector3(0.13,0.08,0.12),Vector3(-1.04,1.05,0.09),Color("#bd955c"),false)
	Build.prop(self,Vector3(0.48,0.38,0.45),Vector3(1.8,0.25,1.4),Color("#805746"),4)
	Build.prop(self,Vector3(0.35,0.3,0.42),Vector3(-1.85,0.21,2.7),Color("#664c3d"),3)
	shelves(Vector3(4.7,0,-6.4),"#593e32")
	furnishing(Vector3(1.7,0.72,0.9),Vector3(-4,0.36,0),"wood","#704936",true)
	furnishing(Vector3(1.45,1.1,0.6),Vector3(-5.3,0.55,-4.8),"wood","#4c352a",true)
	furnishing(Vector3(0.7,0.45,0.07),Vector3(-5.3,1.39,-4.99),"gold","#ad8963")
	furnishing(Vector3(0.56,0.33,0.025),Vector3(-5.3,1.39,-4.94),"fabric","#b88372")
	lamp_at(Vector3(-5,2,-4),Color("#ffc087"),1.7,6)
	anna_body = actor_body(Vector3(1.6,0,-3.3),0.32)
	anna = Build.humanoid(anna_body,Vector3.ZERO,LOOK,1.68)
	anna_body.rotation.y = PI
	anna_body.set_meta("human",anna.get_node_or_null("Model"))
	furnishing(Vector3(3.2,1.48,0.9),Vector3(0,0.74,-4.85),"wood","#2b1e20",true)
	furnishing(Vector3(3.26,0.09,1.03),Vector3(0,1.49,-4.8),"wood","#3b2525")
	for key in 24:
		var x := -1.38+key*0.12
		Build.box(self,Vector3(0.115,0.09,0.55),Vector3(x,0.9,-4.08),Color.IVORY,false)
		if key%7 in [0,1,3,4,5]:
			Build.box(self,Vector3(0.07,0.08,0.32),Vector3(x+0.06,0.98,-4.21),Color.BLACK,false)
	furnishing(Vector3(1.5,0.49,0.58),Vector3(0,0.245,-3.34),"velvet","#623247",true)
	furnishing(Vector3(0.42,0.09,0.28),Vector3(-4,0.77,0),"wood","#22232b")
	furnishing(Vector3(0.33,0.07,0.2),Vector3(-5.3,1.16,-4.71),"wood","#202025")
	station(Vector3(-4,0,0.7),"Включить домашнюю запись",_recording)
	station(Vector3(-5.3,0,-4),"Ответить на звонок",_answer)
	station(Vector3(0,0,-3.7),"Открыть ноты",_play)

func on_player_ready(hero: Player) -> void:
	player = hero
	guide(0,"Включи запись на столике слева (E).")

func _recording() -> void:
	request_dialogue.emit([
		{"name":"Дочь Анны, на записи","text":"Мам, не выключай. Тут дальше он говорит про мой день рождения."},
		{"name":"Анна","text":"Стой. Это голосовое снизу. Я его не открывала. Я помню, как сбежала со сцены, но в этой комнате дверь каждый раз оказывается заперта."},
	],_start_replay)

func _start_replay() -> void:
	Sfx.set_loop("amb_anna",-80)
	Sfx.set_loop("amb_anna_pursuit",-12)
	_ring_phone(1)
	shadow = actor_body(Vector3(0,0,5.75))
	var echo := Build.humanoid(shadow,Vector3.ZERO,{"model":"male","hair_style":"short","skin":Color("#ac969b"),"hair":Color("#776457"),"jacket":Color("#30262e"),"trousers":Color("#352e42")},1.86)
	shadow.set_meta("human",echo.get_node_or_null("Model"))
	escape_route.assign([Vector3(2.4,0,0),Vector3(-1,0,2),Vector3(-3.3,0,-1),Vector3(-4.3,0,-3.3)])
	var disk := CylinderMesh.new()
	disk.height = 0.025
	pulse = Build.mesh(self,disk,Vector3(0,0.035,0),Build.glow_mat(Color("#e35b51"),0.8))
	pulse.hide()
	replaying = true
	_spawn_echo(Vector3(0,1.45,3.8))
	set_objective("Анна бежит к выходу. Сбей три отголоска звонка (ЛКМ) и держись подальше от преследователя.")

func _spawn_echo(pos: Vector3) -> void:
	var lock := SignalLock.new()
	lock.collision_layer = 4
	lock.collision_mask = 0
	lock.position = pos
	add_child(lock)
	lock.add_to_group("telepathy_targets")
	var ball := SphereMesh.new()
	ball.radius = 0.29
	ball.height = 0.58
	var body := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.4
	body.shape = shape
	lock.add_child(body)
	Build.mesh(lock,ball,Vector3.ZERO,Build.glow_mat(Game.RED,2))
	lock.broken.connect(_break_echo)
	seal = lock
func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or not player.controls_enabled:
		return
	if not escape_route.is_empty():
		move_actor(anna_body,escape_route[0],3.05,delta)
		if anna_body.position.distance_to(escape_route[0]) < 0.18:
			escape_route.pop_front()
	elif replaying:
		move_actor(anna_body,anna_body.position,0,delta)
	if not replaying:
		return
	clock += delta
	if clock >= 0.55 and not pulse.visible:
		echo_position = player.position
		echo_position.y = 0
		pulse.position = echo_position+Vector3.UP*0.035
		pulse.scale = Vector3(3.6,1,3.6)
		pulse.show()
	if clock >= 1.5:
		move_actor(shadow,echo_position,8.5,delta)
		if shadow.position.distance_to(player.position) < 1.2:
			impact(player,shadow.position,20)
			clock = 3.2
	else:
		move_actor(shadow,shadow.position,0,delta)
	if clock >= 3.2:
		pulse.hide()
		clock = 0
		_ring_phone(-3)
	env.ambient_light_energy = 0.42 + 0.13*sin(clock*5)

func _break_echo() -> void:
	if not replaying or not is_instance_valid(seal) or seal.is_queued_for_deletion():
		return
	seal.queue_free()
	broken_echoes += 1
	Sfx.play("boss_hit",-6)
	if broken_echoes >= 3:
		_release_phone()
	else:
		var positions := [Vector3(0,1.45,3.8),Vector3(3.3,1.7,-0.8),Vector3(-5.3,1.65,-4.25)]
		_spawn_echo.call_deferred(positions[broken_echoes])
		set_objective("Разорваны звонки %d/3. Найди следующий красный отголосок в комнате." % broken_echoes)

func _release_phone() -> void:
	if not replaying:
		return
	replaying = false
	Sfx.set_loop("amb_anna_pursuit",-80)
	Sfx.set_loop("amb_anna",-13)
	if is_instance_valid(phone_ring):
		phone_ring.queue_free()
	pulse.hide()
	shadow.queue_free()
	create_tween().tween_property(exit_door,"rotation:y",-1.38,0.65)
	env.ambient_light_energy = 0.72
	guide(1,"Анна дошла до телефона. Подойди и включи сообщение вместе с ней.")

func _answer() -> void:
	request_dialogue.emit([
		{"name":"Муж Анны, запись на автоответчике","text":"Ань, я взял цветы. Когда освободишься, выйди через главный вход. Только не спеши. Доиграй."},
		{"name":"Анна","text":"Я слышала «главный вход» и представляла, что он зовёт меня с дороги. Подожди… Он говорит «доиграй». Дочка просила сохранить запись концерта. Значит, она всё это время хотела услышать нас обоих."},
	],func() -> void: guide(2,"Открой ноты у пианино."))

func _play() -> void:
	var model := anna.get_node_or_null("Model") as HumanModel
	escape_route.clear()
	anna_body.position = Vector3(0,0.02,-3.34)
	anna_body.rotation.y = 0
	if model:
		model.sit_here(0.0,"Sitting_Idle_Loop")
	Sfx.play("anna_piano", -7)
	request_choice.emit("Анна","Я хочу начать с того места, где на записи он кашлянул. Побудете рядом?",["Перевернуть ей страницу по кивку.","Остаться и послушать, пока она играет."],_finish)

func _finish(choice: int) -> void:
	line("Анна","Вот теперь можно перевернуть. Я ещё раз попробую этот такт." if choice == 0 else "Я опять сбилась. Ничего, начну с левой руки.",func() -> void:
		Game.flags["session4_done"] = true
		Game.flags["anna_admitted"] = true
		request_transition.emit("office"))

func _ring_phone(volume: float) -> void:
	if is_instance_valid(phone_ring):
		phone_ring.queue_free()
	phone_ring = Sfx.play_at("phone_ring",Vector3(-5.3,1.16,-4.71),self,volume,0.04)
